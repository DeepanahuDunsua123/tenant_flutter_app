import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../services/api_client.dart';
import '../services/profile_service.dart';
import '../utils/app_colors.dart';

class ProfileVerificationScreen extends StatefulWidget {
  const ProfileVerificationScreen({super.key});

  @override
  State<ProfileVerificationScreen> createState() =>
      _ProfileVerificationScreenState();
}

class _ProfileVerificationScreenState extends State<ProfileVerificationScreen> {
  static const List<String> _documentTypes = [
    'Aadhaar Card',
    'PAN Card',
    'Voter ID',
    'Driving License',
  ];

  /// Values accepted by tenant-profile.php (`id_proof_type`).
  static const Map<String, String> _documentTypeKeys = {
    'Aadhaar Card': 'aadhar',
    'PAN Card': 'pan',
    'Voter ID': 'voter_id',
    'Driving License': 'driving_license',
  };

  final ImagePicker _picker = ImagePicker();
  final PageController _pageController = PageController();
  final TextEditingController _documentNumberController =
      TextEditingController();
  int _currentPage = 0;
  String? _documentType;
  XFile? _document;
  XFile? _selfie;
  bool _isLoading = false;

  @override
  void dispose() {
    _pageController.dispose();
    _documentNumberController.dispose();
    super.dispose();
  }

