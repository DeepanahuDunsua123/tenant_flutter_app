import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/move_out_model.dart';
import '../models/payment_model.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/dashboard_service.dart';
import '../services/owner_info_service.dart';
import '../services/profile_service.dart';
import '../services/session_manager.dart';
import '../utils/api_json.dart';
import '../utils/app_colors.dart';
import 'move_out/move_out_request_screen.dart';
import 'move_out/move_out_status_screen.dart';

class TenantProfileScreen extends StatefulWidget {
  const TenantProfileScreen({super.key});

  @override
  State<TenantProfileScreen> createState() => _TenantProfileScreenState();
}

class _TenantProfileScreenState extends State<TenantProfileScreen> {
  bool _loading = true;
  String? _error;

  String _name = '';
  String _email = '';
  String _phone = '';
  String _address = '';
  String _emergencyContact = '';
  String _verifyStatus = 'pending';
  bool _isVerified = false;
  String? _profileImageUrl;

  String _roomLabel = '-';
  String _roomShort = '-';
  String _roomLine = '-';
  String _buildingName = '-';
  String _propertyAddress = '-';
  String _leasePeriod = '-';
  double _monthlyRent = 0;
  double _securityDeposit = 0;
  double _totalPaid = 0;
  DateTime? _leaseEndDate;
  MoveOutRequest? _moveOut;

  String? _faqLink;
  String? _termsLink;
  String? _privacyLink;

  String? _ownerName;
  String? _ownerEmail;
  String? _ownerMobile;

  bool _notificationsEnabled = true;
  bool _rentRemindersEnabled = true;
  bool _newsletterEnabled = false;

  String? _documentImageUrl;
  String _documentTypeLabel = 'ID Proof';
  String _documentStatus = 'Not uploaded';

  static const Map<String, String> _docTypeLabels = {
    'aadhar': 'Aadhaar Card',
    'aadhaar': 'Aadhaar Card',
    'pan': 'PAN Card',
    'driving_license': 'Driving License',
    'voter_id': 'Voter ID',
  };

