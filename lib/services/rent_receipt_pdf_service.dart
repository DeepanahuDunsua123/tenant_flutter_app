import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/payment_model.dart';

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

/// Formats [value] as `Rs 1,23,456` (Indian digit grouping, decimals only
/// when non-zero). The Rupee glyph is avoided because the built-in Helvetica
/// PDF font has no Unicode support.
String _rs(num value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final fraction = parts[1];

  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final chunks = <String>[];
    while (rest.length > 2) {
      chunks.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) chunks.insert(0, rest);
    grouped = '${chunks.join(',')},$last3';
  }

  final amount = fraction == '00' ? grouped : '$grouped.$fraction';
  return '${negative ? '-' : ''}Rs $amount';
}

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
  final total = record.billTotal;
  final paidAmount = record.paidAmount ?? total;
  final balance = (total - paidAmount).clamp(0, double.infinity);
  final reading = record.electricityReading;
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
                  _kv(
                    'Bill No.',
                    record.billId == null ? '-' : '#${record.billId}',
                  ),
                  _kv('Receipt No.', record.receiptNumber ?? '-'),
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
            _kv('Monthly Rent', _rs(record.rentAmount)),
            if (record.hasBillBreakdown) ...[
              _kv('Electricity', _rs(record.electricityAmount)),
              if (reading != null)
                _subRows([
                  _kv(
                    'Previous Reading',
                    '${reading.previousReading.toStringAsFixed(2)} kWh',
                    sub: true,
                  ),
                  _kv(
                    'Current Reading',
                    '${reading.currentReading.toStringAsFixed(2)} kWh',
                    sub: true,
                  ),
                  _kv(
                    'Units Consumed',
                    '${reading.unitsConsumed.toStringAsFixed(2)} kWh',
                    sub: true,
                  ),
                  _kv(
                    'Rate',
                    '${_rs(reading.rate)} / unit',
                    sub: true,
                  ),
                ]),
              _kv('Maintenance', _rs(record.maintenanceAmount)),
              _kv('Other Dues', _rs(record.otherDuesAmount)),
            ],
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 4),
              child: pw.Container(height: 0.7, color: _line),
            ),
            _kv(
              'Total Bill',
              _rs(total),
              emphasize: true,
              valueColor: _primary,
            ),
            _kv(
              'Amount Paid',
              _rs(paidAmount),
              emphasize: true,
              valueColor: _success,
            ),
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
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                'This is a computer generated receipt and does not require a physical signature.',
                style: pw.TextStyle(font: _italic, fontSize: 7.5, color: _muted),
              ),
            ),
            pw.SizedBox(width: 10),
            pw.Text(
              'Receipt: ${record.receiptNumber ?? '-'}',
              textAlign: pw.TextAlign.right,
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
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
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
                    'RR',
                    style: pw.TextStyle(
                      font: _bold,
                      fontSize: 13,
                      color: PdfColors.white,
                    ),
                  ),
                ),
                pw.SizedBox(width: 9),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        record.ownerName ?? 'Rent Receipt',
                        style: pw.TextStyle(
                          font: _bold,
                          fontSize: 16,
                          color: _primary,
                        ),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Text(
                        record.roomName ?? 'Rent Payment Receipt',
                        style: pw.TextStyle(
                          font: _base,
                          fontSize: 8,
                          color: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'RENT RECEIPT',
                textAlign: pw.TextAlign.right,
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
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(font: _base, fontSize: 8.5, color: _muted),
              ),
              pw.Text(
                'Generated: ${_date(generatedOn)}',
                textAlign: pw.TextAlign.right,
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
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Column(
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
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'AMOUNT PAID',
                textAlign: pw.TextAlign.right,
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
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  font: _bold,
                  fontSize: 17,
                  color: _success,
                ),
              ),
            ],
          ),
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
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Text(
            'TOTAL AMOUNT RECEIVED',
            style: pw.TextStyle(
              font: _bold,
              fontSize: 9.5,
              color: _dark,
              letterSpacing: 0.6,
            ),
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Text(
          _rs(paidAmount),
          textAlign: pw.TextAlign.right,
          style: pw.TextStyle(font: _bold, fontSize: 15, color: _success),
        ),
      ],
    ),
  );
}

pw.Widget _signatureRow(PaymentRecord record) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    children: [
      pw.Expanded(
        child: pw.Column(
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
      ),
      pw.SizedBox(width: 12),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            'Status',
            textAlign: pw.TextAlign.right,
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
            textAlign: pw.TextAlign.right,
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

/// Groups related sub-rows (e.g. electricity meter readings) under a subtle
/// left accent bar so they read as part of the parent line.
pw.Widget _subRows(List<pw.Widget> children) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(left: 2, top: 1, bottom: 2),
    child: pw.Container(
      padding: const pw.EdgeInsets.only(left: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          left: pw.BorderSide(color: _line, width: 1.6),
        ),
      ),
      child: pw.Column(children: children),
    ),
  );
}

/// Label/value row. Both sides are [pw.Expanded] so long labels or values
/// wrap instead of overflowing, and every value shares the same right edge.
pw.Widget _kv(
  String label,
  String value, {
  bool emphasize = false,
  PdfColor? valueColor,
  bool sub = false,
}) {
  return pw.Padding(
    padding: pw.EdgeInsets.symmetric(vertical: sub ? 1.9 : 2.6),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          flex: 5,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              font: _base,
              fontSize: sub ? 8.2 : 8.8,
              color: _muted,
            ),
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          flex: 6,
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              font: emphasize ? _bold : _base,
              fontSize: sub ? 8.4 : 9,
              color: valueColor ?? _dark,
            ),
          ),
        ),
      ],
    ),
  );
}
