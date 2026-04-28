// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:onewinner/main.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that our counter starts at 0.
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsNothing);

    // Tap the '+' icon and trigger a frame.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    // Verify that our counter has incremented.
    expect(find.text('0'), findsNothing);
    expect(find.text('1'), findsOneWidget);
  });
}


//  curl -X POST "https://api.onesignal.com/notifications" \
//   -H "Authorization: Key os_v2_app_bag6ymcddvegfhpotuu5nquhlepblv3rexnu6tvsc76txzilu4jgmh3zeii5iuciyd7frv2sclunqltxxctmf2aomybr5pioprekioi" \
//   -H "Content-Type: application/json" \
//   -d '{
//     "app_id": "080dec30-431d-4862-9dee-9d29d6c28759",
//     "include_player_ids": ["79feb36e-4942-45ea-bbe7-dc990081363c"],
//     "headings": {"en": "Test"},
//     "contents": {"en": "Hello from OneSignal API"}
//   }'

