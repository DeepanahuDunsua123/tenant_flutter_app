import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/screens/profile_verification_screen.dart';

void main() {
  testWidgets('Next asks for a document type first', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: ProfileVerificationScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pump();

    expect(find.text('Please select a document type'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
