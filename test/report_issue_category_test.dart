import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/screens/support/report_issue_screen.dart';

void main() {
  testWidgets('custom category input shows only when Other is selected',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: ReportIssueScreen()));

    // Other is selected by default, so the input is visible.
    expect(find.text('Specify Category'), findsOneWidget);

    await tester.ensureVisible(find.text('Plumbing'));
    await tester.tap(find.text('Plumbing'));
    await tester.pump();
    expect(find.text('Specify Category'), findsNothing);

    await tester.ensureVisible(find.text('Other'));
    await tester.tap(find.text('Other'));
    await tester.pump();
    expect(find.text('Specify Category'), findsOneWidget);

    // Submitting with Other selected requires a custom category.
    await tester.ensureVisible(find.byType(TextFormField).first);
    await tester.enterText(
      find.byType(TextFormField).first,
      'Bathroom tap is leaking',
    );
    await tester.ensureVisible(find.text('Submit Issue'));
    await tester.tap(find.text('Submit Issue'));
    await tester.pump();
    expect(find.text('Please specify your category'), findsOneWidget);
  });
}
