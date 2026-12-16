import 'audio_analysis.dart';
import 'mel_spectrogram_flutter_platform_interface.dart';

export 'audio_analysis.dart';
export 'sonogram_annotation.dart';

class MelSpectrogramFlutter {
  Future<String?> getPlatformVersion() {
    return MelSpectrogramFlutterPlatform.instance.getPlatformVersion();
  }

  Future<List<List<double>>> computeMelSpectrogram({
    required List<double> audioSamples,
    required int sampleRate,
    required int frameSize,
    required int hopSize,
    required int numBands,
    int? minFreq,
    int? maxFreq,
    double? power,
  }) async {
    return await MelSpectrogramFlutterPlatform.instance.computeMelSpectrogram(
      audioSamples: audioSamples,
      sampleRate: sampleRate,
      frameSize: frameSize,
      hopSize: hopSize,
      numBands: numBands,
      minFreq: minFreq,
      maxFreq: maxFreq,
      power: power,
    );
  }

  Future<List<double>> decodeFile({
    required String filePath,
    int sampleRate = 44100,
  }) async {
    return await MelSpectrogramFlutterPlatform.instance.decodeFile(
      filePath: filePath,
      sampleRate: sampleRate,
    );
  }

  Future<List<List<double>>> decodeFileAndComputeMelSpectrogram({
    required String filePath,
    required int sampleRate,
    required int frameSize,
    required int hopSize,
    required int numBands,
    int? minFreq,
    int? maxFreq,
    double? power,
  }) async {
    return await MelSpectrogramFlutterPlatform.instance
        .decodeFileAndComputeMelSpectrogram(
          filePath: filePath,
          sampleRate: sampleRate,
          frameSize: frameSize,
          hopSize: hopSize,
          numBands: numBands,
          minFreq: minFreq,
          maxFreq: maxFreq,
          power: power,
        );
  }

  /// Decodes the file once and returns both its waveform peaks and its Mel
  /// spectrogram. Available on Android and iOS.
  Future<AudioAnalysis> analyzeFile({
    required String filePath,
    required int sampleRate,
    required int frameSize,
    required int hopSize,
    required int numBands,
    required int peaksCount,
    int? minFreq,
    int? maxFreq,
    double? power,
  }) {
    return MelSpectrogramFlutterPlatform.instance.analyzeFile(
      filePath: filePath,
      sampleRate: sampleRate,
      frameSize: frameSize,
      hopSize: hopSize,
      numBands: numBands,
      peaksCount: peaksCount,
      minFreq: minFreq,
      maxFreq: maxFreq,
      power: power,
    );
  }

  Future<List<String>> listCaptureDevices() async {
    return await MelSpectrogramFlutterPlatform.instance.listCaptureDevices();
  }
}
