import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/move_out_model.dart';
import '../../models/payment_model.dart';
import '../../services/rent_receipt_pdf_service.dart';
import '../../utils/app_colors.dart';
import 'rent_receipt_screen.dart';

/// Month-wise rent receipt downloads. Every paid month gets its own PDF
/// receipt, and all months can also be downloaded as a single document.
class RentReceiptDownloadScreen extends StatefulWidget {
  const RentReceiptDownloadScreen({super.key});

  @override
  State<RentReceiptDownloadScreen> createState() =>
      _RentReceiptDownloadScreenState();
}

class _RentReceiptDownloadScreenState extends State<RentReceiptDownloadScreen> {
  late final List<PaymentRecord> _receipts;

  String? _busyKey;
  bool _bulkBusy = false;

  @override
  void initState() {
    super.initState();
    _receipts = seedPaymentLedger()
        .where((record) => record.status == PaymentStatus.rentPaid)
        .toList()
        .reversed
        .toList();
  }

  String _key(PaymentRecord record) => '${record.monthLabel}-${record.year}';

  double get _totalPaid => _receipts.fold<double>(
        0,
        (sum, record) => sum + (record.paidAmount ?? record.amountDue),
      );

  String get _rangeLabel {
    if (_receipts.isEmpty) return 'No receipts yet';
    final newest = _receipts.first;
    final oldest = _receipts.last;
    return '${oldest.monthLabel} ${oldest.year} \u2013 '
        '${newest.monthLabel} ${newest.year}';
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: GoogleFonts.poppins(fontSize: 13)),
          backgroundColor: isError ? AppColors.error : AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
  }

  Future<void> _download(PaymentRecord record) async {
    if (_busyKey != null || _bulkBusy) return;
    setState(() => _busyKey = _key(record));
    try {
      await downloadRentReceiptPdf(record);
      _showMessage(
        '${record.monthLabel} ${record.year} receipt downloaded',
      );
    } catch (e, st) {
      debugPrint('download error: $e\n$st');
      _showMessage('Could not download the receipt: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _share(PaymentRecord record) async {
    if (_busyKey != null || _bulkBusy) return;
    setState(() => _busyKey = _key(record));
    try {
      await shareRentReceiptPdf(record);
    } catch (e, st) {
      debugPrint('share error: $e\n$st');
      _showMessage('Could not share the receipt: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _downloadAll() async {
    if (_bulkBusy || _busyKey != null || _receipts.isEmpty) return;
    setState(() => _bulkBusy = true);
    try {
      await downloadRentReceiptBundlePdf(_receipts);
      _showMessage('All month receipts downloaded in one PDF');
    } catch (e, st) {
      debugPrint('downloadAll error: $e\n$st');
      _showMessage('Could not download the receipts: $e', isError: true);
    } finally {
      if (mounted) setState(() => _bulkBusy = false);
    }
  }

  void _preview(PaymentRecord record) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RentReceiptScreen(record: record)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _receipts.isEmpty
                  ? _buildEmptyState()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSummaryCard(),
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Select Month',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '${_receipts.length} receipts',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppColors.textHint,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap a month to preview, or download the PDF directly.',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final record in _receipts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _buildReceiptTile(record),
                            ),
                          const SizedBox(height: 8),
                          _buildDownloadAllButton(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: const BoxDecoration(color: Colors.white),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Download Receipts',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Month-wise rent receipts (PDF)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.download_rounded,
              size: 22,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'RECEIPTS READY',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_receipts.length} Months',
            style: GoogleFonts.poppins(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Total rent paid ${formatRupees(_totalPaid)}',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 12),
          Container(height: 0.8, color: Colors.white.withValues(alpha: 0.25)),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.calendar_month_rounded,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _rangeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptTile(PaymentRecord record) {
    final busy = _busyKey == _key(record);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _preview(record),
        onLongPress: () => _share(record),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      record.monthLabel.substring(0, 3).toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      record.year,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${record.monthLabel} ${record.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${record.paidAmountLabel} \u2022 ${record.method?.label ?? 'Paid'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textHint,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Receipt ${record.receiptNumber ?? '-'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Download ${record.monthLabel} ${record.year} PDF',
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : GestureDetector(
                          onTap: () => _download(record),
                          behavior: HitTestBehavior.opaque,
                          child: const Center(
                            child: Icon(
                              Icons.download_rounded,
                              size: 22,
                              color: Colors.white,
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDownloadAllButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _bulkBusy ? null : _downloadAll,
        icon: _bulkBusy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            : const Icon(Icons.picture_as_pdf_rounded, size: 20),
        label: Text(
          _bulkBusy
              ? 'Preparing all receipts...'
              : 'Download All Receipts (PDF)',
          style: GoogleFonts.poppins(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.receipt_long_rounded, size: 48, color: AppColors.textHint),
            const SizedBox(height: 12),
            Text(
              'No paid receipts yet',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your monthly receipt will appear here once rent is paid.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
