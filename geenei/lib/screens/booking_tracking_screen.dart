import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';

class BookingTrackingScreen extends StatefulWidget {
  final int bookingId;
  final int customerId;

  const BookingTrackingScreen({
    super.key,
    required this.bookingId,
    required this.customerId,
  });

  @override
  State<BookingTrackingScreen> createState() => _BookingTrackingScreenState();
}

class _BookingTrackingScreenState extends State<BookingTrackingScreen> {
  Map<String, dynamic>? _booking;
  bool _loading = true;
  bool _submittingReview = false;
  int _rating = 5;
  final _commentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  String _formatSlot(dynamic slotHour) {
    final h = int.tryParse('$slotHour') ?? 0;
    if (h == 0) return '00:00';
    if (h == 12) return '12:00 PM';
    if (h > 12) return '${(h - 12).toString().padLeft(2, '0')}:00 PM';
    return '${h.toString().padLeft(2, '0')}:00 AM';
  }

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('booking-detail', {
        'booking_id': '${widget.bookingId}',
        'customer_id': '${widget.customerId}',
      });
      if (mounted && res['success'] == true) {
        setState(() => _booking = res['data']['booking']);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitReview() async {
    setState(() => _submittingReview = true);
    try {
      final res = await ApiService.post('booking-pay-review', {
        'booking_id': widget.bookingId,
        'customer_id': widget.customerId,
        'rating': _rating,
        'comment': _commentCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['success'] == true ? 'रिव्यू सबमिट हो गया!' : (res['message'] ?? 'Done'))),
        );
        _loadDetail();
      }
    } finally {
      if (mounted) setState(() => _submittingReview = false);
    }
  }

  Widget _buildStatusTimeline(String status) {
    const steps = [
      ('assigned', 'तय'),
      ('accepted', 'स्वीकृत'),
      ('on_the_way', 'रास्ते में'),
      ('arrived', 'पहुँच गए'),
      ('in_progress', 'कार्य जारी'),
      ('completed', 'पूर्ण'),
    ];
    final activeIdx = steps.indexWhere((s) => s.$1 == status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: List.generate(steps.length, (i) {
          final done = activeIdx >= i;
          final isCurrent = activeIdx == i;
          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    if (i > 0)
                      Expanded(
                        child: Container(
                          height: 2.5,
                          color: done ? AppConfig.primaryColor : Colors.grey.shade300,
                        ),
                      ),
                    Container(
                      width: isCurrent ? 18 : 14,
                      height: isCurrent ? 18 : 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? AppConfig.primaryColor : Colors.grey.shade300,
                        border: isCurrent ? Border.all(color: AppConfig.softOrange, width: 3) : null,
                      ),
                    ),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(
                          height: 2.5,
                          color: activeIdx > i ? AppConfig.primaryColor : Colors.grey.shade300,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  steps[i].$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                    color: done ? AppConfig.darkColor : Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>>? _safeLiveStream() {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseFirestore.instance
          .collection('live_tracking')
          .doc('booking_${widget.bookingId}')
          .snapshots();
    } catch (_) {
      return null;
    }
  }

  Widget _buildLiveMapCard(Map<String, dynamic> booking) {
    final custLat = double.tryParse('${booking['latitude'] ?? ''}');
    final custLng = double.tryParse('${booking['longitude'] ?? ''}');
    if (custLat == null || custLng == null) return const SizedBox.shrink();

    final fallbackProvLat = double.tryParse('${booking['provider_lat'] ?? booking['provider_home_lat'] ?? ''}');
    final fallbackProvLng = double.tryParse('${booking['provider_lng'] ?? booking['provider_home_lng'] ?? ''}');
    final customerPoint = LatLng(custLat, custLng);
    final liveStream = _safeLiveStream();

    Widget buildMapContent(AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>>? snapshot) {
      final fsData = snapshot?.data?.data();
      final liveLat = (fsData?['lat'] as num?)?.toDouble() ?? fallbackProvLat;
      final liveLng = (fsData?['lng'] as num?)?.toDouble() ?? fallbackProvLng;
      final liveStatus = (fsData?['status'] ?? booking['status'] ?? '').toString();
      final isLiveStreaming = (snapshot?.hasData ?? false) && fsData != null && liveStatus == 'on_the_way';

      LatLng? providerPoint;
      double? distanceKm;
      int? etaMins;

      if (liveLat != null && liveLng != null) {
        providerPoint = LatLng(liveLat, liveLng);
        final meters = const Distance().as(LengthUnit.Meter, customerPoint, providerPoint);
        distanceKm = meters / 1000.0;
        etaMins = (distanceKm / 25.0 * 60.0).ceil().clamp(1, 120);
      }

      final centerPoint = providerPoint != null
          ? LatLng((custLat + providerPoint.latitude) / 2, (custLng + providerPoint.longitude) / 2)
          : customerPoint;

      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Live Header Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: isLiveStreaming ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isLiveStreaming ? const Color(0xFF10B981) : AppConfig.primaryColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLiveStreaming ? Icons.sensors_rounded : Icons.map_rounded,
                          color: Colors.white,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isLiveStreaming ? 'LIVE' : 'MAP',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      distanceKm != null
                          ? 'पार्टनर ${distanceKm.toStringAsFixed(1)} किमी दूर • ~$etaMins मिनट में पहुँचेंगे'
                          : ((snapshot?.hasError ?? false)
                              ? 'लाइव ट्रैकिंग कनेक्ट हो रही है...'
                              : 'पार्टनर की लाइव लोकेशन का इंतज़ार...'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppConfig.darkColor),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 220,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: centerPoint,
                  initialZoom: 13.5,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: AppConfig.appPackageName,
                  ),
                  if (providerPoint != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [providerPoint, customerPoint],
                          color: AppConfig.primaryColor,
                          strokeWidth: 3.5,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: customerPoint,
                        width: 42,
                        height: 42,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppConfig.primaryColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                          ),
                          child: const Icon(Icons.home_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                      if (providerPoint != null)
                        Marker(
                          point: providerPoint,
                          width: 44,
                          height: 44,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                            ),
                            child: const Icon(Icons.directions_bike_rounded, color: Colors.white, size: 22),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (liveStream == null) {
      return buildMapContent(null);
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: liveStream,
      builder: (context, snapshot) => buildMapContent(snapshot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = '${_booking?['status'] ?? ''}';
    final isCompleted = status == 'completed';
    final isPaid = '${_booking?['payment_status'] ?? 'pending'}' == 'paid';
    final existingReview = _booking?['review'];
    final items = (_booking?['items'] ?? []) as List<dynamic>;
    final showLiveMap = ['assigned', 'accepted', 'on_the_way', 'arrived'].contains(status);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(_booking != null ? 'बुकिंग #${_booking!['booking_code']}' : 'बुकिंग विवरण'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadDetail),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _booking == null
              ? const Center(child: Text('Booking not found'))
              : RefreshIndicator(
                  onRefresh: _loadDetail,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (status != 'cancelled') ...[
                        _buildStatusTimeline(status),
                        const SizedBox(height: 12),
                      ],
                      if (showLiveMap) ...[
                        _buildLiveMapCard(_booking!),
                        const SizedBox(height: 12),
                      ],

                      // Main Status + OTP Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: AppConfig.softOrange,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    status.replaceAll('_', ' ').toUpperCase(),
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: AppConfig.primaryColor),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    isPaid ? 'Payment: Paid' : 'Payment: Pending',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                      color: isPaid ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!isCompleted && status != 'cancelled') ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: AppConfig.softOrange,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Start OTP (पार्टनर को बताएं)',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                    ),
                                    Text(
                                      '${_booking!['start_otp']}',
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppConfig.primaryColor, letterSpacing: 2),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              'पार्टनर: ${_booking!['provider_name'] ?? 'पार्टनर असाइन हो रहा है...'}',
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppConfig.darkColor),
                            ),
                            if ((_booking!['provider_phone'] ?? '').toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('फ़ोन: ${_booking!['provider_phone']}', style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              'तारीख व समय: ${_booking!['scheduled_date']} • ${_formatSlot(_booking!['slot_hour'])}',
                              style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                            ),
                            if ((_booking!['service_address'] ?? '').toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'पता: ${_booking!['service_address']}',
                                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Service Items & Bill Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('सेवा और बिल विवरण', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 10),
                            ...items.map((it) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text('${it['service_name_snapshot']} x${it['quantity']}',
                                            style: const TextStyle(fontSize: 13.5, color: AppConfig.darkColor)),
                                      ),
                                      Text('₹${it['line_total']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                )),
                            const Divider(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('कुल राशि', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                                Text('₹${_booking!['total_amount']}',
                                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppConfig.primaryColor)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Review Card: ONLY visible after service is completed
                      if (isCompleted && existingReview == null)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('सेवा की रेटिंग दें', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              const SizedBox(height: 8),
                              Row(
                                children: List.generate(5, (i) {
                                  final star = i + 1;
                                  return IconButton(
                                    icon: Icon(
                                      star <= _rating ? Icons.star_rounded : Icons.star_border_rounded,
                                      color: Colors.amber,
                                      size: 30,
                                    ),
                                    onPressed: () => setState(() => _rating = star),
                                  );
                                }),
                              ),
                              TextField(
                                controller: _commentCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'अपना अनुभव लिखें (वैकल्पिक)',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _submittingReview ? null : _submitReview,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppConfig.primaryColor,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: Text(_submittingReview ? 'सबमिट हो रहा है...' : 'रिव्यू सबमिट करें',
                                      style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (existingReview != null)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star_rounded, color: Colors.amber, size: 28),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('आपकी रेटिंग: ${existingReview['rating']}/5',
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF065F46))),
                                    if ((existingReview['comment'] ?? '').toString().isNotEmpty)
                                      Text('${existingReview['comment']}',
                                          style: const TextStyle(fontSize: 13, color: Color(0xFF047857))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}
