import 'package:flutter/material.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';
import 'booking_tracking_screen.dart';

class RateCardScreen extends StatefulWidget {
  final Map<String, dynamic> customer;
  final Map<String, dynamic> category;
  final String address;

  const RateCardScreen({
    super.key,
    required this.customer,
    required this.category,
    required this.address,
  });

  @override
  State<RateCardScreen> createState() => _RateCardScreenState();
}

class _RateCardScreenState extends State<RateCardScreen> {
  List<dynamic> _services = [];
  final Map<int, int> _cart = {};
  bool _loading = true;
  bool _submitting = false;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  int _selectedHour = 10;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('catalog-services', {'category_id': '${widget.category['id']}'});
      if (mounted) {
        setState(() => _services = res['data']?['services'] ?? []);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _cartTotal {
    double sum = 0;
    for (final s in _services) {
      final id = int.parse('${s['id']}');
      final qty = _cart[id] ?? 0;
      if (qty > 0) {
        sum += double.parse('${s['base_price']}') * qty;
      }
    }
    return sum;
  }

  Future<void> _confirmBooking() async {
    if (_cart.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final items = _cart.entries
          .where((e) => e.value > 0)
          .map((e) => {'service_id': e.key, 'quantity': e.value})
          .toList();

      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

      final res = await ApiService.post('booking-create', {
        'customer_id': widget.customer['id'],
        'category_id': widget.category['id'],
        'scheduled_date': dateStr,
        'slot_hour': _selectedHour,
        'service_address': widget.address,
        'latitude': widget.customer['latitude'] ?? 28.6139,
        'longitude': widget.customer['longitude'] ?? 77.2090,
        'payment_method': 'cash',
        'items': items,
      });

      if (res['success'] == true && mounted) {
        final bookingId = int.parse('${res['data']['booking_id']}');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => BookingTrackingScreen(
              bookingId: bookingId,
              customerId: int.parse('${widget.customer['id']}'),
            ),
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'Booking failed')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.category['name']} Rate Card')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _services.length,
                    itemBuilder: (ctx, i) {
                      final s = _services[i];
                      final id = int.parse('${s['id']}');
                      final qty = _cart[id] ?? 0;
                      final imgUrl = s['image_url'] != null && '${s['image_url']}'.isNotEmpty
                          ? '${AppConfig.imageBaseUrl}${s['image_url']}'
                          : null;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: imgUrl != null
                                    ? Image.network(imgUrl, width: 68, height: 68, fit: BoxFit.cover)
                                    : Container(
                                        width: 68,
                                        height: 68,
                                        color: Colors.orange.shade50,
                                        child: const Icon(Icons.build_rounded, color: AppConfig.primaryColor),
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                    const SizedBox(height: 4),
                                    Text('₹${s['base_price']} • ${s['duration_minutes'] ?? 45} mins',
                                        style: const TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                              qty == 0
                                  ? OutlinedButton(
                                      onPressed: () => setState(() => _cart[id] = 1),
                                      child: const Text('Add'),
                                    )
                                  : Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle_outline),
                                          onPressed: () => setState(() {
                                            if (qty <= 1) {
                                              _cart.remove(id);
                                            } else {
                                              _cart[id] = qty - 1;
                                            }
                                          }),
                                        ),
                                        Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        IconButton(
                                          icon: const Icon(Icons.add_circle_outline),
                                          onPressed: () => setState(() => _cart[id] = qty + 1),
                                        ),
                                      ],
                                    ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_cart.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, -2))],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.calendar_today, size: 16),
                                label: Text('${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}'),
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _selectedDate,
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now().add(const Duration(days: 14)),
                                  );
                                  if (picked != null) setState(() => _selectedDate = picked);
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: _selectedHour,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  border: OutlineInputBorder(),
                                ),
                                items: [9, 10, 11, 12, 14, 15, 16, 17, 18]
                                    .map((h) => DropdownMenuItem(value: h, child: Text('$h:00')))
                                    .toList(),
                                onChanged: (v) => setState(() => _selectedHour = v ?? 10),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _submitting ? null : _confirmBooking,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppConfig.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: Text(_submitting
                                ? 'Confirming...'
                                : 'Confirm Booking • ₹${_cartTotal.toStringAsFixed(2)}'),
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
