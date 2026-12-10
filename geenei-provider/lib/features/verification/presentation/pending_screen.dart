import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/widgets/partner_header_banner.dart';
import '../../../core/widgets/remote_announcement_banner.dart';
import '../../auth/presentation/login_screen.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';

class PendingScreen extends StatefulWidget {
  final String? phone;
  final Map<String, dynamic>? initialProviderData;
  const PendingScreen({super.key, this.phone, this.initialProviderData});

  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  bool _isChecking = false;
  bool _isReapplying = false;
  int _unreadCount = 0;
  int _currentTabIndex = 0;
  Map<String, dynamic>? _providerData;
  DateTime? _lastBackPressAt;

  int get _attemptCount {
    final raw = (_providerData?['attempt_count'] as num?)?.toInt() ?? 1;
    return raw < 1 ? 1 : raw;
  }

  int get _maxAttempts {
    final raw = (_providerData?['max_attempts'] as num?)?.toInt() ?? 3;
    return raw < 1 ? 3 : raw;
  }

  int get _remainingAttempts {
    final rem = (_providerData?['remaining_attempts'] as num?)?.toInt();
    if (rem != null) return rem < 0 ? 0 : rem;
    final diff = _maxAttempts - _attemptCount;
    return diff < 0 ? 0 : diff;
  }

  Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  void _switchTab(int index) {
    if (_currentTabIndex == index) return;
    setState(() => _currentTabIndex = index);
  }

  void _handleBackPressed() {
    if (_currentTabIndex != 0) {
      _switchTab(0);
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressAt == null ||
        now.difference(_lastBackPressAt!) > const Duration(seconds: 2)) {
      _lastBackPressAt = now;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('ऐप बंद करने के लिए दोबारा Back दबाएँ'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    SystemNavigator.pop();
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialProviderData != null) {
      _providerData = widget.initialProviderData;
    }
    AppFirebaseService.logEvent('verification_status_viewed', parameters: {
      'status': (_providerData?['verification_status'] ?? 'pending_verification').toString(),
    });
    AppFirebaseService.triggerInAppEvent('verification_pending_viewed');
    _initData();
  }

  @override
  void didUpdateWidget(covariant PendingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialProviderData != oldWidget.initialProviderData &&
        widget.initialProviderData != null) {
      _providerData = widget.initialProviderData;
    }
  }

  Future<void> _initData() async {
    // 1. Try local cache first for instant display
    final cached = await ApiClient.getProvider();
    if (cached != null && mounted) {
      setState(() {
        _providerData ??= cached;
      });
    }
    // 2. Fetch fresh from backend & ensure FCM token synced
    NotificationService.initialize().then((_) => NotificationService.ensureTokenSynced());
    await Future.wait([
      _fetchProviderInfo(),
      _fetchUnreadCount(),
    ]);
  }

