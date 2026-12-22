# PaddleOCR Android SDK

Copyright (c) 2026 PaddlePaddle Authors. All Rights Reserved.

Source: https://github.com/PaddlePaddle/PaddleOCR
Revision: 211989f046cc1878460f9e65574690c00a127a1a
Path: deploy/ppocr-android/ppocr-sdk/src/main

The upstream production Kotlin source and manifest are vendored unchanged,
with the original Apache License 2.0 copyright headers. The Gradle module
configuration was adapted to CardVault's existing Android Gradle Plugin,
Kotlin and SDK versions, retaining the upstream runtime dependencies.
Upstream source: https://github.com/PaddlePaddle/PaddleOCR/tree/211989f046cc1878460f9e65574690c00a127a1a/deploy/ppocr-android/ppocr-sdk

Model source: PaddlePaddle/PP-OCRv5_mobile_det_onnx and
PaddlePaddle/PP-OCRv5_mobile_rec_onnx (Apache-2.0). Model assets are provisioned
separately using tools/Setup-CardVault-PaddleOCR.ps1.
