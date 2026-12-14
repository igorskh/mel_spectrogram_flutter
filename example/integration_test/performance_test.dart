// Performance benchmarks. Run in profile mode on a physical device:
//
//   flutter drive --profile \
//     --driver=test_driver/integration_test.dart \
//     --target=integration_test/performance_test.dart
//
// Results are printed and written to build/integration_response_data.json.
// Nothing here asserts a time limit: compare the numbers between versions on
// the same device.

import 'dart:io';
import 'dart:math';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mel_spectrogram_flutter/build_spectrogram_image.dart';
import 'package:mel_spectrogram_flutter/color_map.dart';
import 'package:mel_spectrogram_flutter/mel_sonogram_scrollable_plot.dart';
import 'package:mel_spectrogram_flutter/mel_spectrogram_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _assets = ['test_44k.mp3', 'test_large_96k.wav'];
const _sampleRate = 44100;
const _frameSize = 2048;
const _hopSize = 256;
const _numBands = 50;
const _iterations = 5;

/// Frame rate of the frames numbered [first] to [last], taken from the vsync
/// times the engine reports.
Map<String, num> _frameRate(
  List<FrameTiming> timings,
  int first,
  int last,
  double refreshRate,
) {
  final starts = [
    for (final timing in timings)
      if (timing.frameNumber >= first && timing.frameNumber <= last)
        timing.timestampInMicroseconds(FramePhase.vsyncStart),
  ]..sort();
  expect(starts.length, greaterThan(1), reason: 'no frame timings reported');

  final intervals = [
    for (var i = 1; i < starts.length; i++) starts[i] - starts[i - 1],
  ]..sort();
  final budget = 1e6 / refreshRate;
  return {
    'refresh_rate_hz': refreshRate,
    'frames': starts.length,
    'average_fps': intervals.length * 1e6 / (starts.last - starts.first),
    '99th_percentile_frame_interval_ms':
        intervals[(intervals.length * 0.99).ceil() - 1] / 1000,
    'worst_frame_interval_ms': intervals.last / 1000,
    // Screen refreshes that passed without a new frame.
    'dropped_frames': intervals.fold<int>(
      0,
      (sum, interval) => sum + max(0, (interval / budget).round() - 1),
    ),
  };
}

