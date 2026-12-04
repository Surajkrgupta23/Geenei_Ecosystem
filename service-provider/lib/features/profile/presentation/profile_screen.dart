import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/partner_header_banner.dart';
import '../../auth/presentation/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic>? provider;
  final VoidCallback? onBack;
  final ValueChanged<Map<String, dynamic>>? onProviderUpdated;

  const ProfileScreen({
    super.key,
    this.provider,
    this.onBack,
    this.onProviderUpdated,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _provider;
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();
  Uint8List? _uploadedPhotoBytes;
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _provider = widget.provider;
    AppFirebaseService.logEvent('profile_viewed');
    _loadProfileData();
  }

  Future<void> _pickAndUploadPhoto() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 80,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);
      final dataUri = 'data:image/jpeg;base64,$base64Str';

      setState(() {
        _uploadedPhotoBytes = bytes;
        _isUploadingPhoto = true;
      });

      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.post(
        '',
        queryParameters: {'action': 'update-profile-photo'},
        data: {'profile_photo_base64': dataUri},
        options: token != null ? Options(headers: {'Authorization': 'Bearer $token'}) : null,
      );

      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);

      if (response.data != null && response.data['success'] == true) {
        AppFirebaseService.logEvent('profile_photo_updated', parameters: {'synced': 1});
        final newPhoto = response.data['data']?['profile_photo'] ?? dataUri;
        final updatedMap = Map<String, dynamic>.from(_provider ?? {});
        updatedMap['profile_photo'] = newPhoto;
        setState(() {
          _provider = updatedMap;
        });
        await ApiClient.saveProvider(updatedMap);
        widget.onProviderUpdated?.call(updatedMap);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ प्रोफाइल फोटो सफलतापूर्वक अपडेट हुई (Photo updated successfully)'),
            backgroundColor: Color(0xFF059669),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        // Fallback: save dataUri locally so photo renders immediately
        final updatedMap = Map<String, dynamic>.from(_provider ?? {});
        updatedMap['profile_photo'] = dataUri;
        setState(() {
          _provider = updatedMap;
        });
        await ApiClient.saveProvider(updatedMap);
        widget.onProviderUpdated?.call(updatedMap);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ प्रोफाइल फोटो सेट हो गई (Profile photo set)'),
            backgroundColor: Color(0xFF059669),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      if (_uploadedPhotoBytes != null) {
        final base64Str = base64Encode(_uploadedPhotoBytes!);
        final dataUri = 'data:image/jpeg;base64,$base64Str';
        final updatedMap = Map<String, dynamic>.from(_provider ?? {});
        updatedMap['profile_photo'] = dataUri;
        setState(() {
          _provider = updatedMap;
        });
        await ApiClient.saveProvider(updatedMap);
        widget.onProviderUpdated?.call(updatedMap);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ प्रोफाइल फोटो सेट हो गई (Profile photo saved)'),
            backgroundColor: Color(0xFF059669),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _loadProfileData() async {
    if (_provider == null || _provider!.isEmpty) {
      final cached = await ApiClient.getProvider();
      if (cached != null && mounted) {
        setState(() => _provider = cached);
      }
    }

    try {
      final token = await ApiClient.getToken();
      if (token == null) return;
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.status},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      if (response.data != null && response.data['success'] == true) {
        final data = response.data['data'];
        if (data is Map<String, dynamic>) {
          setState(() => _provider = data);
          await ApiClient.saveProvider(data);
          widget.onProviderUpdated?.call(data);
        }
      }
    } catch (_) {}
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = (_provider?['name'] as String?)?.trim() ?? 'Service Partner';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'P';
    final photo = (_provider?['profile_photo'] as String?)?.trim();
    final category = (_provider?['category'] as String?) ?? 'All Services';
    final city = (_provider?['city'] as String?) ?? (_provider?['district_name'] as String?) ?? '-';
    final phone = (_provider?['phone'] as String?) ?? '-';
    final email = (_provider?['email'] as String?) ?? '-';
    final pacs = (_provider?['pacs_name'] as String?) ?? '-';
    final block = (_provider?['block_name'] as String?) ?? '-';
    final district = (_provider?['district_name'] as String?) ?? '-';
    final streetAddress = (_provider?['street_address'] as String?)?.trim() ?? '';
    final pincode = (_provider?['pincode'] as String?)?.trim() ?? '';
    final rawLat = _provider?['latitude'];
    final rawLng = _provider?['longitude'];
    final gpsText = (rawLat != null && rawLng != null)
        ? '${double.tryParse(rawLat.toString())?.toStringAsFixed(4) ?? rawLat}, ${double.tryParse(rawLng.toString())?.toStringAsFixed(4) ?? rawLng}'
        : '-';
    final expYears = (_provider?['experience_years'] as num?)?.toInt() ??
        int.tryParse((_provider?['experience_years'] ?? '0').toString()) ??
        0;
    final bankName = (_provider?['bank_name'] as String?) ?? '-';
    final accHolderName = (_provider?['account_holder_name'] as String?)?.trim() ?? '';
    final bankBranch = (_provider?['bank_branch'] as String?)?.trim() ?? '';
    final ifsc = (_provider?['ifsc_code'] as String?) ?? '-';
    final rawAcc = (_provider?['account_number'] as String?) ?? '';
    final maskedAcc = rawAcc.length > 4 ? '•••• •••• ${rawAcc.substring(rawAcc.length - 4)}' : (rawAcc.isNotEmpty ? rawAcc : '-');

    String rawId = (_provider?['id_number'] as String?) ?? '';
    String idType = ((_provider?['id_type'] as String?) ?? 'Aadhaar').toUpperCase();
    if (rawId.isEmpty && _provider?['documents'] is List && (_provider!['documents'] as List).isNotEmpty) {
      final docs = _provider!['documents'] as List;
      final firstDoc = docs.first;
      if (firstDoc is Map) {
        rawId = firstDoc['document_number']?.toString() ?? '';
        idType = (firstDoc['document_type']?.toString() ?? 'Aadhaar').toUpperCase();
      }
    }
    final maskedId = rawId.length > 4 ? '•••• •••• ${rawId.substring(rawId.length - 4)}' : (rawId.isNotEmpty ? rawId : '-');

    final status = (_provider?['verification_status'] as String?) ?? 'pending_verification';
    final isVerified = status == 'verified';
    final dynamic rawRadius = _provider?['service_radius'] ?? _provider?['radius'];
    final String radiusText = (rawRadius != null && rawRadius.toString().trim().isNotEmpty)
        ? '${rawRadius} km'
        : '15 km';

    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/register_bg.webp'),
            fit: BoxFit.fill,
            alignment: Alignment.topCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Reusable Brand Header Banner
                          PartnerHeaderBanner(
                            title: 'Partner Profile | मेरी प्रोफाइल',
                            subtitle: AppConfig.appName,
                            leading: IconButton(
                              icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 20),
                              tooltip: 'वापस जाएं',
                              onPressed: _handleBack,
                            ),
                            showAvatar: false,
                          ),
                          const SizedBox(height: 16),

                          // Partner Identity Hero Card
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                              boxShadow: const [
                                BoxShadow(color: Color(0x10FF7A00), blurRadius: 22, offset: Offset(0, 8)),
                              ],
                            ),
                            child: Column(
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    UserAvatar(
                                      photo: photo,
                                      imageBytes: _uploadedPhotoBytes,
                                      initial: initial,
                                      size: 88,
                                      borderWidth: 3.0,
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      right: -2,
                                      child: Material(
                                        color: AppColors.brandOrange,
                                        shape: const CircleBorder(),
                                        elevation: 3,
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: _isUploadingPhoto ? null : _pickAndUploadPhoto,
                                          child: Padding(
                                            padding: const EdgeInsets.all(7),
                                            child: _isUploadingPhoto
                                                ? const SizedBox(
                                                    width: 15,
                                                    height: 15,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons.camera_alt_rounded,
                                                    color: Colors.white,
                                                    size: 16,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                InkWell(
                                  onTap: _isUploadingPhoto ? null : _pickAndUploadPhoto,
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.add_a_photo_outlined, size: 14, color: AppColors.brandOrange),
                                        const SizedBox(width: 5),
                                        Text(
                                          _isUploadingPhoto ? 'अपलोड हो रहा है...' : 'फोटो अपलोड / बदलें',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.brandOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  name,
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.textHeading),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  category,
                                  style: const TextStyle(fontSize: 13, color: AppColors.brandOrangeDark, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '📍 $city',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFFBFDBFE), width: 0.8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.radar_rounded, size: 12, color: Color(0xFF2563EB)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'कार्य दायरा (Range): $radiusText',
                                        style: const TextStyle(
                                          color: Color(0xFF1D4ED8),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isVerified ? const Color(0xFFECFDF5) : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: isVerified ? const Color(0xFFA7F3D0) : const Color(0xFFFDE68A)),
                                  ),
                                  child: Text(
                                    isVerified ? '✓ Verified Partner (सत्यापित सेवा साथी)' : 'KYC सबमिट हुआ (KYC Submitted - Under Review)',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isVerified ? const Color(0xFF047857) : const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Personal Details Card
                          _buildSectionCard(
                            title: 'Personal Details (व्यक्तिगत विवरण)',
                            icon: Icons.person_rounded,
                            iconColor: AppColors.brandOrange,
                            children: [
                              _buildInfoRow('Full Name', name),
                              _buildInfoRow('Mobile Number', phone.isNotEmpty && phone != '-' ? '+91 $phone' : '-'),
                              _buildInfoRow('Email Address', email),
                              _buildInfoRow('Service Categories', category),
                              _buildInfoRow('Work Experience', '$expYears Years'),
                              if (streetAddress.isNotEmpty) _buildInfoRow('Street / Landmark', streetAddress),
                              _buildInfoRow('Service Location / City', pincode.isNotEmpty ? '$city ($pincode)' : city),
                              if (gpsText != '-') _buildInfoRow('GPS Coordinates', gpsText),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // PACS & Regional Info Card
                          _buildSectionCard(
                            title: 'PACS & Region (पैक्स व क्षेत्र विवरण)',
                            icon: Icons.account_balance_rounded,
                            iconColor: const Color(0xFF2563EB),
                            children: [
                              _buildInfoRow('Registered PACS', pacs),
                              _buildInfoRow('Block', block),
                              _buildInfoRow('District', district),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Bank Account Card
                          _buildSectionCard(
                            title: 'Bank Details (बैंक खाता विवरण)',
                            icon: Icons.account_balance_wallet_rounded,
                            iconColor: const Color(0xFF059669),
                            children: [
                              _buildInfoRow('Bank Name', bankName),
                              if (accHolderName.isNotEmpty) _buildInfoRow('Account Holder', accHolderName),
                              if (bankBranch.isNotEmpty) _buildInfoRow('Bank Branch', bankBranch),
                              _buildInfoRow('Account Number', maskedAcc),
                              _buildInfoRow('IFSC Code', ifsc),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // KYC Documents Card
                          _buildSectionCard(
                            title: 'KYC & Verification (केवाईसी विवरण)',
                            icon: Icons.verified_user_rounded,
                            iconColor: const Color(0xFFD97706),
                            children: [
                              _buildInfoRow('KYC Status', isVerified ? 'Verified (स्वीकृत)' : 'KYC सबमिट हुआ (Submitted)'),
                              if (_provider?['documents'] is List && (_provider!['documents'] as List).isNotEmpty)
                                ...((_provider!['documents'] as List).map((doc) {
                                  final dType = doc['document_type']?.toString() ?? 'Document';
                                  final dNum = doc['document_number']?.toString() ?? '';
                                  final masked = dNum.length > 4 ? '•••• •••• ${dNum.substring(dNum.length - 4)}' : (dNum.isNotEmpty ? dNum : '-');
                                  return _buildInfoRow(dType, masked);
                                }).toList())
                              else if (rawId.isNotEmpty)
                                _buildInfoRow('$idType Number', maskedId),
                              _buildInfoRow('Security', '256-Bit SSL Encrypted'),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Logout Button
                          SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                AppFirebaseService.logEvent('logout', parameters: {'source': 'profile_screen'});
                                await ApiClient.clearAuth();
                                if (!context.mounted) return;
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                                  (route) => false,
                                );
                              },
                              icon: const Icon(Icons.logout_rounded, color: Colors.red),
                              label: const Text(
                                'Logout (लॉगआउट)',
                                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.red, fontSize: 14),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFFCA5A5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                backgroundColor: const Color(0xFFFEF2F2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const _BottomWavesBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
        boxShadow: const [
          BoxShadow(color: Color(0x08000000), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.textHeading),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFFFEDD5)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textHeading),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomWavesBar extends StatelessWidget {
  const _BottomWavesBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      width: double.infinity,
      child: CustomPaint(
        painter: _WavePainter(),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bluePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF1D4ED8), Color(0xFF3B82F6)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Rect.fromLTWH(0, 0, size.width * 0.55, size.height));

    final bluePath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.2)
      ..quadraticBezierTo(size.width * 0.18, 0, size.width * 0.38, size.height * 0.55)
      ..quadraticBezierTo(size.width * 0.48, size.height * 0.9, size.width * 0.6, size.height)
      ..close();
    canvas.drawPath(bluePath, bluePaint);

    final orangePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFF7A00), Color(0xFFFF5200)],
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
      ).createShader(Rect.fromLTWH(size.width * 0.4, 0, size.width * 0.6, size.height));

    final orangePath = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width, size.height * 0.15)
      ..quadraticBezierTo(size.width * 0.8, 0, size.width * 0.55, size.height * 0.6)
      ..quadraticBezierTo(size.width * 0.45, size.height * 0.95, size.width * 0.38, size.height)
      ..close();
    canvas.drawPath(orangePath, orangePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
