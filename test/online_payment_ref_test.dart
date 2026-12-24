import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tenant_flutter_application/models/payment_model.dart';
import 'package:tenant_flutter_application/screens/payment/online_payment_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  PaymentRecord baseRecord({String? ref}) => PaymentRecord(
        billId: 8,
        month: '2026-12',
        monthLabel: 'December',
        year: '2026',
        amountDue: 247,
        dueDate: DateTime(2026, 12, 10),
        status: PaymentStatus.rentDue,
        referenceNumber: ref,
      );

  testWidgets('transaction reference field accepts digits only', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: OnlinePaymentScreen(
          baseRecord: baseRecord(ref: '12ab34-56'),
          isResubmission: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.number);
    // Non-digits from a previously saved reference are stripped.
    expect(field.controller!.text, '123456');

    await tester.enterText(find.byType(TextField), '98xy7-65abc4321');
    await tester.pump();
    expect(field.controller!.text, '987654321');
  });
}
