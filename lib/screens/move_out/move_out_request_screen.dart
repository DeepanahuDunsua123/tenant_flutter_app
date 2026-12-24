import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/move_out_model.dart';
import '../../models/payment_model.dart';
import '../../services/api_client.dart';
import '../../services/dashboard_service.dart';
import '../../services/move_out_service.dart';
import '../../services/session_manager.dart';
import '../../utils/app_colors.dart';
import 'move_out_status_screen.dart';

class MoveOutRequestScreen extends StatefulWidget {
  const MoveOutRequestScreen({super.key});

  @override
  State<MoveOutRequestScreen> createState() => _MoveOutRequestScreenState();
}

class _MoveOutRequestScreenState extends State<MoveOutRequestScreen> {
  final _formKey = GlobalKey<FormState>();

  DateTime? _requestedDate;
  String? _reason;
  bool _acknowledged = false;
  bool _submitting = false;

  bool _loading = true;
  String? _error;
  bool _canRequest = false;
  String? _eligibilityReason;
  MoveOutRequest? _latest;
  int _minNoticeDays = 30;
  DateTime? _earliestDate;

  String _tenantName = '';
  String _roomNumber = '';
  String _propertyAddress = '';
  double _monthlyRent = 0;
  DateTime? _moveInDate;

  final List<Map<String, String>> _reasons = [
    {'label': 'Relocating to another city', 'icon': 'Icons.location_city'},
    {'label': 'Job / work relocation', 'icon': 'Icons.business_center'},
    {'label': 'End of lease term', 'icon': 'Icons.calendar_month'},
    {'label': 'Purchasing own property', 'icon': 'Icons.home_work'},
    {'label': 'Family / personal reasons', 'icon': 'Icons.family_restroom'},
    {'label': 'Other', 'icon': 'Icons.more_horiz'},
  ];

