import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/card_image_preprocessor.dart';

/// Lightweight, dependency-free rectangular crop editor. Returns a normalized
/// rectangle; the actual crop is performed at original resolution in an
/// isolate. The full photo is always available through Retake.
class CardCropEditor extends StatefulWidget {
  const CardCropEditor({super.key, required this.imagePath});

  final String imagePath;

  @override
  State<CardCropEditor> createState() => _CardCropEditorState();
}

enum _CropHandle { topLeft, topRight, bottomLeft, bottomRight, move, none }

class _CardCropEditorState extends State<CardCropEditor> {
  static const _whole = Rect.fromLTRB(0, 0, 1, 1);
  static const _minimum = .10;
  late final Future<CardCropPreview?> _preview;
  Rect _selection = _whole;
  _CropHandle _handle = _CropHandle.none;

  @override
  void initState() {
    super.initState();
    _preview = compute(loadCardCropPreview, widget.imagePath);
  }

  Rect _displayRect(Size size) => Rect.fromLTRB(
    _selection.left * size.width, _selection.top * size.height,
    _selection.right * size.width, _selection.bottom * size.height,
  );

  void _startDrag(DragStartDetails details, Size size) {
    final rect = _displayRect(size);
    final point = details.localPosition;
    final handles = <_CropHandle, Offset>{
      _CropHandle.topLeft: rect.topLeft,
      _CropHandle.topRight: rect.topRight,
      _CropHandle.bottomLeft: rect.bottomLeft,
      _CropHandle.bottomRight: rect.bottomRight,
    };
    _handle = _CropHandle.none;
    var distance = 32.0;
    for (final handle in handles.entries) {
      final next = (point - handle.value).distance;
      if (next < distance) {
        distance = next;
        _handle = handle.key;
      }
    }
    if (_handle == _CropHandle.none && rect.contains(point)) {
      _handle = _CropHandle.move;
    }
  }

  void _drag(DragUpdateDetails details, Size size) {
    if (_handle == _CropHandle.none || size.width <= 0 || size.height <= 0) {
      return;
    }
    final dx = details.delta.dx / size.width;
    final dy = details.delta.dy / size.height;
    final r = _selection;
    var l = r.left, t = r.top, right = r.right, b = r.bottom;
    switch (_handle) {
      case _CropHandle.topLeft:
        l = (l + dx).clamp(0.0, right - _minimum).toDouble();
        t = (t + dy).clamp(0.0, b - _minimum).toDouble();
        break;
      case _CropHandle.topRight:
        right = (right + dx).clamp(l + _minimum, 1.0).toDouble();
        t = (t + dy).clamp(0.0, b - _minimum).toDouble();
        break;
      case _CropHandle.bottomLeft:
        l = (l + dx).clamp(0.0, right - _minimum).toDouble();
        b = (b + dy).clamp(t + _minimum, 1.0).toDouble();
        break;
      case _CropHandle.bottomRight:
        right = (right + dx).clamp(l + _minimum, 1.0).toDouble();
        b = (b + dy).clamp(t + _minimum, 1.0).toDouble();
        break;
      case _CropHandle.move:
        final shiftX = dx.clamp(-l, 1.0 - right).toDouble();
        final shiftY = dy.clamp(-t, 1.0 - b).toDouble();
        l += shiftX;
        right += shiftX;
        t += shiftY;
        b += shiftY;
        break;
      case _CropHandle.none:
        return;
    }
    setState(() => _selection = Rect.fromLTRB(l, t, right, b));
  }

  Widget _photo(CardCropPreview data) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      final display = applyBoxFit(
        BoxFit.contain, Size(data.width.toDouble(), data.height.toDouble()), size,
      ).destination;
      if (display.width <= 0 || display.height <= 0) {
        return const SizedBox.shrink();
      }
      return Center(
        child: SizedBox(
          width: display.width,
          height: display.height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (details) => _startDrag(details, display),
            onPanUpdate: (details) => _drag(details, display),
            onPanEnd: (_) => _handle = _CropHandle.none,
            onPanCancel: () => _handle = _CropHandle.none,
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                Image.memory(data.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                CustomPaint(painter: _CropPainter(_selection)),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Crop business card'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Keep original image',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _selection = _whole),
            child: const Text('Reset'),
          ),
        ],
      ),
      body: FutureBuilder<CardCropPreview?>(
        future: _preview,
        builder: (context, snapshot) {
          final data = snapshot.data;
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Drag the four corners to include only the business card. Keep every phone number, email, and logo inside the box.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: snapshot.connectionState != ConnectionState.done
                        ? const Center(child: CircularProgressIndicator())
                        : data == null
                            ? const Center(
                                child: Text('Crop preview is unavailable for this image. Keep the original or choose a JPG/PNG.'),
                              )
                            : _photo(data),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: data == null
                            ? null
                            : () => Navigator.of(context).pop(_selection),
                        icon: const Icon(Icons.crop),
                        label: const Text('Use selected card'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Keep original image'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.selection);
  final Rect selection;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      selection.left * size.width, selection.top * size.height,
      selection.right * size.width, selection.bottom * size.height,
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(outside, Paint()..color = Colors.black54);
    canvas.drawRect(rect, Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
    for (final corner in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      // Visible grips are placed just inside the image even at its edges.
      final position = Offset(
        corner.dx.clamp(8.0, (size.width - 8).clamp(8.0, size.width + 8)).toDouble(),
        corner.dy.clamp(8.0, (size.height - 8).clamp(8.0, size.height + 8)).toDouble(),
      );
      canvas.drawCircle(position, 8, Paint()..color = Colors.white);
      canvas.drawCircle(position, 6, Paint()..color = AppColors.secondary);
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter oldDelegate) => oldDelegate.selection != selection;
}