  Future<void> _fetchUnreadCount() async {
    try {
      final token = await ApiClient.getToken();
      if (token == null || token.isEmpty) return;
      final res = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.notifications},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      if (res.data != null && res.data['success'] == true) {
        final payload = res.data['data'] as Map<String, dynamic>?;
        setState(() {
          _unreadCount = (payload?['unread_count'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchProviderInfo() async {
    try {
      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.status},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      if (response.data != null && response.data['success'] == true) {
        final data = response.data['data'];
        if (data is Map<String, dynamic>) {
          setState(() {
            _providerData = data;
          });
          await ApiClient.saveProvider(data);
        }
      }
    } catch (_) {}
  }

  Future<void> _checkStatus() async {
    setState(() => _isChecking = true);
    try {
      final token = await ApiClient.getToken();
      final response = await ApiClient.dio.get(
        '',
        queryParameters: {'action': ApiEndpoints.status},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (!mounted) return;
      setState(() => _isChecking = false);

      final data = response.data;
      if (data != null && data['success'] == true) {
        final providerMap = data['data'];
        if (providerMap is Map<String, dynamic>) {
          setState(() {
            _providerData = providerMap;
          });
          await ApiClient.saveProvider(providerMap);
        }

        final status = data['data']?['verification_status'];
        AppFirebaseService.logEvent('verification_refreshed', parameters: {
          'status': (status ?? 'pending_verification').toString(),
        });
        if (status == 'verified') {
          AppFirebaseService.logEvent('verification_status_changed', parameters: {
            'new_status': 'verified',
          });
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const DashboardScreen()),
            (route) => false,
          );
        } else if (status == 'rejected') {
          final String msg = _attemptCount < _maxAttempts
              ? 'आवेदन अस्वीकृत — आप पुनः आवेदन कर सकते हैं ($_remainingAttempts अवसर शेष)'
              : 'आवेदन अस्वीकृत (सभी $_maxAttempts अवसर पूर्ण हो चुके हैं)';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: const Color(0xFFDC2626),
            ),
          );
        } else {
          final String msg = status == 'under_review'
              ? 'Level 2: एडमिन साक्षात्कार व समीक्षा प्रक्रियाधीन'
              : 'Level 1: समिति दस्तावेज़ जांच प्रगति पर है';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: AppColors.brandOrangeDark,
            ),
          );
        }
      } else {
        final msg = data?['message'] ?? 'Unable to check verification status';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isChecking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Network error. Please try again.')),
      );
    }
  }

  Future<void> _openReapplySheet() async {
    final remarksController = TextEditingController();
    final docs = _asMapList(_providerData?['documents']);
    String selectedDocType = docs.isNotEmpty
        ? (docs.first['document_type']?.toString() ?? 'Aadhaar Card')
        : 'Aadhaar Card';
    final docNumController = TextEditingController(
      text: docs.isNotEmpty ? (docs.first['document_number']?.toString() ?? '') : '',
    );

    String? photoBase64;
    String? photoName;
    String? docBase64;
    String? docFileName;
    String? sheetError;
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            Future<void> pickImage({required bool isDoc}) async {
              try {
                final picker = ImagePicker();
                final picked = await picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1200,
                  imageQuality: 85,
                );
                if (picked == null) return;
                final bytes = await picked.readAsBytes();
                final encoded = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                setSheetState(() {
                  if (isDoc) {
                    docBase64 = encoded;
                    docFileName = picked.name;
                  } else {
                    photoBase64 = encoded;
                    photoName = picked.name;
                  }
                  sheetError = null;
                });
              } catch (_) {
                setSheetState(() => sheetError = 'फ़ाइल चुनने में समस्या हुई, कृपया पुनः प्रयास करें।');
              }
            }

