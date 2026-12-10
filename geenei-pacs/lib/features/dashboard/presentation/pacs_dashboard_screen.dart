import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/colors.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/gennie_logo_loader.dart';
import '../../auth/presentation/pacs_login_screen.dart';

class PacsDashboardScreen extends StatefulWidget {
  const PacsDashboardScreen({super.key});

  @override
  State<PacsDashboardScreen> createState() => _PacsDashboardScreenState();
}

class _PacsDashboardScreenState extends State<PacsDashboardScreen> {
  int _currentTab = 0; // 0: Home, 1: Records, 2: Society
  bool _isLoading = true;
  bool _showNavLabels = true; // Auto-hides on scroll down, shows on scroll up/top
  String? _pacsId;
  String _societyName = 'पैक्स समिति';
  String _districtName = '';
  String _sachivName = '';
  String _contactNo = '';

  Map<String, dynamic> _stats = {
    'total': 0,
    'todays': 0,
    'interview': 0,
    'verified': 0,
    'pending': 0,
    'rejected': 0,
  };

  List<dynamic> _allProviders = [];
  List<dynamic> _todaysProviders = [];

  // Filter & Search for Records tab
  String _searchQuery = '';
  String _selectedFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    _registerPacsFcmToken();
  }

  Future<void> _registerPacsFcmToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      final pacsId = await ApiClient.getPacsId();
      if (token != null && token.isNotEmpty && pacsId != null && pacsId.isNotEmpty) {
        await ApiClient.dio.post(
          AppConfig.baseUrl,
          queryParameters: {'action': 'save-fcm-token'},
          data: {'pacs_id': pacsId, 'fcm_token': token},
        );
      }
    } catch (_) {}
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      // 1. Try to load cached user society data
      final userData = await ApiClient.getUserData();
      final pacsId = await ApiClient.getPacsId();
      _pacsId = pacsId;

      if (userData != null) {
        _societyName = userData['name'] ?? _societyName;
        _sachivName = userData['sachiv_name'] ?? '';
        _contactNo = userData['contact_no'] ?? '';
      }

      // 2. Fetch live data from backend
      final res = await ApiClient.dio.get('', queryParameters: {
        'action': 'pacs-dashboard',
        'pacs_id': pacsId ?? '1',
      });

      if (res.data != null && res.data['success'] == true) {
        final data = res.data['data'] ?? {};
        final metrics = data['metrics'] ?? {};
        final soc = data['society'];

        if (soc != null && soc is Map) {
          _societyName = soc['name'] ?? _societyName;
          _sachivName = soc['sachiv_name'] ?? _sachivName;
          _contactNo = soc['contact_no'] ?? _contactNo;
        }

        final providersList = (data['providers'] as List?) ?? [];
        final todaysList = (data['todays_providers'] as List?) ?? [];

        setState(() {
          _stats = {
            'total': metrics['total_providers'] ?? providersList.length,
            'todays': metrics['todays_providers'] ?? todaysList.length,
            'interview': metrics['interview_providers'] ?? 0,
            'verified': metrics['verified_providers'] ?? 0,
            'pending': metrics['pending_providers'] ?? 0,
            'rejected': metrics['rejected_providers'] ?? 0,
          };
          _allProviders = providersList;
          _todaysProviders = todaysList;
          _isLoading = false;
        });
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.data?['message']?.toString() ?? 'डैशबोर्ड डेटा लोड नहीं हो सका'),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('सर्वर से डैशबोर्ड डेटा लोड नहीं हो सका'),
            backgroundColor: Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _stats = {
        'total': 0,
        'todays': 0,
        'interview': 0,
        'verified': 0,
        'pending': 0,
        'rejected': 0,
      };
      _allProviders = [];
      _todaysProviders = [];
      _isLoading = false;
    });
  }

  Future<bool> _updateStatus(dynamic providerId, String newStatus, {String? reason}) async {
    try {
      final res = await ApiClient.dio.post('', queryParameters: {
        'action': 'pacs-update-status',
      }, data: {
        'provider_id': providerId,
        'status': newStatus,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });

      if (res.data == null || res.data['success'] != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.data?['message']?.toString() ?? 'स्टेटस अपडेट नहीं हो सका'),
              backgroundColor: const Color(0xFFDC2626),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return false;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('सर्वर एरर: स्टेटस अपडेट नहीं हो सका'),
            backgroundColor: Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }

    setState(() {
      final targetIdStr = providerId.toString();
      for (var p in _allProviders) {
        if (p['id'].toString() == targetIdStr) {
          p['verification_status'] = newStatus;
          if (reason != null) p['rejection_reason'] = reason;
        }
      }
      for (var p in _todaysProviders) {
        if (p['id'].toString() == targetIdStr) {
          p['verification_status'] = newStatus;
          if (reason != null) p['rejection_reason'] = reason;
        }
      }
      int ver = _allProviders.where((p) => p['verification_status'] == 'verified').length;
      int intv = _allProviders.where((p) => p['verification_status'] == 'under_review').length;
      int rej = _allProviders.where((p) => p['verification_status'] == 'rejected').length;
      int pen = _allProviders.where((p) {
        final s = p['verification_status'];
        return s != 'verified' && s != 'under_review' && s != 'rejected';
      }).length;
      _stats['verified'] = ver;
      _stats['interview'] = intv;
      _stats['rejected'] = rej;
      _stats['pending'] = pen;
    });

    if (!mounted) return true;
    final String msg = newStatus == 'under_review'
        ? 'इंटरव्यू हेतु स्वीकृत कर Admin को भेजा गया!'
        : (newStatus == 'verified' ? 'सेवा साथी सत्यापित (Verified) हो गया!' : 'स्थिति अपडेट हुई!');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: newStatus == 'rejected' ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return true;
  }

  List<Map<String, dynamic>> _extractDocuments(Map<String, dynamic> provider) {
    final rawDocs = provider['documents'];
    final docs = <Map<String, dynamic>>[];
    if (rawDocs is List) {
      for (final d in rawDocs) {
        if (d is Map) {
          docs.add(Map<String, dynamic>.from(d));
        }
      }
    }
    if (docs.isEmpty) {
      final legacyPath = (provider['id_document'] ?? '').toString().trim();
      if (legacyPath.isNotEmpty) {
        docs.add({
          'id': null,
          'provider_id': provider['id'],
          'document_type': provider['id_type'] ?? 'पहचान पत्र (ID Document)',
          'document_number': provider['id_number'] ?? '-',
          'file_path': legacyPath,
          'verification_status': provider['verification_status'] == 'verified' ? 'verified' : 'pending',
          'rejection_reason': null,
        });
      }
    }
    return docs;
  }

  ({int total, int verified, int rejected}) _docCounts(Map<String, dynamic> provider) {
    final docs = _extractDocuments(provider);
    int ver = 0;
    int rej = 0;
    for (final d in docs) {
      final st = (d['verification_status'] ?? 'pending').toString();
      if (st == 'verified') ver++;
      if (st == 'rejected') rej++;
    }
    return (total: docs.length, verified: ver, rejected: rej);
  }

  Future<bool> _verifyDocumentStatus(
    dynamic providerId,
    dynamic docId,
    String newStatus, {
    String? reason,
  }) async {
    try {
      final res = await ApiClient.dio.post(
        '',
        queryParameters: {'action': ApiEndpoints.pacsVerifyDocument},
        data: {
          'document_id': int.tryParse(docId.toString()) ?? docId,
          'status': newStatus,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
          if (_pacsId != null && _pacsId!.isNotEmpty) 'pacs_id': int.tryParse(_pacsId!) ?? _pacsId,
        },
      );

      if (res.data == null || res.data['success'] != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.data?['message']?.toString() ?? 'दस्तावेज़ अपडेट नहीं हो सका'),
              backgroundColor: const Color(0xFFDC2626),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return false;
      }

      if (mounted) {
        setState(() {
          final pIdStr = providerId.toString();
          final dIdStr = docId.toString();
          for (final list in [_allProviders, _todaysProviders]) {
            for (final p in list) {
              if (p['id'].toString() == pIdStr && p['documents'] is List) {
                for (final d in (p['documents'] as List)) {
                  if (d is Map && d['id'].toString() == dIdStr) {
                    d['verification_status'] = newStatus;
                    d['rejection_reason'] = newStatus == 'rejected' ? reason : null;
                  }
                }
              }
            }
          }
        });
      }
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('सर्वर एरर: दस्तावेज़ स्थिति अपडेट नहीं हो सकी'),
            backgroundColor: Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
  }

  void _openZoomImageViewer(String imageUrl, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.5,
                  child: Center(
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) {
                        if (progress == null) return child;
                        return const CircularProgressIndicator(color: Colors.white);
                      },
                      errorBuilder: (_, _, _) => const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.broken_image_rounded, color: Colors.white54, size: 52),
                          SizedBox(height: 8),
                          Text('दस्तावेज़ लोड नहीं हो सका', style: TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'ज़ूम करने के लिए pinch करें',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDocumentVerificationModal(Map<String, dynamic> provider) {
    final providerId = provider['id'];
    final providerName = (provider['name'] ?? 'सेवा साथी').toString();
    final providerPhone = (provider['phone'] ?? '').toString();
    final providerCategory = (provider['category'] ?? provider['service_category'] ?? 'सेवा साथी').toString();
    final providerCity = (provider['city'] ?? '').toString();
    final photoUrl = AppConfig.resolveUploadUrl(provider['profile_photo']?.toString());
    final providerStatus = (provider['verification_status'] ?? 'pending_verification').toString();
    final bool canReview = providerStatus == 'pending_verification' || providerStatus == 'pending';

    final List<Map<String, dynamic>> docs = _extractDocuments(provider);
    String remark = '';
    String? inlineError;
    bool isForwarding = false;
    final Map<String, bool> showRejectInput = {};
    final Map<String, String> rejectReasonDraft = {};

    showDialog(
      context: context,
      barrierDismissible: !canReview,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final int totalDocs = docs.length;
          final int verifiedDocs = docs.where((d) => (d['verification_status'] ?? 'pending') == 'verified').length;
          final bool allDocsVerified = totalDocs == 0 || verifiedDocs == totalDocs;

          Future<void> submitFinalDecision(String targetStatus) async {
            if (remark.trim().isEmpty) {
              setModalState(() => inlineError = targetStatus == 'under_review'
                  ? 'कृपया Forward करने के लिए रिमार्क (Remark) दर्ज करें'
                  : 'अस्वीकृत करने के लिए कृपया रिमार्क दर्ज करें');
              return;
            }
            setModalState(() {
              isForwarding = true;
              inlineError = null;
            });

            // Save local per-document decisions to DB ONLY upon Final Submit
            for (final d in docs) {
              final docId = d['id'];
              if (docId == null) continue;
              final st = (d['verification_status'] ?? 'pending').toString();
              final rsn = d['rejection_reason']?.toString();
              if (st == 'verified' || st == 'rejected') {
                final ok = await _verifyDocumentStatus(providerId, docId, st, reason: rsn);
                if (!ok) {
                  if (ctx.mounted) {
                    setModalState(() {
                      isForwarding = false;
                      inlineError = 'दस्तावेज़ सत्यापन सेव नहीं हो सका, कृपया पुनः प्रयास करें';
                    });
                  }
                  return;
                }
              }
            }

            final okStatus = await _updateStatus(providerId, targetStatus, reason: remark.trim());
            if (okStatus && ctx.mounted) {
              Navigator.pop(ctx);
            } else if (ctx.mounted) {
              setModalState(() => isForwarding = false);
            }
          }

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            clipBehavior: Clip.antiAlias,
            insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 460,
                maxHeight: MediaQuery.of(context).size.height * 0.88,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Gradient Profile Header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF003894), Color(0xFF0052CC), Color(0xFFFF5E00)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: photoUrl.isNotEmpty
                              ? () => _openZoomImageViewer(photoUrl, '$providerName — फोटो')
                              : null,
                          child: CircleAvatar(
                            radius: 24,
                            backgroundColor: Colors.white,
                            backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                            child: photoUrl.isEmpty
                                ? Text(
                                    providerName.isNotEmpty ? providerName[0].toUpperCase() : 'P',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                      color: AppColors.brandBlueMid,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                providerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                              Text(
                                '$providerPhone • $providerCategory',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFFFFE082)),
                              ),
                              if (providerCity.isNotEmpty)
                                Text(
                                  providerCity,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: isForwarding ? null : () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ),

                  // Scrollable Body: Document Verification Cards + Forward Section
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Document Verification Progress Bar
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: allDocsVerified ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: allDocsVerified ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  allDocsVerified ? Icons.verified_rounded : Icons.fact_check_rounded,
                                  size: 18,
                                  color: allDocsVerified ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    totalDocs == 0
                                        ? 'कोई अपलोड किया गया दस्तावेज़ उपलब्ध नहीं'
                                        : 'दस्तावेज़ सत्यापन: $verifiedDocs / $totalDocs सत्यापित',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      color: allDocsVerified ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Document Cards
                          ...docs.asMap().entries.map((entry) {
                            final idx = entry.key + 1;
                            final doc = entry.value;
                            final docId = doc['id'];
                            final docKey = (docId ?? 'legacy_$idx').toString();
                            final docType = (doc['document_type'] ?? 'दस्तावेज़ $idx').toString();
                            final docNum = (doc['document_number'] ?? '-').toString();
                            final filePath = (doc['file_path'] ?? '').toString();
                            final docUrl = AppConfig.resolveUploadUrl(filePath);
                            final docStatus = (doc['verification_status'] ?? 'pending').toString();
                            final docReason = (doc['rejection_reason'] ?? '').toString();
                            final bool isPdf = filePath.toLowerCase().endsWith('.pdf');

                            final Color cardBorder = docStatus == 'verified'
                                ? const Color(0xFF86EFAC)
                                : (docStatus == 'rejected' ? const Color(0xFFFCA5A5) : const Color(0xFFCBD5E1));

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: cardBorder, width: 1.4),
                                boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 8)],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '$idx. $docType',
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w900,
                                                color: AppColors.textHeading,
                                              ),
                                            ),
                                            Text(
                                              'संख्या: $docNum',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _buildDocStatusChip(docStatus),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  // Uploaded Document File Preview
                                  if (docUrl.isNotEmpty)
                                    GestureDetector(
                                      onTap: isPdf ? null : () => _openZoomImageViewer(docUrl, '$docType ($docNum)'),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          height: 145,
                                          width: double.infinity,
                                          color: const Color(0xFFF1F5F9),
                                          child: isPdf
                                              ? const Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Icon(Icons.picture_as_pdf_rounded, size: 38, color: Color(0xFFDC2626)),
                                                    SizedBox(height: 6),
                                                    Text('PDF दस्तावेज़ संलग्न', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                                  ],
                                                )
                                              : Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    Image.network(
                                                      docUrl,
                                                      fit: BoxFit.cover,
                                                      loadingBuilder: (_, child, progress) {
                                                        if (progress == null) return child;
                                                        return const Center(
                                                          child: CircularProgressIndicator(
                                                            strokeWidth: 2.2,
                                                            color: AppColors.brandBlueMid,
                                                          ),
                                                        );
                                                      },
                                                      errorBuilder: (_, _, _) => const Center(
                                                        child: Column(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.broken_image_rounded, size: 32, color: AppColors.textMuted),
                                                            SizedBox(height: 4),
                                                            Text('फ़ोटो लोड नहीं हो सकी', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    Positioned(
                                                      right: 8,
                                                      bottom: 8,
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                        decoration: BoxDecoration(
                                                          color: Colors.black.withValues(alpha: 0.65),
                                                          borderRadius: BorderRadius.circular(12),
                                                        ),
                                                        child: const Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                                                            SizedBox(width: 4),
                                                            Text(
                                                              'बड़ा देखें',
                                                              style: TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w700),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ),
                                    ),

                                  if (docStatus == 'rejected' && docReason.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'अस्वीकृति कारण: $docReason',
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFB91C1C)),
                                    ),
                                  ],

                                  // Per-Document Verify / Reject Actions (local state until Final Submit)
                                  if (canReview && docId != null) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: (isForwarding || docStatus == 'verified')
                                                ? null
                                                : () {
                                                    setModalState(() {
                                                      showRejectInput[docKey] = false;
                                                      inlineError = null;
                                                      doc['verification_status'] = 'verified';
                                                      doc['rejection_reason'] = null;
                                                    });
                                                  },
                                            icon: const Icon(Icons.verified_rounded, size: 16),
                                            label: Text(
                                              docStatus == 'verified' ? 'सत्यापित ✓' : 'सत्यापित करें',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF16A34A),
                                              disabledBackgroundColor: docStatus == 'verified'
                                                  ? const Color(0xFF86EFAC)
                                                  : const Color(0xFFE2E8F0),
                                              foregroundColor: Colors.white,
                                              disabledForegroundColor: docStatus == 'verified'
                                                  ? const Color(0xFF14532D)
                                                  : AppColors.textMuted,
                                              padding: const EdgeInsets.symmetric(vertical: 9),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              elevation: 0,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: isForwarding
                                                ? null
                                                : () => setModalState(() {
                                                      showRejectInput[docKey] = !(showRejectInput[docKey] ?? false);
                                                    }),
                                            icon: const Icon(Icons.cancel_outlined, size: 16),
                                            label: const Text(
                                              'अस्वीकृत करें',
                                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFFDC2626),
                                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                                              padding: const EdgeInsets.symmetric(vertical: 9),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    // Inline Reject Reason Input for This Document (local until Final Submit)
                                    if (showRejectInput[docKey] == true) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              onChanged: (v) => rejectReasonDraft[docKey] = v,
                                              decoration: InputDecoration(
                                                hintText: 'अस्वीकृति का कारण लिखें...',
                                                hintStyle: const TextStyle(fontSize: 11.5),
                                                isDense: true,
                                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          ElevatedButton(
                                            onPressed: isForwarding
                                                ? null
                                                : () {
                                                    final reasonTxt = (rejectReasonDraft[docKey] ?? '').trim();
                                                    if (reasonTxt.isEmpty) {
                                                      setModalState(() => inlineError = 'कृपया दस्तावेज़ अस्वीकृति का कारण दर्ज करें');
                                                      return;
                                                    }
                                                    setModalState(() {
                                                      inlineError = null;
                                                      doc['verification_status'] = 'rejected';
                                                      doc['rejection_reason'] = reasonTxt;
                                                      showRejectInput[docKey] = false;
                                                    });
                                                  },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFFDC2626),
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            ),
                                            child: const Text('लागू करें', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            );
                          }),

                          const Divider(height: 20),

                          // Step 2: Interview Accept & Forward Section
                          if (canReview) ...[
                            if (inlineError != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFFECACA)),
                                ),
                                child: Text(
                                  inlineError!,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                                ),
                              ),
                            ],
                            const Text(
                              'इंटरव्यू हेतु स्वीकार करें व Admin को Forward करें',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.textHeading),
                            ),
                            const SizedBox(height: 6),
                            if (!allDocsVerified)
                              Container(
                                padding: const EdgeInsets.all(10),
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFFDE68A)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.lock_outline_rounded, size: 17, color: Color(0xFFB45309)),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'सभी दस्तावेज़ देख कर सत्यापित (Verify) करने के बाद ही आप Accept for Interview व Forward कर सकेंगे।',
                                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            TextField(
                              maxLines: 3,
                              onChanged: (v) => remark = v,
                              decoration: InputDecoration(
                                hintText: 'रिमार्क / टिप्पणी दर्ज करें (जैसे: सभी दस्तावेज़ सही हैं, इंटरव्यू हेतु Forward किया)...',
                                hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.brandBlueMid, width: 1.6)),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: (!allDocsVerified || isForwarding)
                                  ? null
                                  : () => submitFinalDecision('under_review'),
                              icon: isForwarding
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.send_rounded, size: 18),
                              label: const Text(
                                'Accept for Interview & Forward',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.brandBlueMid,
                                disabledBackgroundColor: const Color(0xFFCBD5E1),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: isForwarding ? null : () => submitFinalDecision('rejected'),
                              icon: const Icon(Icons.block_rounded, size: 17),
                              label: const Text('आवेदन अस्वीकृत करें (Reject)', style: TextStyle(fontWeight: FontWeight.w800)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFDC2626),
                                side: const BorderSide(color: Color(0xFFFCA5A5)),
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ] else ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text('स्थिति:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
                                      const SizedBox(width: 8),
                                      _buildStatusBadge(providerStatus),
                                    ],
                                  ),
                                  if ((provider['rejection_reason'] ?? '').toString().trim().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'रिमार्क: ${provider['rejection_reason']}',
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDocStatusChip(String docStatus) {
    final Color bg;
    final Color fg;
    final String label;
    if (docStatus == 'verified') {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF15803D);
      label = 'सत्यापित ✓';
    } else if (docStatus == 'rejected') {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFFB91C1C);
      label = 'अस्वीकृत';
    } else {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFB45309);
      label = 'लंबित';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: fg)),
    );
  }

  void _showChangePasswordDialog() {
    String currentPass = '';
    String newPass = '';
    String confirmPass = '';
    bool hideCurrent = true;
    bool hideNew = true;
    bool hideConfirm = true;
    bool isSubmitting = false;
    String? inlineError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> submit() async {
            if (currentPass.trim().isEmpty) {
              setModalState(() => inlineError = 'कृपया वर्तमान पासवर्ड दर्ज करें');
              return;
            }
            if (newPass.trim().length < 4) {
              setModalState(() => inlineError = 'नया पासवर्ड कम से कम 4 अक्षरों का रखें');
              return;
            }
            if (newPass.trim() != confirmPass.trim()) {
              setModalState(() => inlineError = 'नया पासवर्ड और पुष्टि पासवर्ड मेल नहीं खा रहे');
              return;
            }
            if (newPass.trim() == currentPass.trim()) {
              setModalState(() => inlineError = 'नया पासवर्ड पुराने पासवर्ड से अलग होना चाहिए');
              return;
            }

            setModalState(() {
              isSubmitting = true;
              inlineError = null;
            });

            try {
              final res = await ApiClient.dio.post(
                '',
                queryParameters: {'action': ApiEndpoints.pacsChangePassword},
                data: {
                  'society_id': int.tryParse(_pacsId ?? '1') ?? 1,
                  'current_password': currentPass.trim(),
                  'new_password': newPass.trim(),
                },
              );

              if (res.data != null && res.data['success'] == true) {
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res.data['message'] ?? 'पासवर्ड सफलतापूर्वक बदल दिया गया!'),
                      backgroundColor: const Color(0xFF16A34A),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
                return;
              } else {
                setModalState(() {
                  isSubmitting = false;
                  inlineError = res.data?['message'] ?? 'पासवर्ड अपडेट नहीं हो सका';
                });
                return;
              }
            } catch (_) {
              setModalState(() {
                isSubmitting = false;
                inlineError = 'सर्वर से कनेक्शन नहीं हो सका, कृपया पुनः प्रयास करें';
              });
            }
          }

          InputDecoration fieldDecor(String label, bool hidden, VoidCallback toggle) {
            return InputDecoration(
              labelText: label,
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted),
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19, color: AppColors.brandBlueMid),
              suffixIcon: IconButton(
                icon: Icon(hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19, color: AppColors.textMuted),
                onPressed: toggle,
              ),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.brandBlueMid, width: 1.6)),
            );
          }

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            clipBehavior: Clip.antiAlias,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Gradient Dialog Header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF003894), Color(0xFF0052CC), Color(0xFFFF5E00)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(Icons.lock_reset_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'पासवर्ड बदलें (Change Password)',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                              Text(
                                'पैक्स आईडी: #${_pacsId ?? '1'}',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFFFFE082)),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ),

                  // Form Body
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (inlineError != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Text(
                              inlineError!,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                            ),
                          ),
                        ],
                        TextField(
                          obscureText: hideCurrent,
                          onChanged: (v) => currentPass = v,
                          decoration: fieldDecor('वर्तमान पासवर्ड', hideCurrent, () => setModalState(() => hideCurrent = !hideCurrent)),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          obscureText: hideNew,
                          onChanged: (v) => newPass = v,
                          decoration: fieldDecor('नया पासवर्ड', hideNew, () => setModalState(() => hideNew = !hideNew)),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          obscureText: hideConfirm,
                          onChanged: (v) => confirmPass = v,
                          decoration: fieldDecor('नया पासवर्ड दोबारा दर्ज करें', hideConfirm, () => setModalState(() => hideConfirm = !hideConfirm)),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                                ),
                                child: const Text('रद्द करें', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w800)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton(
                                onPressed: isSubmitting ? null : submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brandBlueMid,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  elevation: 0,
                                ),
                                child: isSubmitting
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : const Text('पासवर्ड सेव करें', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('लॉगआउट (Logout)', style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text('क्या आप सच में पैक्स पोर्टल से बाहर निकलना चाहते हैं?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('रद्द करें', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ApiClient.clearAuth();
              if (mounted) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const PacsLoginScreen()),
                );
              }
            },
            child: const Text('लॉगआउट करें', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 600;
          final double containerWidth = isWide ? 560 : constraints.maxWidth;
          final double bottomSafeArea = MediaQuery.of(context).padding.bottom;
          final double navBottomOffset = bottomSafeArea > 0 ? bottomSafeArea + 12 : 16;

          return Center(
            child: Container(
              width: containerWidth,
              decoration: const BoxDecoration(
                color: Colors.white,
              ),
              child: Stack(
                children: [
                  // Cooperative Clap Brand Wave Background (Dynamic from Admin App Settings)
                  Positioned.fill(
                    child: AppConfig.outerBgUrl.isNotEmpty
                        ? Image.network(
                            AppConfig.outerBgUrl,
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                            errorBuilder: (_, __, ___) => Image.asset(
                              'assets/register_bg.jpg',
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          )
                        : Image.asset(
                            'assets/register_bg.jpg',
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                  ),

                  // Main Body View
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. FULLY CURVED GRADIENT TOP HEADER
                      _buildTopHeader(MediaQuery.of(context).padding.top),

                      // 2. Tab Content with Dynamic Scroll Detection
                      Expanded(
                          child: _isLoading
                              ? const Center(
                                  child: GennieLogoLoader(compact: true),
                                )
                              : NotificationListener<UserScrollNotification>(
                                  onNotification: (notification) {
                                    if (notification.direction == ScrollDirection.reverse) {
                                      if (_showNavLabels) {
                                        setState(() => _showNavLabels = false);
                                      }
                                    } else if (notification.direction == ScrollDirection.forward) {
                                      if (!_showNavLabels) {
                                        setState(() => _showNavLabels = true);
                                      }
                                    }
                                    return false;
                                  },
                                  child: NotificationListener<ScrollNotification>(
                                    onNotification: (scrollInfo) {
                                      if (scrollInfo.metrics.pixels <= 15 && !_showNavLabels) {
                                        setState(() => _showNavLabels = true);
                                      }
                                      return false;
                                    },
                                    child: RefreshIndicator(
                                      color: AppColors.brandBlueMid,
                                      onRefresh: _loadDashboardData,
                                      child: _buildCurrentTabContent(),
                                    ),
                                  ),
                                ),
                        ),
                    ],
                  ),

                  // 3. FLOATING CAPSULE BOTTOM NAVIGATION (Responsive above Android Navigation Bar)
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: navBottomOffset,
                    child: _buildFloatingBottomNav(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 1. TOP HEADER: Fully Curved with Brand Gradient & Change Password Icon
  // ===========================================================================
  Widget _buildTopHeader(double topSafeArea) {
    return CustomPaint(
      painter: _CurvedHeaderShadowPainter(),
      child: ClipPath(
        clipper: _CurvedHeaderClipper(),
        child: Container(
          padding: EdgeInsets.fromLTRB(14, topSafeArea + 12, 14, 30),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF003894), Color(0xFF0052CC), Color(0xFFFF5E00)],
              stops: [0.0, 0.52, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              // Frosted White Emblem with Brand Gradient Icon
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    colors: [Color(0xFF003894), Color(0xFF0052CC), Color(0xFFFF5E00)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds),
                  child: const Icon(Icons.account_balance_rounded, color: Colors.white, size: 22),
                ),
              ),
              const SizedBox(width: 10),

              // Society Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _societyName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.2,
                        shadows: [
                          Shadow(
                            color: Color(0x33000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'पैक्स आईडी: #${_pacsId ?? '1'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFFE082),
                            ),
                          ),
                          TextSpan(
                            text: '  •  PACS Portal',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Actions: Change Password + Logout
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeaderActionIcon(
                    icon: Icons.lock_reset_rounded,
                    tooltip: 'पासवर्ड बदलें',
                    onTap: _showChangePasswordDialog,
                  ),
                  const SizedBox(width: 6),
                  _buildHeaderActionIcon(
                    icon: Icons.logout_rounded,
                    tooltip: 'लॉगआउट करें',
                    onTap: _handleLogout,
                    isDanger: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderActionIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(7.5),
          decoration: BoxDecoration(
            color: isDanger
                ? const Color(0x55B91C1C)
                : Colors.white.withValues(alpha: 0.20),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.38),
              width: 1,
            ),
          ),
          child: Icon(icon, color: Colors.white, size: 17.5),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. TAB CONTENT ROUTER
  // ===========================================================================
  Widget _buildCurrentTabContent() {
    switch (_currentTab) {
      case 0:
        return _buildHomeTab();
      case 1:
        return _buildRecordsTab();
      case 2:
        return _buildSocietyInfoTab();
      default:
        return _buildHomeTab();
    }
  }

  // ===========================================================================
  // TAB 0: HOME (Metrics Cards in Image 2 style + Today's Bordered Table)
  // ===========================================================================
  Widget _buildHomeTab() {
    final bottomPadding = 104 + MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(14, 8, 14, bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 3x2 Grid of Smaller, Airy Cards with Balanced 3D Border Icons
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 336),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildImage2StyleCard(
                          title: 'कुल सेवा साथी',
                          subtitle: 'कुल पंजीकृत',
                          value: '${_stats['total']}',
                          icon: Icons.groups_rounded,
                          accentColor: AppColors.brandBlueMid,
                          bgGradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFEFF6FF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderColor: const Color(0xFFBFDBFE),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildImage2StyleCard(
                          title: 'आज के नए',
                          subtitle: 'आज पंजीकृत',
                          value: '${_stats['todays']}',
                          icon: Icons.electric_bolt_rounded,
                          accentColor: AppColors.brandOrangeDark,
                          bgGradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFFFF7ED)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderColor: const Color(0xFFFFB270),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildImage2StyleCard(
                          title: 'सत्यापन लंबित',
                          subtitle: 'नए आवेदन',
                          value: '${_stats['pending']}',
                          icon: Icons.hourglass_top_rounded,
                          accentColor: const Color(0xFFD97706),
                          bgGradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFFFFBEB)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderColor: const Color(0xFFFDE68A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Row(
                    children: [
                      Expanded(
                        child: _buildImage2StyleCard(
                          title: 'इंटरव्यू स्वीकृत',
                          subtitle: 'Admin के पास',
                          value: '${_stats['interview']}',
                          icon: Icons.assignment_turned_in_rounded,
                          accentColor: const Color(0xFF4F46E5),
                          bgGradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFEEF2FF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderColor: const Color(0xFFC7D2FE),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildImage2StyleCard(
                          title: 'सत्यापित साथी',
                          subtitle: 'सक्रिय एवं पास',
                          value: '${_stats['verified']}',
                          icon: Icons.verified_rounded,
                          accentColor: const Color(0xFF16A34A),
                          bgGradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFF0FDF4)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderColor: const Color(0xFFBBF7D0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildImage2StyleCard(
                          title: 'अस्वीकृत',
                          subtitle: 'रद्द आवेदन',
                          value: '${_stats['rejected']}',
                          icon: Icons.cancel_rounded,
                          accentColor: const Color(0xFFDC2626),
                          bgGradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFFEF2F2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderColor: const Color(0xFFFECACA),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ===================================================================
          // TODAY'S REPORT TABLE (Bordered Table with High Contrast)
          // ===================================================================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Icon(Icons.table_chart_rounded, color: AppColors.brandBlueMid, size: 17),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'आज की रजिस्ट्रेशन रिपोर्ट',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textHeading,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFFB270), width: 1.2),
                ),
                child: Text(
                  'आज: ${_todaysProviders.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AppColors.brandOrangeDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Bordered Report Table Container
          _buildTodayReportTable(),
        ],
      ),
    );
  }

  // ===========================================================================
  // IMAGE 2 STYLE CARD WIDGET (Compact Square, Top Border Centered Icon)
  // ===========================================================================
  Widget _buildImage2StyleCard({
    required String title,
    required String subtitle,
    required String value,
    required IconData icon,
    required Color accentColor,
    required LinearGradient bgGradient,
    required Color borderColor,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        // 1. Compact & Sleek 3-Column Card Container
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 15),
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            gradient: bgGradient,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.10),
                blurRadius: 7,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Title (Centered, auto-scales on narrow screens)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontFamilyFallback: ['Noto Sans Devanagari', 'Roboto', 'sans-serif'],
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textHeading,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              const SizedBox(height: 1),

              // Metric Value (Centered)
              Text(
                value,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontFamilyFallback: const ['Roboto', 'sans-serif'],
                  fontSize: 19.5,
                  fontWeight: FontWeight.w900,
                  color: accentColor,
                  letterSpacing: -0.3,
                  height: 1.08,
                ),
              ),
              const SizedBox(height: 1),

              // Subtitle (Centered)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontFamilyFallback: const ['Noto Sans Devanagari', 'Roboto', 'sans-serif'],
                    fontSize: 9.0,
                    fontWeight: FontWeight.w700,
                    color: accentColor.withValues(alpha: 0.88),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 2. Balanced 3D Icon Centered Directly on the Top Border
        Positioned(
          top: -1,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              ShaderMask(
                shaderCallback: (bounds) => LinearGradient(
                  colors: [
                    Color.lerp(accentColor, Colors.white, 0.55)!,
                    accentColor,
                    Color.lerp(accentColor, Colors.black, 0.28)!,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ).createShader(bounds),
                child: Icon(
                  icon,
                  size: 32,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: accentColor.withValues(alpha: 0.45),
                      offset: const Offset(0, 4),
                      blurRadius: 8,
                    ),
                    const Shadow(
                      color: Color(0x30000000),
                      offset: Offset(0, 1.5),
                      blurRadius: 3,
                    ),
                  ],
                ),
              ),

              // Sparkle Accent
              Positioned(
                top: -2,
                right: -6,
                child: Icon(
                  Icons.auto_awesome,
                  size: 10.5,
                  color: Color.lerp(accentColor, const Color(0xFFFBBF24), 0.65),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TODAY'S REPORT TABLE (Bordered with clear columns)
  // ===========================================================================
  Widget _buildTodayReportTable() {
    final list = _todaysProviders;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: list.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.inbox_rounded, size: 20, color: AppColors.textMuted),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'आज अभी तक कोई नया रजिस्ट्रेशन नहीं हुआ है',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  // Horizontal scroll for responsive table width
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: const {
                  0: IntrinsicColumnWidth(),
                  1: IntrinsicColumnWidth(),
                  2: FixedColumnWidth(155), // कार्य / श्रेणी (Roman serial list + wrap)
                  3: IntrinsicColumnWidth(),
                  4: IntrinsicColumnWidth(),
                  5: IntrinsicColumnWidth(),
                },
                border: TableBorder.all(
                  color: const Color(0xFFCBD5E1),
                  width: 1.2,
                ),
                children: [
                  // Table Header Row (Pure Hindi)
                  TableRow(
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                    ),
                    children: [
                      _buildTableHeaderCell('क्र.'),
                      _buildTableHeaderCell('सेवा साथी'),
                      _buildTableHeaderCell('कार्य / श्रेणी'),
                      _buildTableHeaderCell('मोबाइल'),
                      _buildTableHeaderCell('सत्यापन स्थिति'),
                      _buildTableHeaderCell('कार्रवाई'),
                    ],
                  ),

                  // Data Rows
                  ...list.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final item = entry.value;
                    final status = (item['verification_status'] ?? 'pending_verification').toString();

                    return TableRow(
                      decoration: BoxDecoration(
                        color: idx % 2 == 0 ? const Color(0xFFF8FAFC) : Colors.white,
                      ),
                      children: [
                        // क्र.
                        _buildTableCell('$idx', isBold: true, center: true),

                        // सेवा साथी
                        _buildTableCell(item['name'] ?? 'अज्ञात', isBold: true),

                        // कार्य / श्रेणी (Roman Serial Numbered List)
                        _buildRomanCategoryCell((item['category'] ?? item['service_category'] ?? 'सेवा साथी').toString()),

                        // Mobile
                        _buildTableCell(item['phone'] ?? '-', isMono: true),

                        // Status Badge
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: _buildStatusBadge(status),
                        ),

                        // Action Button
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: _buildTableActionCell(Map<String, dynamic>.from(item)),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final Color bg;
    final Color border;
    final Color fg;
    final IconData icon;
    final String label;

    switch (status) {
      case 'verified':
        bg = const Color(0xFFDCFCE7);
        border = const Color(0xFF86EFAC);
        fg = const Color(0xFF15803D);
        icon = Icons.check_circle_rounded;
        label = 'सत्यापित';
        break;
      case 'under_review':
        bg = const Color(0xFFEEF2FF);
        border = const Color(0xFFC7D2FE);
        fg = const Color(0xFF4338CA);
        icon = Icons.fact_check_rounded;
        label = 'इंटरव्यू स्वीकृत';
        break;
      case 'rejected':
        bg = const Color(0xFFFEE2E2);
        border = const Color(0xFFFECACA);
        fg = const Color(0xFFB91C1C);
        icon = Icons.cancel_rounded;
        label = 'अस्वीकृत';
        break;
      default:
        bg = const Color(0xFFFEF3C7);
        border = const Color(0xFFFDE68A);
        fg = const Color(0xFFB45309);
        icon = Icons.pending_rounded;
        label = 'लंबित';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: fg),
          ),
        ],
      ),
    );
  }

  Widget _buildTableActionCell(Map<String, dynamic> provider) {
    final status = (provider['verification_status'] ?? 'pending_verification').toString();
    final counts = _docCounts(provider);
    final isPending = status == 'pending_verification' || status == 'pending';

    if (isPending) {
      return ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brandBlueMid,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
        onPressed: () => _showDocumentVerificationModal(provider),
        icon: const Icon(Icons.fact_check_rounded, size: 14, color: Colors.white),
        label: Text(
          counts.total > 0 ? 'दस्तावेज़ जाँच (${counts.verified}/${counts.total})' : 'दस्तावेज़ जाँच व स्वीकार',
          style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w900),
        ),
      );
    }

    return InkWell(
      onTap: () => _showDocumentVerificationModal(provider),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: status == 'verified'
              ? const Color(0xFFDCFCE7)
              : (status == 'rejected' ? const Color(0xFFFEE2E2) : const Color(0xFFEEF2FF)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: status == 'verified'
                ? const Color(0xFF86EFAC)
                : (status == 'rejected' ? const Color(0xFFFECACA) : const Color(0xFFC7D2FE)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              status == 'verified'
                  ? Icons.verified_user_rounded
                  : (status == 'rejected' ? Icons.block_rounded : Icons.visibility_rounded),
              size: 14,
              color: status == 'verified'
                  ? const Color(0xFF15803D)
                  : (status == 'rejected' ? const Color(0xFFDC2626) : const Color(0xFF4338CA)),
            ),
            const SizedBox(width: 5),
            Text(
              status == 'under_review'
                  ? 'Admin के पास (${counts.total})'
                  : 'दस्तावेज़ देखें (${counts.total})',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                color: status == 'verified'
                    ? const Color(0xFF15803D)
                    : (status == 'rejected' ? const Color(0xFFDC2626) : const Color(0xFF4338CA)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _toRoman(int num) {
    const romanMap = <int, String>{
      100: 'c',
      90: 'xc',
      50: 'l',
      40: 'xl',
      10: 'x',
      9: 'ix',
      5: 'v',
      4: 'iv',
      1: 'i',
    };
    var remaining = num;
    final buffer = StringBuffer();
    for (final entry in romanMap.entries) {
      while (remaining >= entry.key) {
        buffer.write(entry.value);
        remaining -= entry.key;
      }
    }
    return buffer.toString();
  }

  Widget _buildRomanCategoryCell(String rawCategory) {
    final items = rawCategory
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final list = items.isEmpty ? ['सेवा साथी'] : items;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: list.asMap().entries.map((entry) {
          final roman = _toRoman(entry.key + 1);
          return Padding(
            padding: EdgeInsets.only(bottom: entry.key < list.length - 1 ? 4 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '$roman.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.brandBlueMid,
                      height: 1.25,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    entry.value,
                    softWrap: true,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textBody,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTableHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Text(
        text,
        softWrap: true,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w900,
          color: AppColors.textHeading,
          letterSpacing: 0.2,
          height: 1.25,
        ),
      ),
    );
  }

  Widget _buildTableCell(String text, {bool isBold = false, bool isMono = false, bool center = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Align(
        alignment: center ? Alignment.center : Alignment.centerLeft,
        child: Text(
          text,
          softWrap: true,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
            color: isBold ? AppColors.textHeading : AppColors.textBody,
            fontFamily: isMono ? 'monospace' : null,
            height: 1.25,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: ALL RECORDS TAB
  // ===========================================================================
  Widget _buildRecordsTab() {
    final filtered = _allProviders.where((p) {
      final matchesFilter = _selectedFilter == 'all' || p['verification_status'] == _selectedFilter;
      final matchesSearch = _searchQuery.isEmpty ||
          (p['name'] ?? '').toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (p['category'] ?? '').toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (p['phone'] ?? '').contains(_searchQuery);
      return matchesFilter && matchesSearch;
    }).toList();

    final bottomPadding = 110 + MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search & Filter Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
              boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8)],
            ),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'नाम, मोबाइल या कार्य खोजें...',
                    prefixIcon: const Icon(Icons.search, color: AppColors.brandOrangeDark),
                    filled: true,
                    fillColor: const Color(0xFFFFFDFB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFFED7AA)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFFED7AA)),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'सभी (${_allProviders.length})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('pending_verification', 'लंबित (${_stats['pending']})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('under_review', 'इंटरव्यू (${_stats['interview']})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('verified', 'सत्यापित (${_stats['verified']})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Provider Cards
          ...filtered.map((item) {
            final providerMap = Map<String, dynamic>.from(item);
            final status = (providerMap['verification_status'] ?? 'pending_verification').toString();
            final isPending = status == 'pending_verification' || status == 'pending';
            final counts = _docCounts(providerMap);
            final photoUrl = AppConfig.resolveUploadUrl(providerMap['profile_photo']?.toString());

            return InkWell(
              onTap: () => _showDocumentVerificationModal(providerMap),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.brandBlueBg,
                      radius: 22,
                      backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                      child: photoUrl.isEmpty
                          ? Text(
                              (providerMap['name'] ?? 'P').toString().substring(0, 1).toUpperCase(),
                              style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.brandBlueMid),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(providerMap['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                          Text(
                            '${providerMap['category'] ?? 'सेवा साथी'} • ${providerMap['phone'] ?? ''}',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            counts.total > 0
                                ? 'दस्तावेज़: ${counts.verified}/${counts.total} सत्यापित'
                                : 'दस्तावेज़: अपलोड नहीं',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: (counts.total > 0 && counts.verified == counts.total)
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    ),
                    isPending
                        ? ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.brandBlueMid,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              elevation: 0,
                            ),
                            onPressed: () => _showDocumentVerificationModal(providerMap),
                            child: Text(
                              counts.total > 0 ? 'जाँच (${counts.verified}/${counts.total})' : 'दस्तावेज़ जाँचें',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5),
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _buildStatusBadge(status),
                              const SizedBox(height: 4),
                              Text(
                                'दस्तावेज़ देखें (${counts.total})',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandBlueMid,
                                ),
                              ),
                            ],
                          ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = value),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.brandBlueMid : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: isSelected ? Colors.white : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: SOCIETY INFO TAB
  // ===========================================================================
  Widget _buildSocietyInfoTab() {
    final bottomPadding = 110 + MediaQuery.of(context).padding.bottom;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF003894), Color(0xFF004DB8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [BoxShadow(color: Color(0x33003894), blurRadius: 16, offset: Offset(0, 6))],
            ),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.account_balance, color: AppColors.brandBlueMid, size: 36),
                ),
                const SizedBox(height: 12),
                Text(
                  _societyName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'पैक्स कोड: #${_pacsId ?? '1'}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Details List
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            ),
            child: Column(
              children: [
                _buildInfoRow(Icons.person_rounded, 'सचिव का नाम (Sachiv Name)', _sachivName.isNotEmpty ? _sachivName : 'दर्ज नहीं'),
                const Divider(height: 20),
                _buildInfoRow(Icons.phone_rounded, 'संपर्क नंबर (Contact No)', _contactNo.isNotEmpty ? _contactNo : 'दर्ज नहीं'),
                const Divider(height: 20),
                _buildInfoRow(Icons.verified_user_rounded, 'पोर्टल स्थिति (Status)', 'सक्रिय एवं अधिकृत (Active)'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: AppColors.brandOrangeDark, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
              Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textHeading)),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 3. FLOATING CAPSULE BOTTOM NAVIGATION BAR (Light Theme, Centered Icon, Scroll Responsive Name)
  // ===========================================================================
  Widget _buildFloatingBottomNav() {
    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        height: _showNavLabels ? 62 : 48,
        constraints: const BoxConstraints(maxWidth: 380),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFFCBD5E1), width: 1.4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18003894),
              blurRadius: 18,
              offset: Offset(0, 5),
            ),
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavColumnItem(index: 0, label: 'Home', icon: Icons.home_rounded),
            _buildNavColumnItem(index: 1, label: 'Records', icon: Icons.receipt_long_rounded),
            _buildNavColumnItem(index: 2, label: 'Society', icon: Icons.account_balance_rounded),
          ],
        ),
      ),
    );
  }

  Widget _buildNavColumnItem({required int index, required String label, required IconData icon}) {
    final isSelected = _currentTab == index;

    return GestureDetector(
      onTap: () => setState(() => _currentTab = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: EdgeInsets.symmetric(
          horizontal: _showNavLabels ? 14 : 16,
          vertical: _showNavLabels ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: isSelected ? Border.all(color: const Color(0xFFBFDBFE), width: 1.2) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.brandBlueMid : const Color(0xFF64748B),
              size: _showNavLabels ? 21 : 23,
            ),
            if (_showNavLabels) ...[
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? AppColors.brandBlueMid : const Color(0xFF64748B),
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CurvedHeaderClipper extends CustomClipper<Path> {
  static Path buildPath(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 26);
    path.quadraticBezierTo(
      size.width / 2,
      size.height + 22,
      size.width,
      size.height - 26,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  Path getClip(Size size) => buildPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _CurvedHeaderShadowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = _CurvedHeaderClipper.buildPath(size);
    canvas.drawShadow(path, const Color(0x55003894), 10.0, true);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
