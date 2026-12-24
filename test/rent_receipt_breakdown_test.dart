import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/models/payment_model.dart';
import 'package:tenant_flutter_application/screens/payment/rent_receipt_screen.dart';
import 'package:tenant_flutter_application/services/payment_service.dart';
import 'package:tenant_flutter_application/services/rent_receipt_pdf_service.dart';

Map<String, dynamic> _paidBillPayload() => {
      'id': 9,
      'bill_id': 9,
      'month': '2026-11',
      'month_label': 'November',
      'year': '2026',
      'amount_due': 247.0,
      'total': 247.0,
      'rent': 97.0,
      'electricity': 100.0,
      'maintenance': 50.0,
      'other_dues': 0.0,
      'status': 'rent_paid',
      'method': 'online',
      'paid_amount': 247.0,
      'payment_date': '2026-12-01',
      'amount_paid': 247.0,
      'remaining_due': 0.0,
      'receipt_number': 'RCP-202611-0009',
      'tenant_name': 'Test Tenant',
      'room_name': 'Room 101',
      'owner_name': 'Deepanshu',
      'electricity_reading': {
        'month': '2026-11',
        'previous_reading': 162.0,
        'current_reading': 172.0,
        'units_consumed': 10.0,
        'rate': 10.0,
        'amount': 100.0,
      },
    };

void main() {
  test('paymentRecordFromApi parses bill breakdown and electricity reading',
      () {
    final record = paymentRecordFromApi(_paidBillPayload());

    expect(record.rent, 97.0);
    expect(record.electricity, 100.0);
    expect(record.maintenance, 50.0);
    expect(record.otherDues, 0.0);
    expect(record.total, 247.0);
    expect(record.billTotal, 247.0);
    expect(record.rentAmount, 97.0);
    expect(record.hasBillBreakdown, isTrue);

    final reading = record.electricityReading;
    expect(reading, isNotNull);
    expect(reading!.previousReading, 162.0);
    expect(reading.currentReading, 172.0);
    expect(reading.unitsConsumed, 10.0);
    expect(reading.rate, 10.0);
    expect(reading.amount, 100.0);
  });

  test('ElectricityReading.fromApi derives units and amount when missing', () {
    final reading = ElectricityReading.fromApi({
      'previous_reading': 100,
      'current_reading': 112.5,
      'units_consumed': 0,
      'rate': 8,
    });

    expect(reading.unitsConsumed, 12.5);
    expect(reading.amount, 100.0);
  });

  test('paymentRecordFromApi works when breakdown is absent (older server)',
      () {
    final record = paymentRecordFromApi({
      'bill_id': 1,
      'month': '2026-11',
      'month_label': 'November',
      'year': '2026',
      'amount_due': 12000.0,
      'status': 'rent_due',
    });

    expect(record.hasBillBreakdown, isFalse);
    expect(record.electricityReading, isNull);
    expect(record.billTotal, 12000.0);
    expect(record.rentAmount, 12000.0);
  });

  test('buildRentReceiptPdf works with full breakdown', () async {
    final record = paymentRecordFromApi(_paidBillPayload());
    final pdf = await buildRentReceiptPdf(record: record);
    expect(pdf, isNotEmpty);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });

  testWidgets('RentReceiptScreen shows electricity reading in Rent Breakdown',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final record = paymentRecordFromApi(_paidBillPayload());
    await tester.pumpWidget(
      MaterialApp(home: RentReceiptScreen(record: record)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    expect(find.text('Rent Breakdown'), findsOneWidget);
    expect(find.text('Monthly Rent'), findsOneWidget);
    expect(find.text('Electricity'), findsOneWidget);
    expect(find.text('Previous Reading'), findsOneWidget);
    expect(find.text('Current Reading'), findsOneWidget);
    expect(find.text('Units Consumed'), findsOneWidget);
    expect(find.text('Rate'), findsOneWidget);
    expect(find.text('162.00 kWh'), findsOneWidget);
    expect(find.text('172.00 kWh'), findsOneWidget);
    expect(find.text('10.00 kWh'), findsOneWidget);
    expect(find.text('\u20B910 / unit'), findsOneWidget);
    expect(find.text('Maintenance'), findsOneWidget);
    expect(find.text('Other Dues'), findsOneWidget);
    expect(find.text('Total Bill'), findsWidgets);
    expect(find.text('Balance Due'), findsOneWidget);
    expect(find.text('\u20B9247'), findsWidgets);

    // Values share the same right edge (proper right alignment, no overflow).
    final elecRight = tester.getTopRight(find.text('\u20B9100')).dx;
    expect(tester.getTopRight(find.text('\u20B997')).dx, closeTo(elecRight, 0.5));
    expect(tester.getTopRight(find.text('\u20B950')).dx, closeTo(elecRight, 0.5));
    expect(tester.getTopRight(find.text('\u20B90')).dx, closeTo(elecRight, 0.5));
    final totalFinder = find.text('\u20B9247');
    for (var i = 0; i < totalFinder.evaluate().length; i++) {
      expect(tester.getTopRight(totalFinder.at(i)).dx, closeTo(elecRight, 0.5));
    }
  });
}
