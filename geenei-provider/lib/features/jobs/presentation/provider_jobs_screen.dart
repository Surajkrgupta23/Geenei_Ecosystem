import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/live_tracking_service.dart';

class ProviderJobsScreen extends StatefulWidget {
  const ProviderJobsScreen({super.key});

  @override
  State<ProviderJobsScreen> createState() => _ProviderJobsScreenState();
}

class _ProviderJobsScreenState extends State<ProviderJobsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadBookings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final token = await ApiClient.getToken();
      final res = await ApiClient.dio.get(
        AppConfig.baseUrl,
        queryParameters: {'action': 'provider-bookings'},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = res.data;
      if (data is Map && data['success'] == true) {
        final list = (data['data']?['bookings'] as List?) ?? [];
        setState(() {
          _bookings = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _isLoading = false;
        });
        for (final b in _bookings) {
          if (b['status']?.toString() == 'on_the_way') {
            final bid = int.tryParse('${b['id']}');
            final pid = int.tryParse('${b['provider_id']}');
            if (bid != null) {
              LiveTrackingService.startTracking(bid, providerId: pid);
            }
          }
        }
      } else {
        setState(() {
          _error = (data is Map ? data['message'] : null) ?? 'Failed to load jobs';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Network error loading assigned jobs.';
        _isLoading = false;
      });
    }
  }

  Future<void> _performAction(int bookingId, String actionType, {String? otp}) async {
    try {
      final token = await ApiClient.getToken();
      final res = await ApiClient.dio.post(
        AppConfig.baseUrl,
        queryParameters: {'action': 'provider-booking-action'},
        data: {
          'booking_id': bookingId,
          'action_type': actionType,
          if (otp != null) 'otp': otp,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      final data = res.data;
      if (!mounted) return;

      if (data is Map && data['success'] == true) {
        if (actionType == 'on_the_way') {
          LiveTrackingService.startTracking(bookingId);
        } else if (actionType == 'arrived' || actionType == 'complete' || actionType == 'reject') {
          LiveTrackingService.stopTracking(
            bookingId,
            actionType == 'complete' ? 'completed' : actionType,
          );
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message']?.toString() ?? 'Status updated!'),
            backgroundColor: Colors.green,
          ),
        );
        _loadBookings();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((data is Map ? data['message']?.toString() : null) ?? 'Action failed'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = e.response?.data is Map
          ? (e.response!.data['message']?.toString() ?? 'Request failed')
          : 'Network error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showOtpDialog(int bookingId) async {
    final otpCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start Job — Enter OTP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ग्राहक से 4-अंकीय Start OTP पूछकर दर्ज करें:'),
            const SizedBox(height: 12),
            TextField(
              controller: otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(
                labelText: '4-Digit OTP',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Verify & Start'),
          ),
        ],
      ),
    );

    if (confirmed == true && otpCtrl.text.trim().isNotEmpty) {
      await _performAction(bookingId, 'start_job', otp: otpCtrl.text.trim());
    }
  }

  String _formatSlot(dynamic hour) {
    final h = int.tryParse(hour?.toString() ?? '') ?? 9;
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:00 $suffix';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'assigned':
        return Colors.blue;
      case 'accepted':
        return Colors.indigo;
      case 'on_the_way':
      case 'arrived':
        return Colors.deepPurple;
      case 'in_progress':
        return Colors.orange;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildActionButtons(Map<String, dynamic> b) {
    final id = int.tryParse(b['id'].toString()) ?? 0;
    final status = b['status']?.toString() ?? '';

    switch (status) {
      case 'assigned':
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _performAction(id, 'reject'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Reject'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () => _performAction(id, 'accept'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                child: const Text('Accept Job'),
              ),
            ),
          ],
        );
      case 'accepted':
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _performAction(id, 'on_the_way'),
            icon: const Icon(Icons.directions_bike),
            label: const Text('On The Way'),
          ),
        );
      case 'on_the_way':
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _performAction(id, 'arrived'),
            icon: const Icon(Icons.location_on),
            label: const Text('Arrived at Location'),
          ),
        );
      case 'arrived':
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _showOtpDialog(id),
            icon: const Icon(Icons.lock_open),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            label: const Text('Start Job (Enter OTP)'),
          ),
        );
      case 'in_progress':
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _performAction(id, 'complete'),
            icon: const Icon(Icons.check_circle),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            label: const Text('Complete Job'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildJobList(List<Map<String, dynamic>> jobs) {
    if (jobs.isEmpty) {
      return const Center(
        child: Text('कोई जॉब उपलब्ध नहीं है।', style: TextStyle(color: Colors.grey, fontSize: 15)),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBookings,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: jobs.length,
        itemBuilder: (context, index) {
          final b = jobs[index];
          final status = b['status']?.toString() ?? '';
          final items = (b['items'] as List?) ?? [];
          final color = _statusColor(status);

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        b['booking_code']?.toString() ?? '',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          status.replaceAll('_', ' ').toUpperCase(),
                          style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '👤 ${b['customer_name'] ?? 'Customer'}  •  📞 ${b['customer_phone'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text('📅 ${b['scheduled_date']}  •  ⏰ ${_formatSlot(b['slot_hour'])}'),
                  const SizedBox(height: 4),
                  Text('📍 ${b['service_address'] ?? ''}', style: const TextStyle(color: Colors.black87)),
                  if (items.isNotEmpty) ...[
                    const Divider(height: 18),
                    ...items.map((it) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${it['service_name_snapshot']} × ${it['quantity']}'),
                              Text('₹${it['line_total']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            ],
                          ),
                        )),
                  ],
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Payment: ${(b['payment_method'] ?? 'cash').toString().toUpperCase()} (${b['payment_status'] ?? 'pending'})',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      Text(
                        'Total: ₹${b['total_amount']}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildActionButtons(b),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeJobs = _bookings
        .where((b) => !['completed', 'cancelled'].contains(b['status']?.toString()))
        .toList();
    final historyJobs = _bookings
        .where((b) => ['completed', 'cancelled'].contains(b['status']?.toString()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Assigned Jobs'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Active (${activeJobs.length})'),
            Tab(text: 'History (${historyJobs.length})'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 10),
                      ElevatedButton(onPressed: _loadBookings, child: const Text('Retry')),
                    ],
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildJobList(activeJobs),
                    _buildJobList(historyJobs),
                  ],
                ),
    );
  }
}