Future<String> _copyAsset(String name) async {
  final file = File(p.join((await getTemporaryDirectory()).path, name));
  await file.writeAsBytes(
    (await rootBundle.load('assets/$name')).buffer.asUint8List(),
  );
  return file.path;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final plugin = MelSpectrogramFlutter();

  /// Times [action] after one unmeasured warm-up run.
  Future<void> measure(String name, Future<void> Function() action) async {
    await action();
    final times = <double>[];
    for (var i = 0; i < _iterations; i++) {
      final watch = Stopwatch()..start();
      await action();
      times.add(watch.elapsedMicroseconds / 1000);
    }
    times.sort();
    final result = {
      'median_ms': times[times.length ~/ 2],
      'min_ms': times.first,
      'max_ms': times.last,
    };
    (binding.reportData ??= <String, dynamic>{})[name] = result;
    debugPrint('BENCHMARK $name $result');
  }

  Future<List<List<double>>> computeSpectrogram(String path) {
    return plugin.decodeFileAndComputeMelSpectrogram(
      filePath: path,
      sampleRate: _sampleRate,
      frameSize: _frameSize,
      hopSize: _hopSize,
      numBands: _numBands,
    );
  }

  for (final asset in _assets) {
    testWidgets('processing $asset', (tester) async {
      final path = await _copyAsset(asset);

      await measure('$asset/decodeFile', () async {
        await plugin.decodeFile(filePath: path, sampleRate: _sampleRate);
      });

      await measure('$asset/decodeFileAndComputeMelSpectrogram', () async {
        await computeSpectrogram(path);
      });

      await measure('$asset/analyzeFile', () async {
        await plugin.analyzeFile(
          filePath: path,
          sampleRate: _sampleRate,
          frameSize: _frameSize,
          hopSize: _hopSize,
          numBands: _numBands,
          peaksCount: 1000,
        );
      });

      final spectrogram = await computeSpectrogram(path);
      await measure('$asset/buildSpectrogramImage', () async {
        final image = await buildSpectrogramImage(
          spectrogram,
          ColorMap.inverseGrayscale,
        );
        image.dispose();
      });
    });
  }

  // Kept apart from the tests above so that a failure here does not stop the
  // other numbers from being recorded.
  for (final asset in _assets) {
    testWidgets('computeMelSpectrogram $asset', (tester) async {
      final path = await _copyAsset(asset);
      final samples = await plugin.decodeFile(
        filePath: path,
        sampleRate: _sampleRate,
      );
      await measure('$asset/computeMelSpectrogram', () async {
        await plugin.computeMelSpectrogram(
          audioSamples: samples,
          sampleRate: _sampleRate,
          frameSize: _frameSize,
          hopSize: _hopSize,
          numBands: _numBands,
        );
      });
    });
  }

  testWidgets('sonogram frame times', (tester) async {
    final spectrogram = await computeSpectrogram(
      await _copyAsset('test_large_96k.wav'),
    );
    final playhead = ValueNotifier<double>(0);
    addTearDown(playhead.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<double>(
            valueListenable: playhead,
            builder: (context, position, _) => MelSonogramScrollablePlot(
              spectrogram: spectrogram,
              frameDurationSeconds: _hopSize / _sampleRate,
              visibleSeconds: 5,
              playheadPosition: position,
              onPlayheadPositionChanged: (value) => playhead.value = value,
            ),
          ),
        ),
      ),
    );
    // The image is built asynchronously; wait until the spinner is gone.
    while (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final refreshRate = tester.view.display.refreshRate;

    /// Runs [action] while asking for a frame on every screen refresh, and
    /// records both frame costs and the frame rate under [name].
    Future<void> measureFrames(
      String name,
      Future<void> Function() action, {
      void Function(Duration elapsed)? onTick,
    }) async {
      final timings = <FrameTiming>[];
      binding.addTimingsCallback(timings.addAll);
      int? first;
      var last = 0;
      var ticks = 0;

      await binding.watchPerformance(() async {
        final ticker = tester.createTicker((elapsed) {
          last = binding.platformDispatcher.frameData.frameNumber;
          // The first tick can still report the frame from before the pause.
          if (ticks++ == 1) first = last;
          onTick?.call(elapsed);
        });
        ticker.start();
        await action();
        ticker.dispose();
      }, reportKey: name);

      // The engine reports timings in batches. Waiting here keeps the idle
      // frames out of the frame cost summary above.
      await Future<void>.delayed(const Duration(seconds: 2));
      binding.removeTimingsCallback(timings.addAll);

      final rate = _frameRate(timings, first!, last, refreshRate);
      binding.reportData!['${name}_fps'] = rate;
      debugPrint('BENCHMARK ${name}_fps $rate');
    }

    const playbackDuration = Duration(seconds: 5);
    await measureFrames(
      'sonogram_playback',
      () => Future<void>.delayed(playbackDuration),
      onTick: (elapsed) => playhead.value = min(
        1,
        elapsed.inMicroseconds / playbackDuration.inMicroseconds,
      ),
    );

    await measureFrames('sonogram_scroll', () async {
      for (var i = 0; i < 3; i++) {
        for (final dx in [-300.0, 300.0]) {
          await tester.timedDrag(
            find.byType(MelSonogramScrollablePlot),
            Offset(dx, 0),
            const Duration(milliseconds: 500),
            // Move the finger once per refresh, also above 60 Hz.
            frequency: refreshRate,
          );
        }
      }
    });

    for (final key in ['sonogram_playback', 'sonogram_scroll']) {
      final summary = binding.reportData![key] as Map<String, dynamic>;
      debugPrint(
        'BENCHMARK $key '
        'frames=${summary['frame_count']} '
        'build_avg_ms=${summary['average_frame_build_time_millis']} '
        'build_p99_ms=${summary['99th_percentile_frame_build_time_millis']} '
        'raster_avg_ms=${summary['average_frame_rasterizer_time_millis']} '
        'raster_p99_ms='
        '${summary['99th_percentile_frame_rasterizer_time_millis']}',
      );
    }
  });
}
