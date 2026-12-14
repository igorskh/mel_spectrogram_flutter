# MEL Sonogram Flutter Plugin

Flutter plugin for decoding audio and generating mel spectrograms on-device,
with ready-to-use widgets for rendering sonograms and an interactive playhead.

## Features

- Decode audio files (`mp3`, `wav`, etc.) to PCM samples.
- Compute mel spectrograms from raw samples or directly from a file.
- Render static spectrograms with `MelSpectrogramPlot`.
- Render centered-playhead, horizontally scrollable spectrograms with
	`MelSonogramScrollablePlot`.
- Interactive seeking via tap/drag callbacks.

## Installation

Add the dependency to your app:

```yaml
dependencies:
	mel_spectrogram_flutter: ^0.0.4
```

Then run:

```bash
flutter pub get
```

## Quick Start

### 1) Import package APIs

```dart
import 'package:mel_spectrogram_flutter/mel_spectrogram_flutter.dart';
import 'package:mel_spectrogram_flutter/mel_spectrogram_plot.dart';
import 'package:mel_spectrogram_flutter/mel_sonogram_scrollable_plot.dart';
import 'package:mel_spectrogram_flutter/waveform_plot.dart';
import 'package:mel_spectrogram_flutter/color_map.dart';
```

### 2) Compute a spectrogram from an audio file

```dart
final plugin = MelSpectrogramFlutter();

final spectrogram = await plugin.decodeFileAndComputeMelSpectrogram(
	filePath: '/absolute/path/to/audio.wav',
	sampleRate: 44100,
	frameSize: 1024,
	hopSize: 256,
	numBands: 80,
	minFreq: 20,
	maxFreq: 16000,
	power: 2.0,
);
```

`spectrogram` shape is `[frame][band]`.

## Usage Examples

### Static spectrogram plot

```dart
class StaticSpecView extends StatefulWidget {
	const StaticSpecView({super.key});

	@override
	State<StaticSpecView> createState() => _StaticSpecViewState();
}

class _StaticSpecViewState extends State<StaticSpecView> {
	final plugin = MelSpectrogramFlutter();
	List<List<double>>? spectrogram;
	double playhead = 0.25;

	@override
	void initState() {
		super.initState();
		_load();
	}

	Future<void> _load() async {
		final spec = await plugin.decodeFileAndComputeMelSpectrogram(
			filePath: '/absolute/path/to/audio.wav',
			sampleRate: 44100,
			frameSize: 1024,
			hopSize: 256,
			numBands: 80,
		);
		if (!mounted) return;
		setState(() => spectrogram = spec);
	}

	@override
	Widget build(BuildContext context) {
		if (spectrogram == null) return const CircularProgressIndicator();

		return MelSpectrogramPlot(
			spectrogram: spectrogram!,
			height: 220,
			colorMap: ColorMap.heatmap,
			playheadPosition: playhead, // 0..1
			onPlayheadPositionChanged: (pos) {
				setState(() => playhead = pos);
			},
		);
	}
}
```

### Scrollable centered playhead sonogram

`MelSonogramScrollablePlot` keeps the playhead line in the middle of the
widget. The spectrogram scrolls under it.

- `playheadPosition = 0.0` means start of audio (0 seconds).
- `playheadPosition = 1.0` means end of audio.

```dart
class ScrollableSpecView extends StatefulWidget {
	const ScrollableSpecView({super.key});

	@override
	State<ScrollableSpecView> createState() => _ScrollableSpecViewState();
}

class _ScrollableSpecViewState extends State<ScrollableSpecView> {
	final plugin = MelSpectrogramFlutter();
	List<List<double>>? spectrogram;

	// Controlled by your player progress, range 0..1.
	double playheadPosition = 0.0;

	// Parameters used for spectrogram generation.
	static const int sampleRate = 44100;
	static const int hopSize = 256;

	@override
	void initState() {
		super.initState();
		_load();
	}

	Future<void> _load() async {
		final spec = await plugin.decodeFileAndComputeMelSpectrogram(
			filePath: '/absolute/path/to/audio.wav',
			sampleRate: sampleRate,
			frameSize: 1024,
			hopSize: hopSize,
			numBands: 80,
		);
		if (!mounted) return;
		setState(() => spectrogram = spec);
	}

	@override
	Widget build(BuildContext context) {
		if (spectrogram == null) return const CircularProgressIndicator();

		return MelSonogramScrollablePlot(
			spectrogram: spectrogram!,
			frameDurationSeconds: hopSize / sampleRate,
			visibleSeconds: 6.0,
			height: 220,
			colorMap: ColorMap.heatmap,
			playheadPosition: playheadPosition,
			onPlayheadPositionChanged: (pos) {
				// Seek your player here and update state.
				setState(() => playheadPosition = pos);
			},
		);
	}
}
```

