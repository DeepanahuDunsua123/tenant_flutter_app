import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tenant_flutter_application/screens/payment/rent_receipt_download_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RentReceiptDownloadScreen builds', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RentReceiptDownloadScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Download Receipts'), findsOneWidget);
  });
}
