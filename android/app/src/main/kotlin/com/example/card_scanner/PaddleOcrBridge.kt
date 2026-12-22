package com.example.card_scanner

import android.content.Context
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import com.paddle.ocr.EngineConfig
import com.paddle.ocr.PaddleOCR
import com.paddle.ocr.PaddleOCRConfig
import com.paddle.ocr.util.OpenCVUtils
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import kotlinx.coroutines.runBlocking

/**
 * Serial native bridge to the pinned PaddleOCR SDK. No networking or remote
 * OCR. Initialization, recognition, and release share one worker to prevent
 * concurrent use of native ONNX sessions. No card content is logged.
 */
internal class PaddleOcrBridge(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "cardvault/paddle_ocr")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var engine: PaddleOCR? = null
    // Only read/written on the main thread.
    private var closed = false

    companion object {
        private const val ROOT = "cardvault_paddle"
        private const val DET = "$ROOT/det/inference.onnx"
        private const val REC = "$ROOT/rec/inference.onnx"
        private const val CONFIG = "$ROOT/rec/inference.yml"
        private const val MAX_BYTES = 30L * 1024 * 1024
        private const val MAX_PIXELS = 16_000_000L
    }

    init {
        channel.setMethodCallHandler(this)
    }

    /** Presence check only; a real recognition call confirms initialization. */
    private fun hasModels(): Boolean = try {
        listOf(DET, REC, CONFIG).all { asset ->
            val parent = asset.substringBeforeLast('/')
            val filename = asset.substringAfterLast('/')
            context.assets.list(parent)?.contains(filename) == true
        }
    } catch (_: Exception) {
        false
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (closed) {
            result.error("PADDLE_CLOSED", "OCR channel was closed.", null)
            return
        }
        when (call.method) {
            "isAvailable" -> result.success(hasModels())
            "recognize" -> {
                val path = call.argument<String>("imagePath")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_IMAGE", "Missing image path.", null)
                    return
                }
                if (!hasModels()) {
                    result.error("MODELS_MISSING", "Install the PaddleOCR models and rebuild the app.", null)
                    return
                }
                try {
                    worker.execute {
                        try {
                            val response = recognize(path)
                            main.post { if (!closed) result.success(response) }
                        } catch (error: Throwable) {
                            // A failed alternative engine must not discard ML Kit.
                            // Expose only the error type, never card text or path.
                            val errorType = error.javaClass.simpleName
                            main.post {
                                if (!closed) {
                                    result.error("PADDLE_FAILED", "PaddleOCR failed: $errorType", null)
                                }
                            }
                        }
                    }
                } catch (_: RejectedExecutionException) {
                    result.error("PADDLE_CLOSED", "OCR worker is closed.", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun recognize(path: String): Map<String, Any> = runBlocking {
        val file = File(path)
        require(file.isFile && file.length() in 1L..MAX_BYTES) { "Invalid image file" }

        // Bound decoded memory, including untrusted gallery images.
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0 &&
            bounds.outWidth.toLong() * bounds.outHeight.toLong() <= MAX_PIXELS) {
            "Unsupported or oversized image"
        }

        val active = engine ?: run {
            check(OpenCVUtils.init(context)) { "OpenCV initialization failed" }
            PaddleOCR.create(
                context = context,
                config = PaddleOCRConfig(
                    // Bound detector memory. Recognition crops still come
                    // from the full input image, not the detector tensor.
                    detLimitSideLen = 1600,
                    detLimitType = "max",
                    detMaxSideLimit = 1600,
                    detThresh = 0.3f,
                    detBoxThresh = 0.55f,
                    detMaxCandidates = 300,
                    recScoreThresh = 0.0f,
                    recBatchSize = 1,
                ),
                engineConfig = EngineConfig(
                    numThreads = Runtime.getRuntime().availableProcessors().coerceIn(1, 4),
                ),
                detModelAssetPath = DET,
                recModelAssetPath = REC,
                recConfigAssetPath = CONFIG,
            ).also { engine = it }
        }

        val output = active.recognize(file.readBytes())
        val lines = output.results.mapNotNull { item ->
            val text = item.text.trim()
            if (text.isBlank()) null else text
        }
        mapOf(
            "text" to lines.joinToString("\n"),
            "lineCount" to lines.size,
            "elapsedMs" to output.totalTimeMs,
            "engine" to "PaddleOCR PP-OCRv5 Mobile",
        )
    }

    fun close() {
        if (closed) return
        closed = true
        channel.setMethodCallHandler(null)
        // Queue release AFTER any in-progress inference completes.
        try {
            worker.execute {
                try {
                    runBlocking { engine?.release() }
                } catch (_: Throwable) {
                    // Lifecycle cleanup must not crash the app.
                } finally {
                    engine = null
                }
            }
        } finally {
            worker.shutdown()
        }
    }
}
