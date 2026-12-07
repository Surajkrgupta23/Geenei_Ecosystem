import 'package:flutter/material.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';

class SlotSelectionScreen extends StatefulWidget {
  final int categoryId;
  final double latitude;
  final double longitude;
  final DateTime initialDate;
  final int? initialHour;

  const SlotSelectionScreen({
    super.key,
    required this.categoryId,
    required this.latitude,
    required this.longitude,
    required this.initialDate,
    this.initialHour,
  });

  @override
  State<SlotSelectionScreen> createState() => _SlotSelectionScreenState();
}

class _SlotSelectionScreenState extends State<SlotSelectionScreen> {
  late DateTime _selectedDate;
  int? _selectedHour;
  List<dynamic> _slots = [];
  bool _loading = true;

  final List<String> _weekdays = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final List<String> _months = const [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
    _selectedHour = widget.initialHour;
    _loadAvailableSlots();
  }

  String _dateApiString(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadAvailableSlots() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('booking-available-slots', {
        'category_id': '${widget.categoryId}',
        'latitude': '${widget.latitude}',
        'longitude': '${widget.longitude}',
        'date': _dateApiString(_selectedDate),
      });
      if (mounted && res['success'] == true) {
        final rawList = (res['data']?['slots'] ?? []) as List<dynamic>;
        final now = DateTime.now();
        final isToday = _selectedDate.year == now.year &&
            _selectedDate.month == now.month &&
            _selectedDate.day == now.day;
        final list = rawList.where((s) {
          final h = int.tryParse('${s['hour']}') ?? 0;
          return !isToday || h > now.hour;
        }).toList();
        setState(() {
          _slots = list;
          if (_slots.isNotEmpty && !_slots.any((s) => int.tryParse('${s['hour']}') == _selectedHour)) {
            _selectedHour = int.tryParse('${_slots.first['hour']}');
          } else if (_slots.isEmpty) {
            _selectedHour = null;
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _slots = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatSlot(int h) {
    if (h == 12) return '12:00 PM';
    if (h > 12) return '${(h - 12).toString().padLeft(2, '0')}:00 PM';
    return '${h.toString().padLeft(2, '0')}:00 AM';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Select date & time')),
      body: Column(
        children: [
          // Horizontal Day Tabs with Orange Underline
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            height: 66,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              itemBuilder: (ctx, i) {
                final d = DateTime.now().add(Duration(days: i));
                final active = d.year == _selectedDate.year &&
                    d.month == _selectedDate.month &&
                    d.day == _selectedDate.day;
                final topLabel = _weekdays[d.weekday - 1];
                final subLabel = i == 0
                    ? 'Today'
                    : (i == 1 ? 'Tomorrow' : '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]}');

                return InkWell(
                  onTap: () {
                    setState(() => _selectedDate = d);
                    _loadAvailableSlots();
                  },
                  child: Container(
                    width: 82,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: active ? AppConfig.primaryColor : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          topLabel,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: active ? FontWeight.bold : FontWeight.w500,
                            color: active ? AppConfig.darkColor : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: active ? AppConfig.darkColor : Colors.black45,
                            fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // 2-Column Time Slots Grid
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppConfig.primaryColor))
                : _slots.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 10),
                              const Text(
                                'इस दिन के लिए कोई पार्टनर उपलब्ध नहीं है। कृपया कोई अन्य दिन चुनें।',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.black54, fontSize: 13.5),
                              ),
                            ],
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent: 50,
                        ),
                        itemCount: _slots.length,
                        itemBuilder: (ctx, i) {
                          final slot = _slots[i];
                          final hour = int.parse('${slot['hour']}');
                          final selected = _selectedHour == hour;
                          return InkWell(
                            onTap: () => setState(() => _selectedHour = hour),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                color: selected ? AppConfig.softOrange : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected ? AppConfig.primaryColor : Colors.grey.shade300,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  _formatSlot(hour),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                                    color: selected ? AppConfig.primaryColor : AppConfig.darkColor,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Bottom Orange Gradient Button
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppConfig.primaryColor, Color(0xFFFF8A00)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ElevatedButton(
                  onPressed: _selectedHour == null
                      ? null
                      : () => Navigator.pop(context, {
                            'date': _selectedDate,
                            'hour': _selectedHour,
                          }),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'Select date & time',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
