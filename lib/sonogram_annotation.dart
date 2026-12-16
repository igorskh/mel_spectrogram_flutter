import 'dart:math';

import 'package:flutter/material.dart';
import 'package:mel_spectrogram_flutter/sonogram_axes_painter.dart';

/// A region of a sonogram that can be drawn and tapped.
///
/// Either range may be omitted. A missing time range makes the annotation span
/// the full duration, a missing frequency range makes it span the full
/// frequency axis. Providing only one bound of a range leaves the other side
/// open (e.g. only [startSeconds] extends to the end).
class SonogramAnnotation {
  final String? label;
  final double? startSeconds;
  final double? endSeconds;
  final double? minFrequencyHz;
  final double? maxFrequencyHz;
  final Color color;

  /// Arbitrary caller data, handed back untouched in tap callbacks.
  final Object? data;

  const SonogramAnnotation({
    this.label,
    this.startSeconds,
    this.endSeconds,
    this.minFrequencyHz,
    this.maxFrequencyHz,
    this.color = Colors.amber,
    this.data,
  });
}

/// Maps annotations to rectangles in plot pixel space.
class SonogramAnnotationGeometry {
  final double plotWidth;
  final double plotHeight;
  final double totalDuration;
  final double minFrequencyHz;
  final double maxFrequencyHz;

  /// Time of the first column's content relative to the plot's left edge,
  /// typically `frameSize / 2 / sampleRate`. Frames start at `i * hop` but are
  /// centered `frameSize / 2` later, so annotation times are shifted left by
  /// this amount to line up with the energy they describe.
  final double frameOffsetSeconds;

  const SonogramAnnotationGeometry({
    this.frameOffsetSeconds = 0,
    required this.plotWidth,
    required this.plotHeight,
    required this.totalDuration,
    required this.minFrequencyHz,
    required this.maxFrequencyHz,
  });

  /// Rectangle of [a] within the plot, or null if it is empty or outside it.
  Rect? rectFor(SonogramAnnotation a) {
    if (plotWidth <= 0 || plotHeight <= 0) return null;

    var left = 0.0;
    var right = plotWidth;
    if (a.startSeconds != null || a.endSeconds != null) {
      if (totalDuration <= 0) return null;
      final pxPerSec = plotWidth / totalDuration;
      if (a.startSeconds != null)
        left = (a.startSeconds! - frameOffsetSeconds) * pxPerSec;
      if (a.endSeconds != null)
        right = (a.endSeconds! - frameOffsetSeconds) * pxPerSec;
    }

    var top = 0.0;
    var bottom = plotHeight;
    if (a.minFrequencyHz != null || a.maxFrequencyHz != null) {
      final melMin = hzToMel(minFrequencyHz);
      final melMax = hzToMel(maxFrequencyHz);
      if (melMax <= melMin) return null;
      double yOf(double hz) {
        final frac = (hzToMel(max(hz, 0)) - melMin) / (melMax - melMin);
        return plotHeight * (1 - frac);
      }

      if (a.maxFrequencyHz != null) top = yOf(a.maxFrequencyHz!);
      if (a.minFrequencyHz != null) bottom = yOf(a.minFrequencyHz!);
    }

    final rect = Rect.fromLTRB(
      min(left, right),
      min(top, bottom),
      max(left, right),
      max(top, bottom),
    ).intersect(Rect.fromLTWH(0, 0, plotWidth, plotHeight));
    if (rect.width < 0 || rect.height < 0) return null;
    return rect;
  }

  /// Topmost (last in [annotations]) annotation containing [position], given
  /// in plot pixel space.
  SonogramAnnotation? hitTest(
    List<SonogramAnnotation> annotations,
    Offset position,
  ) {
    for (var i = annotations.length - 1; i >= 0; i--) {
      final rect = rectFor(annotations[i]);
      if (rect != null && rect.contains(position)) return annotations[i];
    }
    return null;
  }
}

/// Draws [annotations] as translucent boxes with optional labels.
class SonogramAnnotationsPainter extends CustomPainter {
  final List<SonogramAnnotation> annotations;
  final double totalDuration;
  final double minFrequencyHz;
  final double maxFrequencyHz;
  final double frameOffsetSeconds;

  SonogramAnnotationsPainter({
    this.frameOffsetSeconds = 0,
    required this.annotations,
    required this.totalDuration,
    required this.minFrequencyHz,
    required this.maxFrequencyHz,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = SonogramAnnotationGeometry(
      plotWidth: size.width,
      plotHeight: size.height,
      totalDuration: totalDuration,
      minFrequencyHz: minFrequencyHz,
      maxFrequencyHz: maxFrequencyHz,
      frameOffsetSeconds: frameOffsetSeconds,
    );
    for (final a in annotations) {
      final rect = geometry.rectFor(a);
      if (rect == null) continue;
      canvas.drawRect(rect, Paint()..color = a.color.withValues(alpha: 0.25));
      canvas.drawRect(
        rect,
        Paint()
          ..color = a.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      final label = a.label;
      if (label == null || label.isEmpty || rect.width < 12) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: a.color,
            fontSize: 11,
            shadows: const [Shadow(color: Colors.black87, blurRadius: 2)],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: rect.width - 4);
      tp.paint(canvas, rect.topLeft + const Offset(3, 2));
    }
  }

  @override
  bool shouldRepaint(SonogramAnnotationsPainter old) =>
      old.annotations != annotations ||
      old.totalDuration != totalDuration ||
      old.minFrequencyHz != minFrequencyHz ||
      old.maxFrequencyHz != maxFrequencyHz ||
      old.frameOffsetSeconds != frameOffsetSeconds;
}