            Future<void> handleSubmit() async {
              final remarks = remarksController.text.trim();
              if (docBase64 != null && docNumController.text.trim().isEmpty) {
                setSheetState(() => sheetError = 'संलग्न दस्तावेज़ का नंबर दर्ज करें।');
                return;
              }
              setSheetState(() {
                submitting = true;
                sheetError = null;
              });
              setState(() => _isReapplying = true);

              final List<Map<String, dynamic>> uploadDocs = [];
              if (docBase64 != null && docNumController.text.trim().isNotEmpty) {
                uploadDocs.add({
                  'type': selectedDocType,
                  'number': docNumController.text.trim(),
                  'file_base64': docBase64,
                });
              }

              final errMsg = await _submitReapply(
                remarks: remarks,
                profilePhotoBase64: photoBase64,
                documents: uploadDocs,
              );

              if (mounted) {
                setState(() => _isReapplying = false);
              }
              if (errMsg == null) {
                if (ctx.mounted) Navigator.pop(ctx);
              } else {
                setSheetState(() {
                  submitting = false;
                  sheetError = errMsg;
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Icons.autorenew_rounded, color: AppColors.brandOrangeDark, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'पुनः आवेदन (प्रयास #${_attemptCount + 1}/$_maxAttempts)',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textHeading,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'अस्वीकृति के कारण को सुधारते हुए विवरण व दस्तावेज़ पुनः भेजें (शेष अवसर: $_remainingAttempts)',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: remarksController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'सुधार विवरण / स्पष्टीकरण (Remarks)',
                        hintText: 'उदा. स्पष्ट आधार फ़ोटो व सही विवरण पुनः संलग्न किए गए हैं...',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: submitting ? null : () => pickImage(isDoc: false),
                      icon: const Icon(Icons.account_circle_outlined, size: 18),
                      label: Text(
                        photoName != null
                            ? 'प्रोफ़ाइल फ़ोटो चयनित: $photoName'
                            : 'नया प्रोफ़ाइल फ़ोटो अपलोड करें (वैकल्पिक)',
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'दस्तावेज़ अपडेट (वैकल्पिक)',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: selectedDocType,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Aadhaar Card', child: Text('Aadhaar Card (आधार कार्ड)')),
                              DropdownMenuItem(value: 'PAN Card', child: Text('PAN Card (पैन कार्ड)')),
                              DropdownMenuItem(value: 'Other KYC', child: Text('अन्य KYC दस्तावेज़')),
                            ],
                            onChanged: submitting
                                ? null
                                : (val) {
                                    if (val != null) {
                                      setSheetState(() => selectedDocType = val);
                                    }
                                  },
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: docNumController,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: 'दस्तावेज़ संख्या (Document Number)',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: submitting ? null : () => pickImage(isDoc: true),
                            icon: const Icon(Icons.upload_file_rounded, size: 18),
                            label: Text(
                              docFileName != null
                                  ? 'फ़ाइल संलग्न: $docFileName'
                                  : 'दस्तावेज़ फ़ोटो चुनें (वैकल्पिक)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (sheetError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        sheetError!,
                        style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: submitting ? null : handleSubmit,
                      icon: submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                      label: Text(
                        submitting ? 'सबमिट हो रहा है...' : 'पुनः आवेदन सबमिट करें',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandOrangeDark,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    remarksController.dispose();
    docNumController.dispose();
  }

  Future<String?> _submitReapply({
    required String remarks,
    String? profilePhotoBase64,
    List<Map<String, dynamic>> documents = const [],
  }) async {
    try {
      final token = await ApiClient.getToken();
      if (token == null || token.isEmpty) {
        return 'सत्र समाप्त हो गया है। कृपया दोबारा लॉगिन करें।';
      }

      final payload = <String, dynamic>{
        if (remarks.isNotEmpty) 'remarks': remarks,
        if (profilePhotoBase64 != null) 'profile_photo_base64': profilePhotoBase64,
        if (documents.isNotEmpty) 'documents': documents,
      };

      final response = await ApiClient.dio.post(
        '',
        queryParameters: {'action': ApiEndpoints.reapplyVerification},
        data: payload,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final resData = response.data;
      if (resData != null && resData['success'] == true) {
        final dataObj = _asMap(resData['data']);
        final updatedProvider = _asMap(dataObj?['provider']);
        if (updatedProvider != null && mounted) {
          setState(() => _providerData = updatedProvider);
          await ApiClient.saveProvider(updatedProvider);
        } else {
          await _fetchProviderInfo();
        }

        await AppFirebaseService.logEvent('verification_reapplied', parameters: {
          'attempt_no': (dataObj?['attempt_count'] as num?)?.toInt() ?? (_attemptCount + 1),
          'remaining_attempts': (dataObj?['remaining_attempts'] as num?)?.toInt() ?? 0,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(resData['message']?.toString() ?? 'पुनः आवेदन सफलतापूर्वक सबमिट हो गया!'),
              backgroundColor: const Color(0xFF059669),
            ),
          );
        }
        return null;
      }

      return resData?['message']?.toString() ?? 'पुनः आवेदन सबमिट करने में त्रुटि हुई।';
    } on DioException catch (e) {
      final serverMsg = _asMap(e.response?.data)?['message']?.toString();
      return serverMsg ?? 'नेटवर्क त्रुटि। कृपया इंटरनेट जांचकर पुनः प्रयास करें।';
    } catch (_) {
      return 'अनपेक्षित त्रुटि हुई। कृपया पुनः प्रयास करें।';
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawName = (_providerData?['name'] as String?)?.trim() ?? '';
    final displayName = rawName.isNotEmpty ? rawName : (widget.phone != null ? 'Partner (${widget.phone})' : 'Service Partner');
    final initial = rawName.isNotEmpty ? rawName[0].toUpperCase() : 'P';
    final photo = (_providerData?['profile_photo'] as String?)?.trim();
    final category = (_providerData?['category'] as String?) ?? 'Service Partner';
    final city = (_providerData?['city'] as String?) ?? (_providerData?['district_name'] as String?) ?? '';
    final pacs = (_providerData?['pacs_name'] as String?) ?? '';
    final district = (_providerData?['district_name'] ?? _providerData?['district'] ?? '').toString().trim();
    final tehsil = (_providerData?['tehsil_name'] ?? _providerData?['tehsil'] ?? '').toString().trim();
    final block = (_providerData?['block_name'] ?? _providerData?['block'] ?? '').toString().trim();
    final samitiParts = <String>[
      if (district.isNotEmpty) 'जिला: $district',
      if (tehsil.isNotEmpty) 'तहसील: $tehsil',
      if (block.isNotEmpty) 'ब्लॉक: $block',
    ];
    final samitiLocation = samitiParts.isNotEmpty ? ' — ${samitiParts.join(', ')}' : '';
    final status = (_providerData?['verification_status'] as String?) ?? 'pending_verification';
    final rejectionReason = (_providerData?['rejection_reason'] as String?)?.trim();
    final bool canShowReapplyButton = (status == 'rejected') && (_attemptCount < _maxAttempts);
    final bool attemptsExhausted = (status == 'rejected') && (_attemptCount >= _maxAttempts);
    final verificationRequests = _asMapList(_providerData?['verification_requests']);

    String pillText = 'Level 1: लंबित';
    Color pillBg = const Color(0xFFFEF3C7);
    Color pillTextColor = const Color(0xFFB45309);
    Color pillBorder = const Color(0xFFFDE68A);
    IconData statusIcon = Icons.pending_actions_rounded;
    String statusTitle = 'समिति सत्यापन लंबित';
    String statusDesc = pacs.isNotEmpty
        ? 'समिति ($pacs$samitiLocation) द्वारा दस्तावेज़ जांच प्रगति पर है।'
        : 'समिति स्तर पर दस्तावेज़ जांच प्रगति पर है।';

    if (status == 'under_review') {
      pillText = 'Level 2: साक्षात्कार';
      pillBg = const Color(0xFFEDE9FE);
      pillTextColor = const Color(0xFF6D28D9);
      pillBorder = const Color(0xFFDDD6FE);
      statusIcon = Icons.record_voice_over_rounded;
      statusTitle = 'एडमिन साक्षात्कार लंबित';
      statusDesc = 'मुख्य एडमिन स्तर पर साक्षात्कार एवं अंतिम समीक्षा प्रक्रियाधीन है।';
    } else if (status == 'rejected') {
      pillText = 'अस्वीकृत';
      pillBg = const Color(0xFFFEE2E2);
      pillTextColor = const Color(0xFFDC2626);
      pillBorder = const Color(0xFFFECACA);
      statusIcon = Icons.cancel_rounded;
      statusTitle = 'आवेदन अस्वीकृत';
      statusDesc = (rejectionReason != null && rejectionReason.isNotEmpty)
          ? 'कारण: $rejectionReason'
          : 'समीक्षा उपरांत आपका आवेदन स्वीकार नहीं किया जा सका।';
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPressed();
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
          boxShadow: [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 12,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: _buildNavTab(
                    index: 0,
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'होम (Home)',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildNavTab(
                    index: 1,
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'प्रोफ़ाइल (Profile)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _currentTabIndex == 1
          ? ProfileScreen(
              provider: _providerData,
              onBack: () => _switchTab(0),
              onProviderUpdated: (updated) {
                if (mounted) {
                  setState(() => _providerData = updated);
                }
              },
            )
          : Container(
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
                          // Reusable Brand Header Banner matching all pages
                          PartnerHeaderBanner(
                            subtitle: 'Partner Portal | सेवा साथी',
                            provider: _providerData,
                            photo: photo,
                            initial: initial,
                            showAvatar: false,
                            unreadCount: _unreadCount,
                            onNotificationTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => NotificationsScreen(provider: _providerData),
                                ),
                              );
                              _fetchUnreadCount();
                            },
                          ),
                          const SizedBox(height: 16),
                          const RemoteAnnouncementBanner(),

                          // Partner Greeting & Verification Status Card
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                              boxShadow: const [
                                BoxShadow(color: Color(0x10FF7A00), blurRadius: 20, offset: Offset(0, 6)),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    UserAvatar(
                                      photo: photo,
                                      initial: initial,
                                      size: 50,
                                      borderWidth: 2,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                              Row(
                                                crossAxisAlignment: CrossAxisAlignment.center,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      displayName,
                                                      style: const TextStyle(
                                                        fontSize: 16.5,
                                                        fontWeight: FontWeight.w900,
                                                        color: AppColors.textHeading,
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: attemptsExhausted
                                                          ? const Color(0xFFFEE2E2)
                                                          : const Color(0xFFF1F5F9),
                                                      borderRadius: BorderRadius.circular(10),
                                                      border: Border.all(
                                                        color: attemptsExhausted
                                                            ? const Color(0xFFFECACA)
                                                            : const Color(0xFFCBD5E1),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'प्रयास $_attemptCount/$_maxAttempts',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w800,
                                                        color: attemptsExhausted
                                                            ? const Color(0xFFB91C1C)
                                                            : AppColors.textSubheading,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          const SizedBox(height: 3),
                                          Text(
                                            category,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.brandOrangeDark,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (city.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(Icons.location_on_rounded, size: 12, color: AppColors.brandOrange),
                                                const SizedBox(width: 3),
                                                Expanded(
                                                  child: Text(
                                                    city,
                                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                const Divider(color: Color(0xFFFFEDD5), height: 1, thickness: 1),
                                const SizedBox(height: 14),

                                // 2-Step Progress Stepper
                                _buildTwoStepTracker(status),

                                // Compact & Sleek Status Info Bar
                                Container(
                                  margin: const EdgeInsets.only(top: 10),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: pillBg.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: pillBorder, width: 1),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: pillBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(statusIcon, color: pillTextColor, size: 18),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              statusTitle,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.textHeading,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              statusDesc,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textSubheading,
                                                height: 1.3,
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
                          ),
                          const SizedBox(height: 18),

                          // Re-Apply Action (Strictly shown ONLY when application status is 'rejected' and < 3 attempts)
                          if (canShowReapplyButton) ...[
                            Container(
                              height: 48,
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFDC2626), Color(0xFFEA580C)],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x30DC2626), blurRadius: 12, offset: Offset(0, 4)),
                                ],
                              ),
                              child: ElevatedButton.icon(
                                key: const Key('reapply_verification_button'),
                                onPressed: _isReapplying ? null : _openReapplySheet,
                                icon: _isReapplying
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : const Icon(Icons.autorenew_rounded, color: Colors.white, size: 20),
                                label: Text(
                                  'पुनः आवेदन करें / Re-Apply ($_remainingAttempts अवसर शेष)',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                              ),
                            ),
                          ] else if (attemptsExhausted) ...[
                            Container(
                              key: const Key('attempts_exhausted_banner'),
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFFECACA), width: 1.2),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.block_rounded, color: Color(0xFFDC2626), size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'अधिकतम $_maxAttempts प्रयास पूर्ण हो चुके हैं। अब पुनः आवेदन उपलब्ध नहीं है — कृपया सहायता केंद्र से संपर्क करें।',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF991B1B),
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (verificationRequests.length > 1) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'प्रयास इतिहास (Attempt History)',
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.textHeading),
                                  ),
                                  const SizedBox(height: 6),
                                  ...verificationRequests.reversed.map((req) {
                                    final int attNo = (req['attempt_no'] as num?)?.toInt() ?? 1;
                                    final String rStatus = (req['status'] ?? 'pending_verification').toString();
                                    final s1 = _asMap(req['step_1_pacs']);
                                    final s2 = _asMap(req['step_2_admin']);
                                    final String? rRemarks = (req['final_remarks']?.toString().trim().isNotEmpty ?? false)
                                        ? req['final_remarks'].toString().trim()
                                        : (s2?['remarks']?.toString().trim().isNotEmpty ?? false)
                                            ? s2!['remarks'].toString().trim()
                                            : s1?['remarks']?.toString().trim();
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '#$attNo',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.brandOrangeDark),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              rRemarks != null && rRemarks.isNotEmpty
                                                  ? '${rStatus.toUpperCase()} — $rRemarks'
                                                  : rStatus.toUpperCase(),
                                              style: const TextStyle(fontSize: 11, color: AppColors.textSubheading),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],

                          // Action Buttons
                          Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: AppColors.brandGradient,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(color: Color(0x35FF6A00), blurRadius: 14, offset: Offset(0, 4)),
                              ],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _isChecking ? null : _checkStatus,
                              icon: _isChecking
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                              label: const Text(
                                'Check Verification Status (स्टेटस जांचें)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          Center(
                            child: TextButton.icon(
                              onPressed: () async {
                                AppFirebaseService.logEvent('logout', parameters: {'source': 'pending_screen'});
                                await ApiClient.clearAuth();
                                if (!mounted) return;
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                                  (route) => false,
                                );
                              },
                              icon: const Icon(Icons.logout_rounded, color: AppColors.textMuted, size: 16),
                              label: const Text('Logout (लॉगआउट)', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 13)),
                            ),
                          ),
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
      ),
    );
  }

  Widget _buildTwoStepTracker(String status) {
    final activeReq = _asMap(_providerData?['active_request']);
    final step1 = _asMap(activeReq?['step_1_pacs']);
    final step2 = _asMap(activeReq?['step_2_admin']);

    final bool l1Rejected = (status == 'rejected') && (step1?['action'] == 'rejected');
    final bool l2Rejected = (status == 'rejected') && (step2?['action'] == 'rejected');
    final bool l1Done =
        (status == 'under_review' || status == 'verified') || (!l1Rejected && step1?['action'] == 'approved');
    final bool l1Active = !l1Done && !l1Rejected &&
        (status == 'pending_verification' || status == 'interview_scheduled' || status == 'pending');
    final bool l2Done = (status == 'verified');
    final bool l2Active = (status == 'under_review');

    final String headerBadgeText = l2Rejected
        ? 'Step 2: अस्वीकृत'
        : l1Rejected
            ? 'Step 1: अस्वीकृत'
            : l2Active
                ? 'Step 2: साक्षात्कार'
                : (l1Done ? 'Step 1: पूर्ण' : 'Step 1: प्रगति पर');

    final Color headerBadgeBg = (l1Rejected || l2Rejected)
        ? const Color(0xFFFEE2E2)
        : l2Active
            ? const Color(0xFFEDE9FE)
            : (l1Done ? const Color(0xFFECFDF5) : const Color(0xFFFEF3C7));

    final Color headerBadgeFg = (l1Rejected || l2Rejected)
        ? const Color(0xFFDC2626)
        : l2Active
            ? const Color(0xFF6D28D9)
            : (l1Done ? const Color(0xFF047857) : const Color(0xFFB45309));

    final List<String> preservedNotes = [];
    if (step1 != null) {
      final actor = (step1['actor_name'] ?? 'समिति').toString().trim();
      final rem = (step1['remarks'] ?? '').toString().trim();
      if (actor.isNotEmpty || rem.isNotEmpty) {
        preservedNotes.add('Step 1 ($actor): ${rem.isNotEmpty ? rem : (l1Rejected ? 'अस्वीकृत' : 'सत्यापित')}');
      }
    }
    if (step2 != null) {
      final actor = (step2['actor_name'] ?? 'एडमिन').toString().trim();
      final rem = (step2['remarks'] ?? '').toString().trim();
      if (actor.isNotEmpty || rem.isNotEmpty) {
        preservedNotes.add('Step 2 ($actor): ${rem.isNotEmpty ? rem : (l2Rejected ? 'अस्वीकृत' : 'सत्यापित')}');
      }
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_outlined, size: 15, color: AppColors.brandOrangeDark),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  '2-चरणीय सत्यापन प्रक्रिया',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: AppColors.textHeading,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: headerBadgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  headerBadgeText,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: headerBadgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Step 1: PACS Level
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                  decoration: BoxDecoration(
                    color: l1Rejected
                        ? const Color(0xFFFEF2F2)
                        : l1Done
                            ? const Color(0xFFECFDF5)
                            : (l1Active ? Colors.white : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: l1Rejected
                          ? const Color(0xFFFECACA)
                          : l1Done
                              ? const Color(0xFFA7F3D0)
                              : (l1Active ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0)),
                      width: (l1Active || l1Rejected) ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: l1Rejected
                              ? const Color(0xFFEF4444)
                              : l1Done
                                  ? const Color(0xFF10B981)
                                  : (l1Active ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1)),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: l1Rejected
                              ? const Icon(Icons.close, color: Colors.white, size: 14)
                              : l1Done
                                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                                  : const Text('1', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Step 1: समिति',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textHeading),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              l1Rejected ? 'अस्वीकृत ❌' : (l1Done ? 'सत्यापित ✅' : 'जांच लंबित ⏳'),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: l1Rejected
                                    ? const Color(0xFFDC2626)
                                    : (l1Done ? const Color(0xFF059669) : const Color(0xFFD97706)),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Arrow
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 3),
                child: Icon(Icons.arrow_forward_rounded, size: 13, color: Color(0xFFCBD5E1)),
              ),

              // Step 2: Main Admin Level
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                  decoration: BoxDecoration(
                    color: l2Rejected
                        ? const Color(0xFFFEF2F2)
                        : l2Done
                            ? const Color(0xFFECFDF5)
                            : (l2Active ? Colors.white : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: l2Rejected
                          ? const Color(0xFFFECACA)
                          : l2Done
                              ? const Color(0xFFA7F3D0)
                              : (l2Active ? const Color(0xFF8B5CF6) : const Color(0xFFE2E8F0)),
                      width: (l2Active || l2Rejected) ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: l2Rejected
                              ? const Color(0xFFEF4444)
                              : l2Done
                                  ? const Color(0xFF10B981)
                                  : (l2Active ? const Color(0xFF8B5CF6) : const Color(0xFFCBD5E1)),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: l2Rejected
                              ? const Icon(Icons.close, color: Colors.white, size: 14)
                              : l2Done
                                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                                  : Text('2', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: l2Active ? Colors.white : const Color(0xFF64748B))),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Step 2: एडमिन',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textHeading),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              l2Rejected
                                  ? 'अस्वीकृत ❌'
                                  : l2Done
                                      ? 'सत्यापित ✅'
                                      : (l2Active ? 'साक्षात्कार ⏳' : 'लंबित 🔒'),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: l2Rejected
                                    ? const Color(0xFFDC2626)
                                    : l2Done
                                        ? const Color(0xFF059669)
                                        : (l2Active ? const Color(0xFF7C3AED) : const Color(0xFF94A3B8)),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (preservedNotes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: preservedNotes
                    .map(
                      (note) => Text(
                        '• $note',
                        style: const TextStyle(fontSize: 10.5, color: AppColors.textSubheading, height: 1.35),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
  Widget _buildNavTab({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isActive = _currentTabIndex == index;
    return InkWell(
      onTap: () => _switchTab(index),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFFFF7ED) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? const Color(0xFFFED7AA) : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              size: 20,
              color: isActive ? AppColors.brandOrange : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: isActive ? AppColors.brandOrangeDark : AppColors.textMuted,
              ),
            ),
          ],
        ),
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
