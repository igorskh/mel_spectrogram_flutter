import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mel_spectrogram_flutter/color_map.dart';
import 'package:mel_spectrogram_flutter/playhead_painter.dart';
import 'package:mel_spectrogram_flutter/sonogram_annotation.dart';
import 'package:mel_spectrogram_flutter/spectrogram_painter_widget.dart';

/// Displays a Mel Spectrogram from a 2-D float array.
///
/// [spectrogram] is indexed as [frame][band], matching the Kotlin
/// `Array<FloatArray>` layout.  Values can be raw linear magnitudes;
/// log₁₀ scaling and normalisation are applied internally.
class MelSpectrogramPlot extends StatefulWidget {
  final List<List<double>> spectrogram;
  final double height;
  final ColorMap colorMap;

  final Color playheadColor;
  // playheadPosition, range 0 to 1
  final double? playheadPosition;

  final Function(double)? onPlayheadPositionChanged;
  final Function()? onPlayheadDragStart;
  final Function()? onPlayheadDragEnd;

  /// Regions drawn over the spectrogram. Tapping one calls
  /// [onAnnotationTapped] instead of seeking.
  final List<SonogramAnnotation> annotations;
  final void Function(SonogramAnnotation)? onAnnotationTapped;

  /// Shifts annotation times left by this many seconds, typically
  /// `frameSize / 2 / sampleRate`. Spectrogram frame `i` starts at `i * hop`
  /// but is centered `frameSize / 2` later, so without this annotations appear
  /// shifted to the right.
  final double annotationTimeOffsetSeconds;

  /// Duration of one spectrogram frame in seconds. Needed to place
  /// annotations that have a time range; those are skipped when null.
  final double? frameDurationSeconds;

  /// Frequency range covered by the mel bands, used to place annotations
  /// that have a frequency range.
  final double minFrequencyHz;
  final double maxFrequencyHz;

  const MelSpectrogramPlot({
    super.key,
    required this.spectrogram,
    this.height = 200,
    this.colorMap = ColorMap.grayscale,
    this.playheadColor = Colors.red,
    this.playheadPosition,
    this.onPlayheadPositionChanged,
    this.onPlayheadDragStart,
    this.onPlayheadDragEnd,
    this.annotations = const [],
    this.onAnnotationTapped,
    this.annotationTimeOffsetSeconds = 0,
    this.frameDurationSeconds,
    this.minFrequencyHz = 0,
    this.maxFrequencyHz = 22050,
  });

  @override
  State<MelSpectrogramPlot> createState() => _MelSpectrogramPlotState();
}

class _MelSpectrogramPlotState extends State<MelSpectrogramPlot> {
  double? _playheadPosition;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    // Bug fix: was assigning _playheadPosition to itself
    _playheadPosition = widget.playheadPosition;
  }

  @override
  void didUpdateWidget(covariant MelSpectrogramPlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only accept external updates when not dragging
    if (!_isDragging && widget.playheadPosition != oldWidget.playheadPosition) {
      setState(() {
        _playheadPosition = widget.playheadPosition;
      });
    }
  }

  void _onDragUpdate(Offset localPosition, double totalWidth) {
    final newPosition = (localPosition.dx / totalWidth).clamp(0.0, 1.0);
    setState(() {
      _isDragging = true;
      _playheadPosition = newPosition;
    });
  }

  void _onDragEnd() {
    if (_playheadPosition != null) {
      widget.onPlayheadPositionChanged?.call(_playheadPosition!);
    }
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() => _isDragging = false);
      }
    });
  }

  /// Annotations that can be placed given the available frame duration.
  List<SonogramAnnotation> get _placeableAnnotations =>
      widget.frameDurationSeconds != null
      ? widget.annotations
      : widget.annotations
            .where((a) => a.startSeconds == null && a.endSeconds == null)
            .toList();

  double get _totalDuration =>
      widget.spectrogram.length * (widget.frameDurationSeconds ?? 0);

  SonogramAnnotation? _annotationAt(Offset position, double width) {
    if (widget.onAnnotationTapped == null || widget.annotations.isEmpty) {
      return null;
    }
    return SonogramAnnotationGeometry(
      plotWidth: width,
      plotHeight: widget.height,
      totalDuration: _totalDuration,
      frameOffsetSeconds: widget.annotationTimeOffsetSeconds,
      minFrequencyHz: widget.minFrequencyHz,
      maxFrequencyHz: widget.maxFrequencyHz,
    ).hitTest(_placeableAnnotations, position);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Handle tapping directly on a position
          onTapDown: (details) {
            if (_annotationAt(details.localPosition, totalWidth) != null) {
              return;
            }
            _onDragUpdate(details.localPosition, totalWidth);
            _onDragEnd();
          },
          onTapUp: (details) {
            final hit = _annotationAt(details.localPosition, totalWidth);
            if (hit != null) widget.onAnnotationTapped!(hit);
          },
          // Handle dragging
          onHorizontalDragStart: (details) {
            _onDragUpdate(details.localPosition, totalWidth);
            widget.onPlayheadDragStart?.call();
          },
          onHorizontalDragUpdate: (details) {
            _onDragUpdate(details.localPosition, totalWidth);
          },
          onHorizontalDragEnd: (_) {
            _onDragEnd();
            widget.onPlayheadDragEnd?.call();
          },
          onHorizontalDragCancel: () {
            _onDragEnd();
            widget.onPlayheadDragEnd?.call();
          },
          child: Stack(
            children: [
              SizedBox(
                height: widget.height,
                width: double.infinity,
                child: SpectrogramPainterWidget(
                  spectrogram: widget.spectrogram,
                  colorMap: widget.colorMap,
                ),
              ),
              if (widget.annotations.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: SonogramAnnotationsPainter(
                        annotations: _placeableAnnotations,
                        totalDuration: _totalDuration,
                        frameOffsetSeconds: widget.annotationTimeOffsetSeconds,
                        minFrequencyHz: widget.minFrequencyHz,
                        maxFrequencyHz: widget.maxFrequencyHz,
                      ),
                    ),
                  ),
                ),
              if (_playheadPosition != null)
                Positioned.fill(
                  child: CustomPaint(
                    painter: PlayheadPainter(
                      _playheadPosition!,
                      widget.playheadColor,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
