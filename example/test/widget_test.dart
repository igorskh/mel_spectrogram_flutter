import 'package:flutter_test/flutter_test.dart';

import 'package:mel_spectrogram_flutter_example/main.dart';

void main() {
  testWidgets('example app builds its controls', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Mel Spectrogram Plugin'), findsOneWidget);
    expect(find.text('Recompute Spectrogram'), findsOneWidget);
  });
}
