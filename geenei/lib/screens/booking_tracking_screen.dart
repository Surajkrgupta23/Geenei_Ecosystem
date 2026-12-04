import 'package:flutter/material.dart';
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
  int _rating = 5;
  final _commentCtrl = TextEditingController();
  String _paymentMethod = 'cash';

  @override
  void initState() {
    super.initState();
    _loadDetail();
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

  Future<void> _submitPayAndReview() async {
    final res = await ApiService.post('booking-pay-review', {
      'booking_id': widget.bookingId,
      'customer_id': widget.customerId,
      'rating': _rating,
      'comment': _commentCtrl.text.trim(),
      'payment_method': _paymentMethod,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Done')),
      );
      _loadDetail();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_booking != null ? 'Booking ${_booking!['booking_code']}' : 'Track Booking'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadDetail),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _booking == null
              ? const Center(child: Text('Booking not found'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Status: ${_booking!['status']}'.toUpperCase(),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppConfig.primaryColor)),
                            const SizedBox(height: 8),
                            Text('Start OTP: ${_booking!['start_otp']}',
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            Text('Provider: ${_booking!['provider_name'] ?? 'Auto-assigning nearest partner...'}'),
                            Text('Scheduled: ${_booking!['scheduled_date']} at ${_booking!['slot_hour']}:00'),
                            Text('Total: ₹${_booking!['total_amount']} (${_booking!['payment_status']})'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_booking!['payment_status'] != 'paid')
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Pay & Rate Service', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: _paymentMethod,
                                decoration: const InputDecoration(labelText: 'Payment Method', border: OutlineInputBorder()),
                                items: const [
                                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                                  DropdownMenuItem(value: 'upi', child: Text('UPI')),
                                ],
                                onChanged: (v) => setState(() => _paymentMethod = v ?? 'cash'),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: List.generate(5, (i) {
                                  final star = i + 1;
                                  return IconButton(
                                    icon: Icon(
                                      star <= _rating ? Icons.star : Icons.star_border,
                                      color: Colors.amber,
                                    ),
                                    onPressed: () => setState(() => _rating = star),
                                  );
                                }),
                              ),
                              TextField(
                                controller: _commentCtrl,
                                decoration: const InputDecoration(labelText: 'Review Comment', border: OutlineInputBorder()),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _submitPayAndReview,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppConfig.primaryColor,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Complete Payment & Submit Review'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}
