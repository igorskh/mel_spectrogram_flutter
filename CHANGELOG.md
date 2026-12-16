## 0.0.13
* Bugfix: annotations were drawn about half a frame too far right. Added `annotationTimeOffsetSeconds` (use `frameSize / 2 / sampleRate`) to `MelSonogramScrollablePlot` and `MelSpectrogramPlot`
* Example app uses xeno-canto recording XC1067757 (CC BY-NC-SA 4.0) with its annotations

## 0.0.12
* Feature: `SonogramAnnotation` regions with optional time and frequency ranges, drawn on `MelSonogramScrollablePlot` and `MelSpectrogramPlot`
* Feature: `onAnnotationTapped` fires when an annotation is tapped (the tap does not seek)
* `MelSpectrogramPlot` accepts `frameDurationSeconds`, `minFrequencyHz` and `maxFrequencyHz` for placing annotations
* Example app shows sample annotations and an alert with the tapped label

## 0.0.11
* Bugfix: `computeMelSpectrogram` failed on iOS
* Bugfix: a pending tap is cancelled when the sonogram is disposed, and repeated taps within `tapDebounceMillis` fire `onTapped` once
* Added performance benchmarks to the example app

## 0.0.10
* Feature: `analyzeFile` returns samples and spectrogram from a single decode
* Performance: `decodeFile` and analysis results use typed arrays

## 0.0.9
* Performance: Spectrogram image is built in a background isolate
* Feature: Image width capped at 8192px via max-pooling along the time axis
* Bugfix: Dispose replaced and unmounted spectrogram images (memory leak)

## 0.0.8
* Feature: Time and frequency axis ticks on scrollable sonogram

## 0.0.7
* Feature: SwiftPM migration
* Feature: Placeholder waveform

## 0.0.6
* Bugfix: Tap gesture interfers with dragging
* Feature: Separate tap gesture

## 0.0.5
* Feature: Implement scrollable sonogram with configurable visible range.

## 0.0.4 
* Fix: Updated CMake configuration to set max page size for native bridge. In order to comply with Play Store requirements.
