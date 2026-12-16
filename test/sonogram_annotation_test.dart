import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mel_spectrogram_flutter/mel_sonogram_scrollable_plot.dart';
import 'package:mel_spectrogram_flutter/mel_spectrogram_flutter.dart';
import 'package:mel_spectrogram_flutter/mel_spectrogram_plot.dart';

List<List<double>> _spec() =>
    List.generate(20, (_) => List<double>.filled(8, 0.5));

const _geometry = SonogramAnnotationGeometry(
  plotWidth: 800,
  plotHeight: 100,
  totalDuration: 20,
  minFrequencyHz: 0,
  maxFrequencyHz: 22050,
);

void main() {
  group('SonogramAnnotationGeometry', () {
    test('time-only annotation spans full height', () {
      final r = _geometry.rectFor(
        const SonogramAnnotation(startSeconds: 5, endSeconds: 10),
      )!;
      expect(r, const Rect.fromLTRB(200, 0, 400, 100));
    });

    test('frequency-only annotation spans full width', () {
      final r = _geometry.rectFor(
        const SonogramAnnotation(minFrequencyHz: 11025, maxFrequencyHz: 22050),
      )!;
      expect(r.left, 0);
      expect(r.right, 800);
      expect(r.top, 0);
      expect(r.bottom, inInclusiveRange(1, 99));
    });

    test('open-ended range extends to the edge', () {
      final r = _geometry.rectFor(const SonogramAnnotation(startSeconds: 10))!;
      expect(r.left, 400);
      expect(r.right, 800);
    });

    test('hitTest returns the topmost annotation', () {
      const a = SonogramAnnotation(label: 'a', startSeconds: 0, endSeconds: 10);
      const b = SonogramAnnotation(label: 'b', startSeconds: 5, endSeconds: 10);
      expect(_geometry.hitTest([a, b], const Offset(250, 50)), b);
      expect(_geometry.hitTest([a, b], const Offset(50, 50)), a);
      expect(_geometry.hitTest([a, b], const Offset(500, 50)), isNull);
    });
  });

  testWidgets('scrollable plot: tapping annotation fires only its callback', (
    tester,
  ) async {
    const annotation = SonogramAnnotation(
      label: 'call',
      startSeconds: 0,
      endSeconds: 5,
    );
    SonogramAnnotation? tapped;
    final seeks = <double>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 120,
              child: MelSonogramScrollablePlot(
                spectrogram: _spec(),
                frameDurationSeconds: 1.0,
                visibleSeconds: 5.0,
                playheadPosition: 0.0,
                annotations: const [annotation],
                onAnnotationTapped: (a) => tapped = a,
                onTapped: seeks.add,
              ),
            ),
          ),
        ),
      ),
    );

    final origin = tester.getTopLeft(find.byType(MelSonogramScrollablePlot));

    // Plot starts at x=100 (half viewport), 40 px/s: annotation is 100..300.
    await tester.tapAt(origin + const Offset(150, 50));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapped, annotation);
    expect(seeks, isEmpty);

    tapped = null;
    await tester.tapAt(origin + const Offset(20, 50)); // leading padding
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapped, isNull);
    expect(seeks, hasLength(1));
  });

  testWidgets('plot: tapping annotation fires callback, elsewhere seeks', (
    tester,
  ) async {
    const annotation = SonogramAnnotation(startSeconds: 0, endSeconds: 10);
    SonogramAnnotation? tapped;
    final seeks = <double>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              child: MelSpectrogramPlot(
                spectrogram: _spec(),
                frameDurationSeconds: 1.0,
                annotations: const [annotation],
                onAnnotationTapped: (a) => tapped = a,
                onPlayheadPositionChanged: seeks.add,
              ),
            ),
          ),
        ),
      ),
    );

    final origin = tester.getTopLeft(find.byType(MelSpectrogramPlot));

    await tester.tapAt(origin + const Offset(50, 50)); // 5 s, inside
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapped, annotation);
    expect(seeks, isEmpty);

    tapped = null;
    await tester.tapAt(origin + const Offset(150, 50)); // 15 s, outside
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapped, isNull);
    expect(seeks, hasLength(1));
  });
}
