import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/payment_model.dart';
import '../utils/tenant_details.dart';

final pw.Font _base = pw.Font.helvetica();
final pw.Font _bold = pw.Font.helveticaBold();
final pw.Font _italic = pw.Font.helveticaOblique();

const PdfColor _primary = PdfColor.fromInt(0xFF2A455A);
const PdfColor _dark = PdfColor.fromInt(0xFF1A1A2E);
const PdfColor _muted = PdfColor.fromInt(0xFF6B7280);
const PdfColor _line = PdfColor.fromInt(0xFFE5E7EB);
const PdfColor _success = PdfColor.fromInt(0xFF10B981);
const PdfColor _softPrimary = PdfColor.fromInt(0xFFF1F0FF);
const PdfColor _softSuccess = PdfColor.fromInt(0xFFECFDF5);

String _rs(num value) =>
    'Rs ${value.toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), '')}';

String _date(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Suggested file name for a single month receipt.
String rentReceiptFileName(PaymentRecord record) {
  final month = record.monthLabel.replaceAll(RegExp(r'\s+'), '_');
  return 'Rent_Receipt_${month}_${record.year}.pdf';
}

/// Suggested file name for the combined (all months) receipt bundle.
String rentReceiptBundleFileName() => 'Rent_Receipts_All_Months.pdf';

/// Builds a single-page rent receipt PDF for one month.
Future<Uint8List> buildRentReceiptPdf({required PaymentRecord record}) {
  return buildRentReceiptsPdf(records: [record]);
}

/// Builds one receipt page per [records] entry in a single PDF document.
Future<Uint8List> buildRentReceiptsPdf({
  required List<PaymentRecord> records,
}) async {
  final doc = pw.Document();
  for (final record in records) {
    doc.addPage(_receiptPage(record));
  }
  return doc.save();
}

/// Opens the system print / "Save as PDF" dialog for a single month.
Future<void> downloadRentReceiptPdf(PaymentRecord record) async {
  final bytes = await buildRentReceiptPdf(record: record);
  await Printing.layoutPdf(
    name: rentReceiptFileName(record),
    onLayout: (_) async => bytes,
  );
}

/// Downloads every month receipt as one multi-page PDF.
Future<void> downloadRentReceiptBundlePdf(List<PaymentRecord> records) async {
  final bytes = await buildRentReceiptsPdf(records: records);
  await Printing.layoutPdf(
    name: rentReceiptBundleFileName(),
    onLayout: (_) async => bytes,
  );
}

/// Opens the platform share sheet with the receipt PDF attached.
Future<void> shareRentReceiptPdf(PaymentRecord record) async {
  final bytes = await buildRentReceiptPdf(record: record);
  await Printing.sharePdf(bytes: bytes, filename: rentReceiptFileName(record));
}

pw.Page _receiptPage(PaymentRecord record) {
  final paidAmount = record.paidAmount ?? record.amountDue;
  final balance = (record.amountDue - paidAmount).clamp(0, double.infinity);
  final generatedOn = DateTime.now();

  return pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _header(record, generatedOn),
        pw.SizedBox(height: 16),
        _monthBanner(record, paidAmount),
        pw.SizedBox(height: 12),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: _box(
                title: 'BILLED TO',
                children: [
                  _kv('Tenant', record.tenantName ?? '-'),
                  _kv('Room', record.roomName ?? '-'),
                  _kv('Building', TenantDetails.buildingName),
                  _kv('Address', TenantDetails.propertyAddress),
                ],
              ),
            ),
            pw.SizedBox(width: 10),
            pw.Expanded(
              child: _box(
                title: 'PAYMENT DETAILS',
                children: [
                  _kv(
                    'Payment Date',
                    record.paymentDate == null
                        ? '-'
                        : _date(record.paymentDate!),
                  ),
                  _kv('Method', record.method?.label ?? '-'),
                  _kv('Transaction No.', record.referenceNumber ?? '-'),
                  _kv(
                    'Verified On',
                    record.verificationDate == null
                        ? _date(generatedOn)
                        : _date(record.verificationDate!),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        _box(
          title: 'RENT BREAKDOWN',
          children: [
            _kv('Rent Month', '${record.monthLabel} ${record.year}'),
            _kv('Monthly Rent', _rs(record.amountDue)),
            _kv('Amount Paid', _rs(paidAmount), emphasize: true),
            _kv(
              'Balance Due',
              balance <= 0 ? 'Nil' : _rs(balance),
              valueColor: balance <= 0 ? _success : _dark,
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        _amountStrip(paidAmount),
        pw.Spacer(),
        _signatureRow(record),
        pw.SizedBox(height: 10),
        pw.Container(height: 0.6, color: _line),
        pw.SizedBox(height: 6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'This is a computer generated receipt and does not require a physical signature.',
              style: pw.TextStyle(font: _italic, fontSize: 7.5, color: _muted),
            ),
            pw.Text(
              'Receipt: ${record.receiptNumber ?? '-'}',
              style: pw.TextStyle(font: _base, fontSize: 7.5, color: _muted),
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _header(PaymentRecord record, DateTime generatedOn) {
  return pw.Column(
    children: [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Container(
                width: 34,
                height: 34,
                alignment: pw.Alignment.center,
                decoration: const pw.BoxDecoration(
                  color: _primary,
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
                ),
                child: pw.Text(
                  'RH',
                  style: pw.TextStyle(
                    font: _bold,
                    fontSize: 13,
                    color: PdfColors.white,
                  ),
                ),
              ),
              pw.SizedBox(width: 9),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Rimuksh Homes',
                    style: pw.TextStyle(
                      font: _bold,
                      fontSize: 16,
                      color: _primary,
                    ),
                  ),
                  pw.Text(
                    'ResideNest Rentals',
                    style: pw.TextStyle(font: _base, fontSize: 8, color: _muted),
                  ),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'RENT RECEIPT',
                style: pw.TextStyle(
                  font: _bold,
                  fontSize: 13,
                  color: _dark,
                  letterSpacing: 1.2,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'No: ${record.receiptNumber ?? '-'}',
                style: pw.TextStyle(font: _base, fontSize: 8.5, color: _muted),
              ),
              pw.Text(
                'Generated: ${_date(generatedOn)}',
                style: pw.TextStyle(font: _base, fontSize: 8.5, color: _muted),
              ),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Container(height: 2, color: _primary),
    ],
  );
}

pw.Widget _monthBanner(PaymentRecord record, double paidAmount) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: pw.BoxDecoration(
      color: _softPrimary,
      border: pw.Border.all(color: _primary, width: 0.7),
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'RENT FOR THE MONTH OF',
              style: pw.TextStyle(
                font: _base,
                fontSize: 7.5,
                color: _muted,
                letterSpacing: 1.1,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              '${record.monthLabel} ${record.year}'.toUpperCase(),
              style: pw.TextStyle(
                font: _bold,
                fontSize: 17,
                color: _dark,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'AMOUNT PAID',
              style: pw.TextStyle(
                font: _base,
                fontSize: 7.5,
                color: _muted,
                letterSpacing: 1.1,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              _rs(paidAmount),
              style: pw.TextStyle(
                font: _bold,
                fontSize: 17,
                color: _success,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _amountStrip(double paidAmount) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: pw.BoxDecoration(
      color: _softSuccess,
      border: pw.Border.all(color: _success, width: 0.8),
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'TOTAL AMOUNT RECEIVED',
          style: pw.TextStyle(
            font: _bold,
            fontSize: 9.5,
            color: _dark,
            letterSpacing: 0.6,
          ),
        ),
        pw.Text(
          _rs(paidAmount),
          style: pw.TextStyle(font: _bold, fontSize: 15, color: _success),
        ),
      ],
    ),
  );
}

pw.Widget _signatureRow(PaymentRecord record) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    children: [
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(height: 26),
          pw.Container(width: 120, height: 0.8, color: _muted),
          pw.SizedBox(height: 4),
          pw.Text(
            'Owner Signature',
            style: pw.TextStyle(font: _base, fontSize: 8, color: _muted),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            record.ownerName ?? 'Property Owner',
            style: pw.TextStyle(font: _bold, fontSize: 9, color: _dark),
          ),
        ],
      ),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            'Status',
            style: pw.TextStyle(font: _base, fontSize: 8, color: _muted),
          ),
          pw.SizedBox(height: 3),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: pw.BoxDecoration(
              color: _softSuccess,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              border: pw.Border.all(color: _success, width: 0.6),
            ),
            child: pw.Text(
              'PAID',
              style: pw.TextStyle(
                font: _bold,
                fontSize: 10,
                color: _success,
                letterSpacing: 1.4,
              ),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Thank you for paying on time!',
            style: pw.TextStyle(font: _italic, fontSize: 8, color: _muted),
          ),
        ],
      ),
    ],
  );
}

pw.Widget _box({
  required String title,
  required List<pw.Widget> children,
}) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(11),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _line),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            font: _bold,
            fontSize: 8,
            color: _muted,
            letterSpacing: 1.1,
          ),
        ),
        pw.SizedBox(height: 6),
        ...children,
      ],
    ),
  );
}

pw.Widget _kv(
  String label,
  String value, {
  bool emphasize = false,
  PdfColor? valueColor,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2.6),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(font: _base, fontSize: 8.8, color: _muted),
        ),
        pw.Spacer(),
        pw.Text(
          value,
          style: pw.TextStyle(
            font: emphasize ? _bold : _base,
            fontSize: 9,
            color: valueColor ?? _dark,
          ),
        ),
      ],
    ),
  );
}