  @override
  void initState() {
    super.initState();
    _load(showSpinner: false);
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await DashboardService.instance.fetchDashboard();
      TenantProfile? profile;
      try {
        profile = await ProfileService.instance.fetchProfile();
      } on ApiException catch (e) {
        if (e.isAuthError) rethrow;
        profile = null;
      } catch (_) {
        profile = null;
      }
      OwnerInfo? ownerInfo;
      try {
        ownerInfo = await OwnerInfoService.instance.fetchOwnerInfo();
      } catch (_) {
        // Links are optional; keep the profile usable even if the API fails.
        ownerInfo = null;
      }
      if (!mounted) return;
      setState(() {
        _applyDashboard(data, profile);
        _applyOwnerLinks(ownerInfo);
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
        _error = 'Unable to load your profile. Please try again.';
      });
    }
  }

  void _applyDashboard(DashboardData data, TenantProfile? profile) {
    _name = data.tenantName;
    _email = data.tenantEmail.isEmpty ? '-' : data.tenantEmail;
    _phone = data.tenantPhone.isEmpty ? '-' : data.tenantPhone;
    _address = data.tenantAddress.isEmpty ? '-' : data.tenantAddress;
    _emergencyContact = data.emergencyContact.isEmpty
        ? '-'
        : data.emergencyContact;
    _verifyStatus = data.verifyStatus;
    _isVerified = data.isVerified;

    // Profile photo = selfie uploaded during verification. Prefer the
    // dashboard value and fall back to tenant-profile.php's selfie URL.
    _profileImageUrl =
        resolveTenantProfileImageUrl(data.profileImageUrl) ??
        profile?.selfieImageUrl;

    _roomLabel = data.hasProperty && data.roomLabel.isNotEmpty
        ? data.roomLabel
        : '-';
    _roomShort = data.roomNumber.isNotEmpty
        ? data.roomNumber
        : (data.hasProperty ? data.roomLabel : '-');
    _buildingName = data.buildingName.isEmpty ? '-' : data.buildingName;
    _propertyAddress = data.propertyAddress.isEmpty
        ? '-'
        : data.propertyAddress;
    _roomLine = data.hasProperty
        ? '$_roomLabel \u2022 $_propertyAddress'
        : 'No active room assignment';
    _leasePeriod = data.leasePeriodLabel.isEmpty ? '-' : data.leasePeriodLabel;
    _monthlyRent = data.monthlyRent;
    _securityDeposit = data.securityDeposit;
    _totalPaid = data.totalPaid;
    _leaseEndDate = data.leaseEndDate;
    _moveOut = data.moveOut;
    _applyDocuments(profile);
  }

  void _applyOwnerLinks(OwnerInfo? info) {
    _faqLink = info?.faqUrl;
    _termsLink = info?.termsUrl;
    _privacyLink = info?.privacyUrl;
    _ownerName = info?.ownerName;
    _ownerEmail = info?.ownerEmail;
    _ownerMobile = info?.ownerMobile;
  }

  Future<void> _openOwnerLink(String? url, String feature) async {
    final link = url?.trim() ?? '';
    final uri = link.isEmpty ? null : Uri.tryParse(link);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      _showComingSoon(feature);
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _showComingSoon(feature);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not open the link. Please try again.',
            style: GoogleFonts.poppins(),
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    }
  }

  void _applyDocuments(TenantProfile? profile) {
    final tenant = profile?.tenant ?? const <String, dynamic>{};
    final typeRaw = pickString(tenant, ['id_proof_type']).toLowerCase();
    final imageUrl =
        resolveTenantProfileImageUrl(tenant['id_proof_image_url']) ??
        resolveTenantProfileImageUrl(tenant['id_proof_image']);
    final verifyRaw = pickString(tenant, [
      'verify_status',
    ], fallback: _verifyStatus).toLowerCase();

    _documentImageUrl = imageUrl;
    _documentTypeLabel = _docTypeLabels[typeRaw] ?? 'ID Proof';

    if (_documentImageUrl == null) {
      _documentStatus = 'Not uploaded';
    } else if (verifyRaw == 'verified' || verifyRaw == 'approved') {
      _documentStatus = 'Verified';
    } else if (verifyRaw == 'rejected') {
      _documentStatus = 'Rejected';
    } else if (verifyRaw == 'submitted') {
      _documentStatus = 'Submitted';
    } else if (_isVerified) {
      _documentStatus = 'Verified';
    } else {
      _documentStatus = 'Pending Verification';
    }
  }

  Future<void> _showEditProfile() async {
    final nameController = TextEditingController(text: _name);
    final emailController = TextEditingController(
      text: _email == '-' ? '' : _email,
    );
    final phoneController = TextEditingController(
      text: _phone == '-' ? '' : _phone,
    );
    final emergencyController = TextEditingController(
      text: _emergencyContact == '-' ? '' : _emergencyContact,
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: _EditProfileSheet(
          nameController: nameController,
          emailController: emailController,
          phoneController: phoneController,
          emergencyController: emergencyController,
          onSave: (name, phone, emergency) async {
            try {
              await ProfileService.instance.updateProfile(
                name: name,
                phone: phone,
                emergencyContact: emergency,
              );
              if (!mounted) return null;
              setState(() {
                _name = name;
                _phone = phone;
                _emergencyContact = emergency.isEmpty ? '-' : emergency;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Profile updated',
                    style: GoogleFonts.poppins(),
                  ),
                  backgroundColor: AppColors.success,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
              return null;
            } on ApiException catch (e) {
              if (e.isAuthError) {
                await SessionManager.clear();
                if (mounted) {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/login',
                    (r) => false,
                  );
                }
              }
              return e.message;
            } catch (_) {
              return 'Unable to update profile. Please try again.';
            }
          },
        ),
      ),
    );
  }

  void _showLanguageSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Material(
        color: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Select Language',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _languageOption(context, 'English'),
              _languageOption(context, 'हिंदी'),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _languageOption(BuildContext context, String language) {
    return ListTile(
      leading: const Icon(Icons.translate_rounded, color: AppColors.primary),
      title: Text(language, style: GoogleFonts.poppins(fontSize: 14.5)),
      trailing: const Icon(
        Icons.radio_button_checked_rounded,
        color: AppColors.primary,
        size: 20,
      ),
      onTap: () {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Language set to $language',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      },
    );
  }

  Widget _supportInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textHint,
                  ),
                ),
                const SizedBox(height: 1),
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
      ),
    );
  }

  void _showSupportOptions() {
    final ownerName = _ownerName?.trim() ?? '';
    final ownerEmail = _ownerEmail?.trim() ?? '';
    final ownerMobile = _ownerMobile?.trim() ?? '';
    final hasOwnerDetails =
        ownerName.isNotEmpty || ownerEmail.isNotEmpty || ownerMobile.isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Material(
        color: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.symmetric(vertical: 16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Contact Support',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Reach out to your property owner',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: hasOwnerDetails
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (ownerName.isNotEmpty)
                              _supportInfoRow(
                                Icons.person_outline_rounded,
                                'Owner Name',
                                ownerName,
                              ),
                            if (ownerEmail.isNotEmpty)
                              _supportInfoRow(
                                Icons.email_outlined,
                                'Email',
                                ownerEmail,
                              ),
                            if (ownerMobile.isNotEmpty)
                              _supportInfoRow(
                                Icons.phone_outlined,
                                'Phone',
                                ownerMobile,
                              ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.support_agent_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Owner contact details are not available yet. Please contact your building admin for help with rent, payments, move-out or maintenance.',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Close',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showLogoutDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Logout',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: GoogleFonts.poppins(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Logout',
              style: GoogleFonts.poppins(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _logout();
    }
  }

  Future<void> _logout() async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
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
            Text('Loading profile...'),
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
                'Unable to load profile',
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
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _load(showSpinner: false),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildProfileCard(),
            const SizedBox(height: 16),
            _buildStatsRow(),
            const SizedBox(height: 16),
            _buildPersonalInfo(),
            const SizedBox(height: 16),
            _buildHomeInfo(),
            const SizedBox(height: 16),
            _buildSettings(),
            const SizedBox(height: 16),
            _buildSupport(),
            const SizedBox(height: 16),
            _buildLogoutButton(),
            const SizedBox(height: 40),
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
                  'Profile',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Your account & tenancy details',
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

  Widget _buildProfileCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: ClipOval(child: _buildAvatar()),
                  ),
                  // Positioned(
                  //   bottom: 0,
                  //   right: 0,
                  //   child: GestureDetector(
                  //     onTap: () {
                  //       ScaffoldMessenger.of(context).showSnackBar(
                  //         SnackBar(
                  //           content: Text(
                  //             'Photo editor coming soon',
                  //             style: GoogleFonts.poppins(),
                  //           ),
                  //           backgroundColor: AppColors.textSecondary,
                  //           behavior: SnackBarBehavior.floating,
                  //           shape: RoundedRectangleBorder(
                  //             borderRadius: BorderRadius.circular(10),
                  //           ),
                  //         ),
                  //       );
                  //     },
                  //     child: Container(
                  //       width: 26,
                  //       height: 26,
                  //       decoration: BoxDecoration(
                  //         color: AppColors.secondary,
                  //         shape: BoxShape.circle,
                  //         border: Border.all(color: Colors.white, width: 2),
                  //       ),
                  //       child: const Icon(
                  //         Icons.camera_alt_rounded,
                  //         size: 13,
                  //         color: Colors.white,
                  //       ),
                  //     ),
                  //   ),
                  // ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _name,
                            style: GoogleFonts.poppins(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (_isVerified)
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _email,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _phone,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.home_work_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _roomLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _showEditProfile,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.edit_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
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

  String get _avatarInitial {
    final name = _name.trim();
    if (name.isEmpty) return '?';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }

  Widget _buildInitialAvatar() {
    return Container(
      width: 74,
      height: 74,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        shape: BoxShape.circle,
      ),
      child: Text(
        _avatarInitial,
        style: GoogleFonts.poppins(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    final url = _profileImageUrl?.trim();
    if (url == null || url.isEmpty) return _buildInitialAvatar();
    return Image.network(
      url,
      width: 74,
      height: 74,
      fit: BoxFit.cover,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (context, error, stackTrace) => _buildInitialAvatar(),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        _statCard('Rent Room', _roomShort, AppColors.primary),
        const SizedBox(width: 12),
        _statCard('Total Paid', formatRupees(_totalPaid), AppColors.success),
        const SizedBox(width: 12),
        _statCard(
          'Lease Ends',
          _formatLeaseEnd(_leaseEndDate),
          AppColors.warning,
        ),
      ],
    );
  }

  String _formatLeaseEnd(DateTime? date) {
    if (date == null) return '-';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[date.month - 1];
    final year = (date.year % 100).toString().padLeft(2, '0');
    return '$month $year';
  }

  Widget _statCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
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
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                label == 'Rent Room'
                    ? Icons.meeting_room_rounded
                    : (label == 'Total Paid'
                          ? Icons.payments_rounded
                          : Icons.event_available_rounded),
                size: 18,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPersonalInfo() {
    return _sectionCard(
      title: 'Personal Information',
      trailing: GestureDetector(
        onTap: _showEditProfile,
        child: Text(
          'Edit',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      ),
      child: Column(
        children: [
          _infoRow(Icons.badge_rounded, 'Full Name', _name),
          _infoRow(Icons.mail_outline_rounded, 'Email Address', _email),
          _infoRow(Icons.phone_outlined, 'Mobile Number', _phone),
          _infoRow(
            Icons.emergency_rounded,
            'Emergency Contact',
            _emergencyContact,
          ),
          _infoRow(Icons.location_on_outlined, 'Address', _address),
          // _buildVerificationDocument(),
        ],
      ),
    );
  }

  Widget _buildVerificationDocument() {
    final imageUrl = _documentImageUrl;
    final status = _documentStatus;
    final statusColor = status == 'Verified'
        ? AppColors.success
        : (status == 'Rejected'
              ? AppColors.error
              : (status == 'Not uploaded'
                    ? AppColors.textHint
                    : AppColors.warning));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(color: AppColors.divider, height: 26),
        Row(
          children: [
            Expanded(
              child: Text(
                '$_documentTypeLabel (ID Proof)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (imageUrl == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.badge_outlined,
                  size: 36,
                  color: AppColors.textHint,
                ),
                const SizedBox(height: 8),
                Text(
                  'No ID document uploaded',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'The ID proof image uploaded during profile verification will appear here.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else ...[
          GestureDetector(
            onTap: () => _openDocumentImage(imageUrl),
            child: Container(
              width: double.infinity,
              height: 180,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: AppColors.primary,
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.broken_image_outlined,
                        size: 32,
                        color: AppColors.textHint,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Could not load document image',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.zoom_in_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Tap the document image to view it full screen',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _openDocumentImage(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (dialogContext) {
        final size = MediaQuery.of(dialogContext).size;
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: SizedBox(
            width: size.width,
            height: size.height * 0.82,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$_documentTypeLabel (ID Proof)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                      tooltip: 'Close',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35),
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        child: SizedBox.expand(
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.fallback,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return const Center(
                                child: SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.6,
                                    color: Colors.white,
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) =>
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.broken_image_outlined,
                                        size: 40,
                                        color: Colors.white54,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Could not load document image',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Pinch to zoom',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHomeInfo() {
    final moveOut = _moveOut;
    return _sectionCard(
      title: 'Property & Lease',
      child: Column(
        children: [
          _infoRow(Icons.apartment_rounded, 'Building Name', _buildingName),
          _infoRow(Icons.meeting_room_rounded, 'Room Number', _roomLabel),
          _infoRow(
            Icons.location_on_outlined,
            'Property Address',
            _propertyAddress,
          ),
          _infoRow(Icons.calendar_month_rounded, 'Lease Period', _leasePeriod),
          _infoRow(
            Icons.payments_rounded,
            'Monthly Rent',
            formatRupees(_monthlyRent),
          ),
          _infoRow(
            Icons.policy_rounded,
            'Security Deposit',
            _securityDeposit > 0
                ? '${formatRupees(_securityDeposit)} \u2022 Refundable'
                : '-',
          ),
          const Divider(color: AppColors.divider, height: 1),
          _linkRow(
            Icons.logout_rounded,
            'Request Move-Out',
            moveOut == null
                ? 'Submit your move-out request'
                : 'Status: ${moveOut.status.shortLabel}',
            _openMoveOut,
          ),
        ],
      ),
    );
  }

  Future<void> _openMoveOut() async {
    final request = _moveOut;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            request == null || request.status == MoveOutStatus.rejected
            ? const MoveOutRequestScreen()
            : MoveOutStatusScreen(request: request),
      ),
    );
    if (mounted) await _load(showSpinner: false);
  }

  Widget _buildSettings() {
    return _sectionCard(
      title: 'Settings & Preferences',
      child: Column(
        children: [
          _switchRow(
            Icons.notifications_active_outlined,
            'Push Notifications',
            'Payment & verification alerts',
            _notificationsEnabled,
            (v) => setState(() => _notificationsEnabled = v),
          ),
          _switchRow(
            Icons.alarm_on_outlined,
            'Rent Reminders',
            'Get notified before rent due date',
            _rentRemindersEnabled,
            (v) => setState(() => _rentRemindersEnabled = v),
          ),
          // _switchRow(
          //   Icons.mail_outline_rounded,
          //   'Newsletter',
          //   'Property news & updates',
          //   _newsletterEnabled,
          //   (v) => setState(() => _newsletterEnabled = v),
          // ),
          // const Divider(color: AppColors.divider, height: 1),
          // _linkRow(
          //   Icons.language_rounded,
          //   'Language',
          //   'English',
          //   _showLanguageSheet,
          // ),
          // _linkRow(
          //   Icons.lock_outline_rounded,
          //   'Privacy',
          //   null,
          //   () => _showComingSoon('Privacy Settings'),
          // ),
        ],
      ),
    );
  }

  Widget _buildSupport() {
    return _sectionCard(
      title: 'Help & Support',
      child: Column(
        children: [
          _linkRow(
            Icons.help_outline_rounded,
            'FAQ & Help Center',
            null,
            () => _openOwnerLink(_faqLink, 'Help Center'),
          ),
          _linkRow(
            Icons.support_agent_rounded,
            'Contact Support',
            null,
            _showSupportOptions,
          ),
          _linkRow(
            Icons.description_outlined,
            'Terms & Conditions',
            null,
            () => _openOwnerLink(_termsLink, 'Terms & Conditions'),
          ),
          _linkRow(
            Icons.privacy_tip_outlined,
            'Privacy Policy',
            null,
            () => _openOwnerLink(_privacyLink, 'Privacy Policy'),
          ),
          _linkRow(
            Icons.info_outline_rounded,
            'App Version',
            'v1.0.0 (1)',
            () {},
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _showLogoutDialog,
        icon: const Icon(Icons.logout_rounded, size: 20),
        label: Text(
          'Logout',
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: BorderSide(
            color: AppColors.error.withValues(alpha: 0.5),
            width: 1.4,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: AppColors.error.withValues(alpha: 0.05),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textHint,
                  ),
                ),
                const SizedBox(height: 2),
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
      ),
    );
  }

  Widget _switchRow(
    IconData icon,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: AppColors.textHint,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.primary,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: AppColors.border,
          ),
        ],
      ),
    );
  }

  Widget _linkRow(
    IconData icon,
    String title,
    String? subtitle,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textHint,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textHint,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$feature \u2014 coming soon',
          style: GoogleFonts.poppins(),
        ),
        backgroundColor: AppColors.textSecondary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController emergencyController;

  /// Persists the changes. Returns `null` on success or an error message.
  final Future<String?> Function(String name, String phone, String emergency)
  onSave;

  const _EditProfileSheet({
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.emergencyController,
    required this.onSave,
  });

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  static final RegExp _phonePattern = RegExp(r'^[0-9+()\-\s]{7,20}$');

  String? _validateRequired(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  String? _validatePhone(String? value, {bool required = true}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return required ? 'Mobile number is required' : null;
    }
    if (!_phonePattern.hasMatch(text)) {
      return 'Enter a valid phone number (7-20 digits)';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(
      widget.nameController.text.trim(),
      widget.phoneController.text.trim(),
      widget.emergencyController.text.trim(),
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Navigator.pop(context);
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    IconData? icon,
    bool readOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          readOnly: readOnly,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: readOnly ? AppColors.textSecondary : AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintStyle: GoogleFonts.poppins(
              fontSize: 13.5,
              color: AppColors.textHint,
            ),
            prefixIcon: icon == null
                ? null
                : Icon(icon, size: 20, color: AppColors.textHint),
            suffixIcon: readOnly
                ? const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppColors.textHint,
                  )
                : null,
            filled: true,
            fillColor: AppColors.background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppColors.border, width: 1.2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: AppColors.border, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.6,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: const EdgeInsets.only(left: 20, right: 20, top: 12),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Edit Profile',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Update your personal details',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                _field(
                  label: 'Full Name',
                  controller: widget.nameController,
                  validator: (v) => _validateRequired(v, 'Name'),
                  icon: Icons.person_outline_rounded,
                ),
                _field(
                  label: 'Email Address',
                  controller: widget.emailController,
                  readOnly: true,
                  keyboardType: TextInputType.emailAddress,
                  icon: Icons.mail_outline_rounded,
                ),
                _field(
                  label: 'Mobile Number',
                  controller: widget.phoneController,
                  validator: (v) => _validatePhone(v),
                  keyboardType: TextInputType.phone,
                  icon: Icons.phone_outlined,
                ),
                _field(
                  label: 'Emergency Contact',
                  controller: widget.emergencyController,
                  validator: (v) => _validatePhone(v, required: false),
                  keyboardType: TextInputType.phone,
                  icon: Icons.emergency_rounded,
                ),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: AppColors.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              height: 1.35,
                              color: AppColors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.primary.withValues(
                        alpha: 0.6,
                      ),
                      disabledForegroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 4,
                      shadowColor: AppColors.primary.withValues(alpha: 0.3),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Save Changes',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
