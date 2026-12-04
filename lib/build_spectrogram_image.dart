import 'dart:async';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mel_spectrogram_flutter/color_map.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Core bitmap builder  (mirrors buildSpectrogramBitmap exactly)
// ─────────────────────────────────────────────────────────────────────────────

/// Maximum image width in pixels. Wider spectrograms are max-pooled along the
/// time axis, which keeps the texture within typical GPU limits and keeps the
/// pixel pass cheap for long recordings.
const int maxSpectrogramImageWidth = 8192;

/// Builds a [ui.Image] from a 2-D spectrogram array.
///
/// The heavy per-pixel work runs in a background isolate so long recordings
/// do not block the UI thread.
Future<ui.Image> buildSpectrogramImage(
  List<List<double>> spectrogram,
  ColorMap colorMap,
) async {
  final numFrames = spectrogram.length;
  if (numFrames == 0) return _emptyImage();

  final numBands = spectrogram[0].length;
  if (numBands == 0) return _emptyImage();

  final result = await Isolate.run(
    () => _buildPixels(spectrogram, colorMap, numBands),
  );

  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    result.pixels.buffer.asUint8List(),
    result.width,
    numBands,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );

  return completer.future;
}

class _PixelResult {
  final Uint32List pixels;
  final int width;
  const _PixelResult(this.pixels, this.width);
}

_PixelResult _buildPixels(
  List<List<double>> spectrogram,
  ColorMap colorMap,
  int numBands,
) {
  final numFrames = spectrogram.length;
  final width = min(numFrames, maxSpectrogramImageWidth);
  final framesPerColumn = numFrames / width;

  // 1. Log scale (max-pooled over time when downsampling) into a flat buffer.
  final logSpec = Float32List(width * numBands);
  var globalMin = double.maxFinite;
  var globalMax = -double.maxFinite;

  for (int col = 0; col < width; col++) {
    final from = (col * framesPerColumn).floor();
    final to = max(
      from + 1,
      ((col + 1) * framesPerColumn).floor(),
    ).clamp(from + 1, numFrames);
    for (int b = 0; b < numBands; b++) {
      var peak = 0.0;
      for (int t = from; t < to; t++) {
        final v = spectrogram[t][b];
        if (v > peak) peak = v;
      }
      final logV = _log10(max(peak, 1e-6));
      if (logV < globalMin) globalMin = logV;
      if (logV > globalMax) globalMax = logV;
      logSpec[col * numBands + b] = logV;
    }
  }

  final range = max(globalMax - globalMin, 1e-6);

  // 2. Fill pixel buffer — RGBA, row-major, Y-flipped (low freq at bottom).
  final pixels = Uint32List(width * numBands);
  for (int col = 0; col < width; col++) {
    for (int b = 0; b < numBands; b++) {
      final normalized = (logSpec[col * numBands + b] - globalMin) / range;
      pixels[(numBands - 1 - b) * width + col] = colorMap.toArgb(normalized);
    }
  }

  return _PixelResult(pixels, width);
}

Future<ui.Image> _emptyImage() async {
  final recorder = ui.PictureRecorder();
  Canvas(
    recorder,
  ).drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint()..color = Colors.black);
  return recorder.endRecording().toImage(1, 1);
}

double _log10(double x) => log(x) / ln10;

double log10(double x) => _log10(x);
