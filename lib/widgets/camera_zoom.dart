import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A full-size layer over the camera preview: pinch anywhere to zoom, or tap
/// one of the zoom buttons at the side. It lets taps and drags it does not use
/// pass through to the widgets under it.
///
/// It takes the zoom state rather than the camera itself, so it can be tested
/// without one. Nothing is shown when [maxZoom] is not above [minZoom].
class CameraZoomLayer extends StatefulWidget {
  const CameraZoomLayer({
    super.key,
    required this.zoom,
    required this.minZoom,
    required this.maxZoom,
    required this.onZoom,
  });

  final ValueListenable<double> zoom;
  final double minZoom;
  final double maxZoom;
  final ValueChanged<double> onZoom;

  /// Zoom ratios offered as buttons, when the camera supports them.
  static const presets = [1.0, 2.0, 5.0];

  /// The buttons for a camera with this range: the presets inside it, and
  /// the top of the range when it stops short of the next preset.
  static List<double> buttonsFor(double minZoom, double maxZoom) {
    if (maxZoom <= minZoom) return const [];
    final buttons = [
      for (final p in presets)
        if (p >= minZoom && p <= maxZoom) p,
    ];
    final top = (maxZoom * 10).floorToDouble() / 10;
    final stopsShort = presets.any((p) => p > maxZoom);
    if (buttons.isEmpty || (stopsShort && top - buttons.last >= 1)) {
      buttons.add(top);
    }
    return buttons;
  }

  @override
  State<CameraZoomLayer> createState() => _CameraZoomLayerState();
}

class _CameraZoomLayerState extends State<CameraZoomLayer> {
  double _pinchStart = 1;

  bool get _canZoom => widget.maxZoom > widget.minZoom;

  @override
  Widget build(BuildContext context) {
    if (!_canZoom) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onScaleStart: (_) => _pinchStart = widget.zoom.value,
      onScaleUpdate: (details) {
        // One finger also reports a scale update, with a scale of 1.
        if (details.pointerCount < 2) return;
        widget.onZoom(_pinchStart * details.scale);
      },
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ValueListenableBuilder<double>(
            valueListenable: widget.zoom,
            builder: (context, level, _) => _ZoomButtons(
              buttons: CameraZoomLayer.buttonsFor(
                widget.minZoom,
                widget.maxZoom,
              ),
              level: level,
              onZoom: widget.onZoom,
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoomButtons extends StatelessWidget {
  const _ZoomButtons({
    required this.buttons,
    required this.level,
    required this.onZoom,
  });

  final List<double> buttons;
  final double level;
  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    final onPreset = buttons.any((b) => (b - level).abs() < 0.05);
    return Material(
      color: Colors.black54,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Highest zoom on top, like a lift.
            for (final b in buttons.reversed)
              _ZoomButton(
                ratio: b,
                selected: (b - level).abs() < 0.05,
                onTap: () => onZoom(b),
              ),
            if (!onPreset)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  zoomLabel(level),
                  semanticsLabel: 'זום פי ${zoomLabel(level, sign: false)}',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.ratio,
    required this.selected,
    required this.onTap,
  });

  final double ratio;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'זום פי ${zoomLabel(ratio, sign: false)}',
      onTap: onTap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Text(
              zoomLabel(ratio),
              style: TextStyle(
                color: selected ? Colors.amber : Colors.white,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "2×" for whole ratios, "2.5×" otherwise.
String zoomLabel(double ratio, {bool sign = true}) {
  final rounded = (ratio * 10).round() / 10;
  final text = rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1);
  return sign ? '$text×' : text;
}