  void _toast(String message, Color color) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: GoogleFonts.poppins()),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
  }

  Future<void> _pickDocument(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        // Kept small so the multipart upload finishes well within the
        // server's limits (5MB per file) and the network timeout.
        imageQuality: 75,
        maxWidth: 1280,
      );
      if (file != null && mounted) setState(() => _document = file);
    } catch (_) {
      if (mounted) _toast('Unable to pick document', AppColors.error);
    }
  }

  Future<void> _showDocumentSource() async {
    final source = await showModalBottomSheet<ImageSource>(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppColors.primary,
                ),
                title: Text(
                  'Choose from gallery',
                  style: GoogleFonts.poppins(fontSize: 14),
                ),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_rounded,
                  color: AppColors.primary,
                ),
                title: Text(
                  'Take a photo',
                  style: GoogleFonts.poppins(fontSize: 14),
                ),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (source != null) await _pickDocument(source);
  }

  Future<void> _takeSelfie() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 75,
        maxWidth: 900,
      );
      if (file != null && mounted) setState(() => _selfie = file);
    } catch (_) {
      if (mounted) _toast('Unable to open camera', AppColors.error);
    }
  }

  Future<void> _next() async {
    if (_currentPage == 0) {
      if (_documentType == null) {
        return _toast('Please select a document type', AppColors.error);
      }
      if (_documentNumberController.text.trim().isEmpty) {
        return _toast('Please enter your document number', AppColors.error);
      }
      if (_document == null) {
        return _toast('Please upload your document photo', AppColors.error);
      }
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }

    if (_selfie == null) {
      return _toast('Please take a selfie to continue', AppColors.error);
    }
    if (_isLoading) return;

    // Guard before uploading: the server rejects files over 5MB, and an
    // oversized body can also break the connection mid-request.
    try {
      final docBytes = await File(_document!.path).length();
      final selfieBytes = await File(_selfie!.path).length();
      if (docBytes > 5 * 1024 * 1024) {
        return _toast('ID photo must be 5MB or smaller', AppColors.error);
      }
      if (selfieBytes > 5 * 1024 * 1024) {
        return _toast('Selfie must be 5MB or smaller', AppColors.error);
      }
    } catch (_) {
      // If the size cannot be read, let the server validate instead.
    }

    setState(() => _isLoading = true);
    try {
      await ProfileService.instance.verifyProfile(
        idProofType: _documentTypeKeys[_documentType] ?? 'aadhar',
        idProofNumber: _documentNumberController.text.trim(),
        idProofImagePath: _document!.path,
        selfiePath: _selfie!.path,
      );
      if (!mounted) return;
      _toast('Profile verified successfully!', AppColors.success);
      Navigator.pushReplacementNamed(context, '/dashboard');
    } on ApiException catch (e) {
      if (!mounted) return;
      // Already verified before (upload is one-time only): treat it as
      // success and continue to the dashboard instead of dead-ending.
      if (e.statusCode == 409 ||
          e.message.toLowerCase().contains('already')) {
        _toast('Profile already verified!', AppColors.success);
        Navigator.pushReplacementNamed(context, '/dashboard');
        return;
      }
      _toast(e.message, AppColors.error);
    } catch (_) {
      if (mounted) {
        _toast(
          'Profile verification failed. Please check your connection and try again.',
          AppColors.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Back Button
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _currentPage > 0
                    ? TextButton(
                        onPressed: () => _pageController.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        ),
                        child: Text(
                          'Back',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      )
                    : const SizedBox(height: 48),
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                children: [
                  _buildDocumentPage(),
                  _buildSelfiePage(),
                ],
              ),
            ),

            // Page Indicator
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: SmoothPageIndicator(
                controller: _pageController,
                count: 2,
                effect: ExpandingDotsEffect(
                  activeDotColor: AppColors.primary,
                  dotColor: AppColors.border,
                  dotHeight: 8,
                  dotWidth: 8,
                  expansionFactor: 3,
                  spacing: 6,
                ),
              ),
            ),

            // Action Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    elevation: 5,
                    shadowColor: AppColors.primary.withValues(alpha: 0.3),
                  ),
                  child: _isLoading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Please wait...',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _currentPage == 0 ? 'Next' : 'Verify Profile',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentPage() {
    return _buildPage(
      icon: Container(
        width: 180,
        height: 180,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Container(
            width: 135,
            height: 135,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.badge_outlined,
              size: 64,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
      title: 'Upload ID Proof',
      subtitle: 'Choose one document to verify',
      description:
          'Aadhaar Card, PAN Card, Voter ID or Driving License. Upload a clear photo of the document.',
      extra: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: _documentTypes.map((type) {
              final selected = _documentType == type;
              return ChoiceChip(
                label: Text(
                  type,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                selected: selected,
                showCheckmark: false,
                backgroundColor: AppColors.background,
                selectedColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: selected ? AppColors.primary : AppColors.border,
                  ),
                ),
                onSelected: (_) => setState(() => _documentType = type),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Document number (required by the API)
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: TextField(
              controller: _documentNumberController,
              textCapitalization: TextCapitalization.characters,
              style: GoogleFonts.poppins(
                fontSize: 15,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: _documentType == 'PAN Card'
                    ? 'e.g. ABCDE1234F'
                    : 'Document number',
                hintStyle: GoogleFonts.poppins(
                  color: AppColors.textHint,
                  fontSize: 14,
                ),
                prefixIcon: const Icon(
                  Icons.pin_rounded,
                  color: AppColors.textHint,
                  size: 22,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            button: true,
            label: 'Upload document photo',
            child: GestureDetector(
              onTap: _showDocumentSource,
              child: Container(
                width: double.infinity,
                height: 130,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: _document == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.cloud_upload_outlined,
                            size: 34,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap to upload document photo',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'JPG or PNG',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppColors.textHint,
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(File(_document!.path), fit: BoxFit.cover),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.edit_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelfiePage() {
    return _buildPage(
      icon: Semantics(
        button: true,
        label: 'Take a selfie',
        child: GestureDetector(
          onTap: _takeSelfie,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 180,
                height: 180,
                padding: const EdgeInsets.all(22.5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: ClipOval(
                  child: _selfie == null
                      ? Container(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          child: const Icon(
                            Icons.person_rounded,
                            size: 64,
                            color: AppColors.primary,
                          ),
                        )
                      : Image.file(
                          File(_selfie!.path),
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Icon(
                    Icons.photo_camera_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      title: 'Take a Live Selfie',
      subtitle: 'Make sure your face is clearly visible',
      description:
          'Your selfie is used only to verify your identity. Tap the circle to open the front camera.',
      extra: _selfie != null
          ? Text(
              'Selfie added • Tap to retake',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildPage({
    required Widget icon,
    required String title,
    required String subtitle,
    required String description,
    required Widget extra,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(height: 28),
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 15.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    description,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      color: AppColors.textHint,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  extra,
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
