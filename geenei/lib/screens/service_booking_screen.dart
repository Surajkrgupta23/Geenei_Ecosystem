import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';
import 'booking_tracking_screen.dart';
import 'location_picker_screen.dart';
import 'slot_selection_screen.dart';

class ServiceBookingScreen extends StatefulWidget {
  final Map<String, dynamic> customer;
  final Map<String, dynamic> service;
  final String initialAddress;

  const ServiceBookingScreen({
    super.key,
    required this.customer,
    required this.service,
    required this.initialAddress,
  });

  @override
  State<ServiceBookingScreen> createState() => _ServiceBookingScreenState();
}

class _ServiceBookingScreenState extends State<ServiceBookingScreen> {
  late String _address;
  late double _lat;
  late double _lng;
  DateTime _selectedDate = DateTime.now();
  int? _selectedHour;
  String _paymentMethod = 'cash';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _address = widget.initialAddress;
    _lat = double.tryParse('${widget.customer['latitude'] ?? ''}') ?? 26.8467;
    _lng = double.tryParse('${widget.customer['longitude'] ?? ''}') ?? 80.9462;
  }

  double get _basePrice => double.tryParse('${widget.service['base_price'] ?? 0}') ?? 0.0;
  double get _taxPct => double.tryParse('${widget.service['tax_percentage'] ?? 0}') ?? 0.0;
  double get _taxAmount => double.parse((_basePrice * (_taxPct / 100)).toStringAsFixed(2));
  double get _totalAmount => double.parse((_basePrice + _taxAmount).toStringAsFixed(2));

  String _formatSlot(int h) {
    if (h == 12) return '12:00 PM';
    if (h > 12) return '${h - 12}:00 PM';
    return '$h:00 AM';
  }

  Future<void> _changeAddress() async {
    try {
      final res = await ApiService.get('customer-addresses', {'customer_id': '${widget.customer['id']}'});
      final List<dynamic> addresses = res['data']?['addresses'] ?? [];
      if (!mounted) return;

      await showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('पता बदलें (Change Address)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  TextButton.icon(
                    icon: const Icon(Icons.add_location_alt_outlined, color: AppConfig.primaryColor, size: 18),
                    label: const Text('Add New', style: TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.bold)),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _pickFromMap();
                    },
                  ),
                ],
              ),
              const Divider(),
              if (addresses.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No saved addresses. Tap "Add New" to select on map.', textAlign: TextAlign.center),
                )
              else
                ...addresses.map((a) => ListTile(
                      leading: const Icon(Icons.location_on_outlined, color: AppConfig.primaryColor),
                      title: Text('${a['label']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${a['full_address']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () async {
                        await ApiService.post('customer-select-address', {
                          'customer_id': widget.customer['id'],
                          'address_id': a['id'],
                        });
                        await _applyAddress(
                          '${a['full_address']}',
                          double.tryParse('${a['latitude']}') ?? _lat,
                          double.tryParse('${a['longitude']}') ?? _lng,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    )),
            ],
          ),
        ),
      );
    } catch (_) {
      await _pickFromMap();
    }
  }

  Future<void> _pickFromMap() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialAddress: '',
          initialLat: _lat,
          initialLng: _lng,
        ),
      ),
    );
    if (result != null && '${result['address']}'.isNotEmpty) {
      final addr = '${result['address']}';
      final lat = result['latitude'] as double;
      final lng = result['longitude'] as double;
      await ApiService.post('customer-add-address', {
        'customer_id': widget.customer['id'],
        'label': '${result['label'] ?? 'Home'}',
        'full_address': addr,
        'latitude': lat,
        'longitude': lng,
      });
      await _applyAddress(addr, lat, lng);
    }
  }

  Future<void> _applyAddress(String addr, double lat, double lng) async {
    widget.customer['default_address'] = addr;
    widget.customer['latitude'] = lat;
    widget.customer['longitude'] = lng;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('customer_json', jsonEncode(widget.customer));
    if (mounted) {
      setState(() {
        _address = addr;
        _lat = lat;
        _lng = lng;
      });
    }
  }

  Future<void> _selectDateTime() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => SlotSelectionScreen(
          categoryId: int.tryParse('${widget.service['category_id']}') ?? 1,
          latitude: _lat,
          longitude: _lng,
          initialDate: _selectedDate,
          initialHour: _selectedHour,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _selectedDate = result['date'] as DateTime;
        _selectedHour = result['hour'] as int;
      });
    }
  }

  Future<void> _bookNow() async {
    if (_address.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('कृपया सेवा स्थान (Address) चुनें')),
      );
      return;
    }
    if (_selectedHour == null) {
      await _selectDateTime();
      if (_selectedHour == null) return;
    }

    setState(() => _submitting = true);
    try {
      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

      final res = await ApiService.post('booking-create', {
        'customer_id': widget.customer['id'],
        'category_id': widget.service['category_id'],
        'scheduled_date': dateStr,
        'slot_hour': _selectedHour,
        'service_address': _address,
        'latitude': _lat,
        'longitude': _lng,
        'payment_method': _paymentMethod,
        'items': [
          {'service_id': int.parse('${widget.service['id']}'), 'quantity': 1}
        ],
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Network error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final imgUrl = s['image_url'] != null && '${s['image_url']}'.trim().isNotEmpty
        ? AppConfig.resolveImageUrl('${s['image_url']}')
        : null;
    final pricingType = '${s['pricing_type'] ?? 'fixed'}'.replaceAll('_', ' ').toUpperCase();

    return Scaffold(
      appBar: AppBar(title: Text('${s['name'] ?? 'Service Details'}')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            AppConfig.registerBgUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          Container(color: Colors.white.withValues(alpha: 0.84)),
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
            children: [
              // 1. Service Hero Image & Details Card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                      child: imgUrl != null
                          ? Image.network(imgUrl, height: 185, fit: BoxFit.cover)
                          : Container(
                              height: 150,
                              color: AppConfig.softOrange,
                              child: const Icon(Icons.home_repair_service_rounded, size: 56, color: AppConfig.primaryColor),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppConfig.softOrange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('${s['category_name'] ?? 'Service'}',
                                    style: const TextStyle(
                                        fontSize: 11, fontWeight: FontWeight.bold, color: AppConfig.primaryColor)),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('$pricingType • ${s['duration_minutes'] ?? 45} mins',
                                    style: const TextStyle(
                                        fontSize: 11, fontWeight: FontWeight.w600, color: AppConfig.blueColor)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text('${s['name']}',
                              style: const TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
                          if ('${s['description'] ?? ''}'.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('${s['description']}',
                                style: const TextStyle(fontSize: 13, color: Colors.black54, height: 1.4)),
                          ],
                          const SizedBox(height: 12),
                          Text('₹${_basePrice.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w800, color: AppConfig.primaryColor)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Selected Service Address (Default + Change)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('सेवा स्थान (Service Address)',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
                        TextButton(
                          onPressed: _changeAddress,
                          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 28)),
                          child: const Text('Change',
                              style: TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: AppConfig.primaryColor, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_address, style: const TextStyle(fontSize: 13, color: Colors.black87)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. Date & Time Slot Selector (Opens dedicated availability screen)
              InkWell(
                onTap: _selectDateTime,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppConfig.softOrange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.calendar_month_rounded, color: AppConfig.primaryColor, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('दिनांक और समय (Date & Time)',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
                            const SizedBox(height: 3),
                            Text(
                              _selectedHour != null
                                  ? '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year} • ${_formatSlot(_selectedHour!)}'
                                  : 'उपलब्ध स्लॉट चुनने के लिए टैप करें',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: _selectedHour != null ? FontWeight.w600 : FontWeight.normal,
                                color: _selectedHour != null ? AppConfig.primaryColor : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppConfig.primaryColor),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 4. Price Summary (सेवा लागत + बुकिंग शुल्क)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('भुगतान विवरण (Price Breakdown)',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
                    const SizedBox(height: 10),
                    _priceRow('सेवा लागत (Service Charge)', '₹${_basePrice.toStringAsFixed(2)}'),
                    const SizedBox(height: 6),
                    _priceRow('बुकिंग शुल्क / GST (${_taxPct.toStringAsFixed(0)}%)',
                        '₹${_taxAmount.toStringAsFixed(2)}'),
                    const Divider(height: 18),
                    _priceRow('कुल देय राशि (Total)', '₹${_totalAmount.toStringAsFixed(2)}', bold: true),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Text('भुगतान माध्यम:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 10),
                        ChoiceChip(
                          label: const Text('Cash'),
                          selected: _paymentMethod == 'cash',
                          selectedColor: AppConfig.softOrange,
                          onSelected: (_) => setState(() => _paymentMethod = 'cash'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('UPI'),
                          selected: _paymentMethod == 'upi',
                          selectedColor: AppConfig.softOrange,
                          onSelected: (_) => setState(() => _paymentMethod = 'upi'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Sticky Book Now Bottom Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 12, offset: const Offset(0, -3)),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('कुल राशि', style: TextStyle(fontSize: 11, color: Colors.black54)),
                        Text('₹${_totalAmount.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w800, color: AppConfig.darkColor)),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppConfig.blueColor, AppConfig.primaryColor],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton(
                          onPressed: _submitting ? null : _bookNow,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(
                            _submitting ? 'Booking...' : 'Book Now →',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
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

  Widget _priceRow(String label, String value, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: bold ? 14 : 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                color: bold ? AppConfig.darkColor : Colors.black54)),
        Text(value,
            style: TextStyle(
                fontSize: bold ? 15 : 13,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: bold ? AppConfig.primaryColor : AppConfig.darkColor)),
      ],
    );
  }
}
