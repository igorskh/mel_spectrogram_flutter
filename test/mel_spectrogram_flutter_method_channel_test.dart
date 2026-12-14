import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mel_spectrogram_flutter/mel_spectrogram_flutter_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MethodChannelMelSpectrogramFlutter platform = MethodChannelMelSpectrogramFlutter();
  const MethodChannel channel = MethodChannel('mel_spectrogram_flutter');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          if (methodCall.method == 'analyzeFile') {
            return {
              'peaks': Float32List.fromList([0.5, 1]),
              'spectrogram': Float32List.fromList([1, 2, 3, 4, 5, 6]),
            };
          }
          return '42';
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('analyzeFile splits the flat spectrogram into frames', () async {
    final analysis = await platform.analyzeFile(
      filePath: 'file.wav',
      sampleRate: 44100,
      frameSize: 1024,
      hopSize: 512,
      numBands: 3,
      peaksCount: 2,
    );

    expect(analysis.peaks, [0.5, 1]);
    expect(analysis.spectrogram, [
      [1, 2, 3],
      [4, 5, 6],
    ]);
  });

  test('getPlatformVersion', () async {
    expect(await platform.getPlatformVersion(), '42');
  });
}
