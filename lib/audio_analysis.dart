import 'dart:typed_data';

/// Everything needed to draw a recording, computed from a single decode.
class AudioAnalysis {
  /// Largest absolute amplitude within each slice of the recording.
  final Float32List peaks;

  /// Mel spectrogram, indexed as `[frame][band]`. The rows are views into one
  /// shared buffer.
  final List<Float32List> spectrogram;

  const AudioAnalysis({required this.peaks, required this.spectrogram});

  /// Splits [flatSpectrogram], stored frame by frame, into rows of [numBands]
  /// without copying it.
  factory AudioAnalysis.fromFlat({
    required Float32List peaks,
    required Float32List flatSpectrogram,
    required int numBands,
  }) {
    return AudioAnalysis(
      peaks: peaks,
      spectrogram: List<Float32List>.generate(
        flatSpectrogram.length ~/ numBands,
        (frame) => Float32List.sublistView(
          flatSpectrogram,
          frame * numBands,
          (frame + 1) * numBands,
        ),
        growable: false,
      ),
    );
  }
}
