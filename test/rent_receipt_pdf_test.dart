import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/models/move_out_model.dart';
import 'package:tenant_flutter_application/models/payment_model.dart';
import 'package:tenant_flutter_application/services/rent_receipt_pdf_service.dart';

void main() {
  test('buildRentReceiptPdf returns valid non-empty PDF', () async {
    final records = seedPaymentLedger()
        .where((r) => r.status == PaymentStatus.rentPaid)
        .toList();
    final record = records.first;
    final pdf = await buildRentReceiptPdf(record: record);
    expect(pdf, isNotEmpty);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });
  test('buildRentReceiptsPdf (bundle) returns valid PDF', () async {
    final records = seedPaymentLedger()
        .where((r) => r.status == PaymentStatus.rentPaid)
        .toList();
    final pdf = await buildRentReceiptsPdf(records: records);
    expect(pdf, isNotEmpty);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  });
}
