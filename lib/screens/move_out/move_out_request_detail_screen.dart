import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/move_out_model.dart';
import '../../models/payment_model.dart';
import '../../services/move_out_service.dart';
import '../../utils/app_colors.dart';
import 'move_out_statement_screen.dart';

/// Tenant-facing, read-only view of a move-out request. Owner actions such as
/// approving, rejecting or releasing a request are handled by the owner panel,
/// never from the tenant app.
class MoveOutRequestDetailScreen extends StatefulWidget {
  final MoveOutRequest request;

  const MoveOutRequestDetailScreen({super.key, required this.request});

  @override
  State<MoveOutRequestDetailScreen> createState() =>
      _MoveOutRequestDetailScreenState();
}

class _MoveOutRequestDetailScreenState
    extends State<MoveOutRequestDetailScreen> {
  late MoveOutRequest _request;

  @override
  void initState() {
    super.initState();
    _request = widget.request;
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final fresh = await MoveOutService.instance.fetchRequest(widget.request.id);
      if (!mounted) return;
      setState(() => _request = fresh);
    } catch (_) {
      // Keep showing the data we already have when refresh fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    final settlement = _request.settlement;
    final roomStatus = _request.roomStatus;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildStatusBanner(),
                      const SizedBox(height: 16),
                      _buildTenantCard(),
                      const SizedBox(height: 16),
                      _buildRequestCard(),
                      const SizedBox(height: 16),
                      _buildTimelineCard(),
                      if (settlement != null) ...[
                        const SizedBox(height: 16),
                        _buildSettlementCard(settlement),
                      ],
                      if (roomStatus != null) ...[
                        const SizedBox(height: 16),
                        _buildRoomStatusCard(roomStatus),
                      ],
                      if (_request.status == MoveOutStatus.released) ...[
                        const SizedBox(height: 20),
                        _buildStatementButton(),
                      ],
                      const SizedBox(height: 30),
                    ],
                  ),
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
                  'Move-Out Request',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${_request.id} • ${_request.roomNumber}',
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _request.status.background,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _request.status.shortLabel,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _request.status.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner() {
    final status = _request.status;
    final (title, subtitle, icon) = switch (status) {
      MoveOutStatus.pending => (
          'Request Submitted',
          'Your move-out request is awaiting owner approval. You will be notified once it is reviewed.',
          Icons.hourglass_top_rounded,
        ),
      MoveOutStatus.approved => (
          'Release Approved',
          _request.releasedDate == null
              ? 'Your move-out has been approved and the room release is being scheduled.'
              : 'Your move-out has been approved. Release is scheduled for ${formatDateLabel(_request.releasedDate!)}.',
          Icons.verified_rounded,
        ),
      MoveOutStatus.released => (
          'Room Released',
          'Your room has been released. The final settlement statement is available below.',
          Icons.check_circle_rounded,
        ),
      MoveOutStatus.rejected => (
          'Request Rejected',
          'The owner rejected this move-out request. Please check the reason below for details.',
          Icons.cancel_rounded,
        ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: status.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: status.color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 25, color: status.color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTenantCard() {
    final building = _request.buildingName?.trim() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tenancy Details',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _detailRow(Icons.person_rounded, 'Tenant', _request.tenantName),
          if (_request.tenantPhone.trim().isNotEmpty)
            _detailRow(Icons.phone_rounded, 'Contact', _request.tenantPhone),
          _detailRow(Icons.meeting_room_rounded, 'Room', _request.roomNumber),
          if (building.isNotEmpty)
            _detailRow(Icons.apartment_rounded, 'Building', building),
          if (_request.propertyAddress.trim().isNotEmpty)
            _detailRow(
              Icons.location_on_outlined,
              'Property',
              _request.propertyAddress,
            ),
          _detailRow(
            Icons.currency_rupee_rounded,
            'Monthly Rent',
            formatRupees(_request.monthlyRent),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textHint),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard() {
    final rejectionReason = _request.rejectionReason?.trim() ?? '';
    final reason = _request.reason.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Request Information',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _infoRow('Move-In Date', formatDateLabel(_request.moveInDate)),
          _infoRow('Requested Move-Out', formatDateLabel(_request.requestedMoveOutDate)),
          if (_request.releasedDate != null)
            _infoRow('Release Date', formatDateLabel(_request.releasedDate!)),
          _infoRow('Notice Period', '${_request.noticePeriodDays} days'),
          _infoRow('Submitted On', formatDateLabel(_request.submittedAt)),
          if (_request.decidedAt != null)
            _infoRow('Decision Date', formatDateLabel(_request.decidedAt!)),
          if (reason.isNotEmpty) _infoRow('Reason', reason),
          if (rejectionReason.isNotEmpty) ...[
            const Divider(height: 22),
            _infoRow('Rejection Reason', rejectionReason, color: AppColors.error),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textHint),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: color ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Activity Timeline',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          if (_request.timeline.isEmpty)
            Text(
              'No activity yet.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textHint,
              ),
            )
          else
            for (var i = 0; i < _request.timeline.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: _request.timeline[i].status.color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _request.timeline[i].status.color,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        _request.timeline[i].status.icon,
                        size: 13,
                        color: _request.timeline[i].status.color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _request.timeline[i].status.label,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (_request.timeline[i].note != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              _request.timeline[i].note!,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                height: 1.35,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 3),
                          Text(
                            formatDateLabel(_request.timeline[i].timestamp),
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppColors.textHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildSettlementCard(Settlement s) {
    final isRefund = s.refundAmount > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_rounded, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Final Settlement Summary',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _summaryRow('Total Rent Charged', formatRupees(s.totalDue)),
          _summaryRow('Total Amount Paid', formatRupees(s.totalPaid)),
          _summaryRow(
            'Outstanding Amount',
            formatRupees(s.outstanding),
            color: AppColors.warning,
          ),
          const Divider(height: 22),
          _summaryRow('Security Deposit', formatRupees(s.securityDeposit)),
          _summaryRow('Deductions', formatRupees(s.deductions)),
          const Divider(height: 22),
          _summaryRow(
            isRefund ? 'Net Refund Payable' : 'Net Payable',
            formatRupees(s.refundAmount),
            color: isRefund ? AppColors.success : AppColors.warning,
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? color, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                color: bold ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                color: color ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomStatusCard(RoomStatus status) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: status.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            status == RoomStatus.available
                ? Icons.check_circle_rounded
                : Icons.meeting_room_rounded,
            color: status.color,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _request.roomNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status == RoomStatus.available
                      ? 'This room is now Available for a new tenant.'
                      : 'Room status: ${status.label}',
                  style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              status.label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: status.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatementButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MoveOutStatementScreen(request: _request),
            ),
          );
        },
        icon: const Icon(Icons.description_rounded, size: 20),
        label: Text(
          'View Final Settlement',
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}