  @override
  void initState() {
    super.initState();
    _load(showSpinner: false);
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final overview = await MoveOutService.instance.fetchOverview();
      DashboardData? dashboard;
      if (overview.latest == null) {
        dashboard = await DashboardService.instance.fetchDashboard();
      }
      if (!mounted) return;
      final latest = overview.latest;
      setState(() {
        _latest = latest;
        _canRequest = overview.canRequest;
        _eligibilityReason = overview.eligibilityReason;
        _minNoticeDays = overview.minNoticeDays;
        _earliestDate = overview.earliestMoveOutDate;
        if (latest != null) {
          _tenantName = latest.tenantName;
          _roomNumber = latest.roomNumber;
          _propertyAddress = latest.propertyAddress;
          _monthlyRent = latest.monthlyRent;
          _moveInDate = latest.moveInDate;
        } else if (dashboard != null) {
          _tenantName = dashboard.tenantName;
          _roomNumber = dashboard.roomLabel;
          _propertyAddress = dashboard.propertyAddress;
          _monthlyRent = dashboard.monthlyRent;
          _moveInDate = dashboard.moveInDate;
        }
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isAuthError) {
        await SessionManager.clear();
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
        }
        return;
      }
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load move-out details. Please try again.';
      });
    }
  }

  int get _noticeDays {
    if (_requestedDate == null) return 0;
    return _dateOnly(_requestedDate!).difference(_dateOnly(DateTime.now())).inDays;
  }

  Future<void> _pickDate() async {
    final now = _dateOnly(DateTime.now());
    final minDays = _minNoticeDays > 0 ? _minNoticeDays : 30;
    final firstAllowed = _earliestDate != null
        ? _dateOnly(_earliestDate!)
        : now.add(Duration(days: minDays));
    final lastAllowed = now.add(const Duration(days: 365));
    var initial = _requestedDate ?? firstAllowed;
    if (initial.isBefore(firstAllowed)) initial = firstAllowed;
    if (initial.isAfter(lastAllowed)) initial = lastAllowed;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstAllowed,
      lastDate: lastAllowed,
      helpText: 'Select preferred move-out date',
    );
    if (picked != null) {
      setState(() => _requestedDate = picked);
    }
  }

  void _toast(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: GoogleFonts.poppins()),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_requestedDate == null) {
      _toast('Please select a preferred move-out date', AppColors.error);
      return;
    }
    if (_reason == null) {
      _toast('Please select a reason for moving out', AppColors.error);
      return;
    }
    if (!_acknowledged) {
      _toast('Please acknowledge the notice period', AppColors.error);
      return;
    }
    setState(() => _submitting = true);
    try {
      final request = await MoveOutService.instance.submitRequest(
        requestedMoveOutDate: _requestedDate!,
        reason: _reason!,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSuccess(request);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isAuthError) {
        await SessionManager.clear();
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
        }
        return;
      }
      setState(() => _submitting = false);
      _toast(e.message, AppColors.error);
      // The server may have rejected because a request already exists.
      if (e.statusCode == 409) {
        await _load(showSpinner: false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _toast('Unable to submit move-out request. Please try again.', AppColors.error);
    }
  }

  void _showSuccess(MoveOutRequest request) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 42,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Move-Out Request Submitted',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your request is now pending. The owner has been notified and will review it.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MoveOutStatusScreen(request: request),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'View Request Status',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 14),
            Text('Loading move-out details...'),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  size: 40,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Unable to load move-out details',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  'Try Again',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!_canRequest) {
      return _buildUnavailableView();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIntakeCard(),
            const SizedBox(height: 16),
            _buildDateCard(),
            const SizedBox(height: 16),
            _buildReasonCard(),
            const SizedBox(height: 16),
            _buildNoticeCard(),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Icon(Icons.logout_rounded, size: 20),
                label: Text(
                  _submitting ? 'Submitting...' : 'Submit Move-Out Request',
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  elevation: 3,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'By submitting, the owner will be notified immediately. Your tenancy and payment history will always be preserved.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.textHint,
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildUnavailableView() {
    final latest = _latest;
    final hasRequest = latest != null;
    final title = hasRequest
        ? 'You already have a move-out request'
        : 'Move-out request unavailable';
    final reason = _eligibilityReason ??
        (hasRequest
            ? 'Your ${latest.status.label.toLowerCase()} request is being processed.'
            : 'You need an active room assignment to submit a move-out request.');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: (hasRequest
                            ? latest.status.color
                            : AppColors.textHint)
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasRequest
                        ? Icons.hourglass_top_rounded
                        : Icons.info_outline_rounded,
                    size: 32,
                    color: hasRequest ? latest.status.color : AppColors.textHint,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  reason,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (hasRequest) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: latest.status.background,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      latest.status.label,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: latest.status.color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                MoveOutStatusScreen(request: latest),
                          ),
                        );
                        if (mounted) await _load(showSpinner: false);
                      },
                      icon: const Icon(Icons.timeline_rounded, size: 19),
                      label: Text(
                        'View Request Status',
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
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
                  'Intimate your intention to vacate',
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
        ],
      ),
    );
  }

  Widget _buildIntakeCard() {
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
          _intakeRow(
            Icons.person_rounded,
            'Tenant',
            _tenantName.isEmpty ? '-' : _tenantName,
          ),
          const SizedBox(height: 12),
          _intakeRow(
            Icons.meeting_room_rounded,
            'Room',
            _roomNumber.isEmpty ? '-' : _roomNumber,
          ),
          const SizedBox(height: 12),
          _intakeRow(
            Icons.location_on_outlined,
            'Property',
            _propertyAddress.isEmpty ? '-' : _propertyAddress,
          ),
          const SizedBox(height: 12),
          _intakeRow(
            Icons.currency_rupee_rounded,
            'Monthly Rent',
            formatRupees(_monthlyRent),
          ),
          const SizedBox(height: 12),
          _intakeRow(
            Icons.calendar_month_rounded,
            'Move-In Date',
            _moveInDate == null ? '-' : formatDateLabel(_moveInDate!),
          ),
        ],
      ),
    );
  }

  Widget _intakeRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textHint),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateCard() {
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
            'Preferred Move-Out Date',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Minimum $_minNoticeDays days notice from today',
            style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textHint),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _pickDate,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: _requestedDate == null
                      ? AppColors.border
                      : AppColors.primary.withValues(alpha: 0.5),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.event_rounded,
                    size: 20,
                    color: _requestedDate == null
                        ? AppColors.textHint
                        : AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _requestedDate == null
                        ? 'Select date'
                        : formatDateLabel(_requestedDate!),
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _requestedDate == null
                          ? AppColors.textHint
                          : AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textHint),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReasonCard() {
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
            'Reason for Move-Out',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: _reasons.map((r) {
              final selected = _reason == r['label'];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => setState(() => _reason = r['label']),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.border,
                        width: selected ? 1.4 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: selected ? AppColors.primary : AppColors.textHint,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            r['label']!,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                              color: selected ? AppColors.primary : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (selected)
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNoticeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 19, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Notice Period',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (_requestedDate != null)
                Text(
                  '$_noticeDays days',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => setState(() => _acknowledged = !_acknowledged),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _acknowledged ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _acknowledged ? AppColors.primary : AppColors.textHint,
                      width: 1.6,
                    ),
                  ),
                  child: _acknowledged
                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'I understand the ${_requestedDate == null ? '$_minNoticeDays-day' : '$_noticeDays-day'} notice period and will vacate on the requested date.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}