### Waveform plot

Use `WaveformPlot` to render a normalized, centered waveform with an
interactive playhead. You can also limit draw density with
`paintedSamplesPerSecond` so large files stay efficient.

```dart
class WaveformView extends StatefulWidget {
	const WaveformView({super.key});

	@override
	State<WaveformView> createState() => _WaveformViewState();
}

class _WaveformViewState extends State<WaveformView> {
	final plugin = MelSpectrogramFlutter();
	List<double>? waveform;
	double playheadPosition = 0.0;

	static const int sampleRate = 44100;

	@override
	void initState() {
		super.initState();
		_load();
	}

	Future<void> _load() async {
		final pcm = await plugin.decodeFile(
			filePath: '/absolute/path/to/audio.wav',
			sampleRate: sampleRate,
		);
		if (!mounted) return;
		setState(() => waveform = pcm);
	}

	@override
	Widget build(BuildContext context) {
		if (waveform == null) return const CircularProgressIndicator();

		return WaveformPlot(
			waveform: waveform!,
			height: 140,
			colorMap: ColorMap.grayscale,
			playheadColor: Colors.red,
			playheadPosition: playheadPosition,
			waveformSampleRateHz: sampleRate.toDouble(),
			paintedSamplesPerSecond: 200, // Downsample for rendering.
			onPlayheadPositionChanged: (pos) {
				// Seek your player here and update state.
				setState(() => playheadPosition = pos);
			},
		);
	}
}
```



## API Notes

- `computeMelSpectrogram(...)`: build spectrogram from PCM samples.
- `decodeFile(...)`: decode file to PCM samples.
- `decodeFileAndComputeMelSpectrogram(...)`: decode + compute in one call.
- `listCaptureDevices()`: list available capture devices on supported
	platforms.

Color maps:

- `ColorMap.grayscale`
- `ColorMap.inverseGrayscale`
- `ColorMap.heatmap`

## Run integration tests

Integration tests are implemented in `example/`.

```bash
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/plugin_integration_test.dart
```

## Performance

> **These are not device benchmarks.** They come from a debug build on the iOS
> Simulator, so use them only to compare the steps with each other. Speed on a
> physical device will differ.

Measured on 2026-12-14 on an iPhone 17 Simulator (iOS 27.0) on an Apple M5 Pro,
with `sampleRate: 44100`, `frameSize: 2048`, `hopSize: 256` and `numBands: 50`.

### Processing time

Median of 5 runs after one warm-up run.

| Step | MP3, 44.1 kHz, 5 s | WAV, 96 kHz, 29 s |
| --- | --- | --- |
| `decodeFile` | 19 ms | 100 ms |
| `computeMelSpectrogram` | 21 ms | 103 ms |
| `decodeFileAndComputeMelSpectrogram` | 37 ms | 198 ms |
| `analyzeFile` (1000 peaks) | 32 ms | 169 ms |
| Spectrogram image for the widgets | 2.3 ms | 9.6 ms |

### `MelSonogramScrollablePlot` rendering

Using the 29 s WAV file on a 60 Hz display.

| | Playback | Scrolling |
| --- | --- | --- |
| Average frame rate | 60 FPS | 60 FPS |
| Dropped frames | 0 | 0 |
| Frame build time, average / 99th percentile | 1.2 / 1.9 ms | 0.9 / 2.2 ms |
| Frame raster time, average / 99th percentile | 3.8 / 4.5 ms | 2.5 / 5.3 ms |

### Run the benchmarks

Run this from `example/` with a physical device connected, because profile mode
gives representative numbers:

```bash
flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/performance_test.dart
```

The results are printed and saved to
`build/integration_response_data.json`.
