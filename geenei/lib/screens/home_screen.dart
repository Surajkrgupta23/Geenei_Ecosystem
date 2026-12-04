import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';
import 'rate_card_screen.dart';
import 'booking_tracking_screen.dart';
import 'location_picker_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> customer;
  const HomeScreen({super.key, required this.customer});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  List<dynamic> _categories = [];
  List<dynamic> _trendingServices = [];
  List<dynamic> _bookings = [];
  bool _loading = true;
  late String _address;
  String _searchQuery = '';
  final PageController _bannerCtrl = PageController();
  int _bannerIndex = 0;
  Timer? _bannerTimer;

  List<dynamic> _banners = [];

  Color _parseHex(String? hex, Color fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceAll('#', '');
    final val = int.tryParse('FF$clean', radix: 16);
    return val != null ? Color(val) : fallback;
  }

  final List<Color> _tileColors = const [
    Color(0xFFFFF0E6),
    Color(0xFFE0F2FE),
    Color(0xFFFEF3C7),
    Color(0xFFFCE7F3),
    Color(0xFFEDE9FE),
    Color(0xFFDCFCE7),
    Color(0xFFE0E7FF),
    Color(0xFFF1F5F9),
  ];

  @override
  void initState() {
    super.initState();
    _address = widget.customer['default_address'] ?? 'Lucknow, Uttar Pradesh';
    _loadData();
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_bannerCtrl.hasClients || _banners.isEmpty) return;
      _bannerCtrl.nextPage(
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      try {
        final catRes = await ApiService.get('catalog-categories');
        if (mounted && catRes['success'] == true) {
          _categories = catRes['data']?['categories'] ?? [];
        }
      } catch (_) {}

      try {
        final srvRes = await ApiService.get('catalog-services');
        if (mounted && srvRes['success'] == true) {
          _trendingServices = (srvRes['data']?['services'] ?? []).take(8).toList();
        }
      } catch (_) {}

      try {
        final banRes = await ApiService.get('catalog-banners');
        if (mounted && banRes['success'] == true) {
          _banners = banRes['data']?['banners'] ?? [];
        }
      } catch (_) {}

      try {
        final bkRes = await ApiService.get('booking-list', {'customer_id': '${widget.customer['id']}'});
        if (mounted && bkRes['success'] == true) {
          _bookings = bkRes['data']?['bookings'] ?? [];
        }
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editLocation() async {
    final res = await ApiService.get('customer-addresses', {'customer_id': '${widget.customer['id']}'});
    final List<dynamic> addresses = res['data']?['addresses'] ?? [];
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Saved Addresses', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(Icons.add_location_alt_outlined, color: AppConfig.primaryColor),
                  label: const Text('Add New', style: TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.bold)),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _addNewAddressFromMap();
                  },
                ),
              ],
            ),
            const Divider(),
            if (addresses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No saved addresses yet. Tap "Add New" to pick on map.', textAlign: TextAlign.center),
              )
            else
              ...addresses.map((a) {
                final isDef = int.tryParse('${a['is_default']}') == 1;
                return ListTile(
                  leading: Icon(
                    a['label'] == 'Work' ? Icons.work_outline : Icons.home_outlined,
                    color: isDef ? AppConfig.primaryColor : Colors.black54,
                  ),
                  title: Text('${a['label']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${a['full_address']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                    onPressed: () async {
                      await ApiService.post('customer-delete-address', {
                        'customer_id': widget.customer['id'],
                        'address_id': a['id'],
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      _editLocation();
                    },
                  ),
                  onTap: () async {
                    await ApiService.post('customer-select-address', {
                      'customer_id': widget.customer['id'],
                      'address_id': a['id'],
                    });
                    await _applyActiveAddress(
                      '${a['full_address']}',
                      double.tryParse('${a['latitude']}') ?? 26.8467,
                      double.tryParse('${a['longitude']}') ?? 80.9462,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _addNewAddressFromMap() async {
    final initLat = double.tryParse('${widget.customer['latitude'] ?? ''}') ?? 26.8467;
    final initLng = double.tryParse('${widget.customer['longitude'] ?? ''}') ?? 80.9462;

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialAddress: '',
          initialLat: initLat,
          initialLng: initLng,
        ),
      ),
    );

    if (result != null && '${result['address']}'.isNotEmpty) {
      final label = '${result['label'] ?? 'Home'}';
      final addr = '${result['address']}';
      final lat = result['latitude'] as double;
      final lng = result['longitude'] as double;

      await ApiService.post('customer-add-address', {
        'customer_id': widget.customer['id'],
        'label': label,
        'full_address': addr,
        'latitude': lat,
        'longitude': lng,
      });

      await _applyActiveAddress(addr, lat, lng);
    }
  }

  Future<void> _applyActiveAddress(String addr, double lat, double lng) async {
    widget.customer['default_address'] = addr;
    widget.customer['latitude'] = lat;
    widget.customer['longitude'] = lng;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('customer_json', jsonEncode(widget.customer));
    if (mounted) setState(() => _address = addr);
  }

  List<dynamic> get _filteredCategories {
    if (_searchQuery.trim().isEmpty) return _categories;
    final q = _searchQuery.toLowerCase();
    return _categories.where((c) => '${c['name']}'.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final name = '${widget.customer['name'] ?? 'User'}';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      extendBody: true,
      backgroundColor: AppConfig.bgColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/register_bg.webp', fit: BoxFit.cover),
          Container(color: Colors.white.withValues(alpha: 0.78)),
          SafeArea(
            bottom: false,
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppConfig.primaryColor))
                : _tabIndex == 0
                    ? _buildHomeTab(initial)
                    : _tabIndex == 1
                        ? _buildAllCategoriesTab()
                        : _tabIndex == 2
                            ? _buildBookingsTab()
                            : _buildProfileTab(name, initial),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: NavigationBar(
            height: 66,
            selectedIndex: _tabIndex,
            indicatorColor: AppConfig.softOrange,
            backgroundColor: Colors.white,
            elevation: 0,
            onDestinationSelected: (i) => setState(() => _tabIndex = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: AppConfig.primaryColor),
                label: 'होम',
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded, color: AppConfig.primaryColor),
                label: 'सेवाएँ',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long, color: AppConfig.primaryColor),
                label: 'मेरी बुकिंग',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: AppConfig.primaryColor),
                label: 'प्रोफाइल',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab(String initial) {
    final cats = _filteredCategories;
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Top Brand Header
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/images/app_logo.png', width: 40, height: 40, fit: BoxFit.cover),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Geenei',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
                    Text('Manpower Service Platform', style: TextStyle(fontSize: 11, color: Colors.black54)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, color: AppConfig.darkColor),
                onPressed: () {},
              ),
              CircleAvatar(
                radius: 17,
                backgroundColor: AppConfig.softOrange,
                child: Text(initial, style: const TextStyle(color: AppConfig.primaryColor, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Location Pill
          InkWell(
            onTap: _editLocation,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: AppConfig.primaryColor, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_address,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  ),
                  const Icon(Icons.keyboard_arrow_down, color: Colors.black54, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Dynamic Auto-Scrolling Hero Slider (from DB)
          if (_banners.isNotEmpty) ...[
            SizedBox(
              height: 148,
              child: PageView.builder(
                controller: _bannerCtrl,
                onPageChanged: (i) => setState(() => _bannerIndex = i % _banners.length),
                itemBuilder: (ctx, i) {
                  final b = _banners[i % _banners.length];
                  final imgUrl = b['image_url'] != null && '${b['image_url']}'.isNotEmpty
                      ? '${AppConfig.imageBaseUrl}${b['image_url']}'
                      : null;
                  if (imgUrl != null) {
                    return GestureDetector(
                      onTap: () => setState(() => _tabIndex = 1),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(imgUrl, fit: BoxFit.cover),
                      ),
                    );
                  }
                  final c1 = _parseHex(b['bg_color_start']?.toString(), const Color(0xFF1E3A8A));
                  final c2 = _parseHex(b['bg_color_end']?.toString(), const Color(0xFF2563EB));
                  return Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: [c1, c2],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${b['title'] ?? ''}',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold, height: 1.35),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton(
                                onPressed: () => setState(() => _tabIndex = 1),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: c1,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                ),
                                child: Text('${b['cta_text'] ?? 'अभी बुक करें →'}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.engineering_rounded, color: Colors.white, size: 38),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_banners.length, (i) {
                final active = _bannerIndex == i;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active ? AppConfig.primaryColor : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 14),

          // Search Bar
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'किस सेवा के लिए कामगार चाहिए?',
              hintStyle: const TextStyle(fontSize: 13, color: Colors.black45),
              prefixIcon: const Icon(Icons.search, color: AppConfig.primaryColor),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.grey.shade200),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Section Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('लोकप्रिय सेवाएँ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
              TextButton(
                onPressed: () => setState(() => _tabIndex = 1),
                child: const Text('सभी देखें →', style: TextStyle(color: AppConfig.primaryColor, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 4-Column Category Grid
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 92,
              crossAxisSpacing: 10,
              mainAxisSpacing: 8,
              mainAxisExtent: 96,
            ),
            itemCount: cats.length,
            itemBuilder: (ctx, i) {
              final c = cats[i];
              final bg = _tileColors[i % _tileColors.length];
              return InkWell(
                onTap: () => _openCategory(c),
                borderRadius: BorderRadius.circular(14),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.home_repair_service_rounded, color: AppConfig.primaryColor, size: 26),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${c['name']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),

          // 1. Trending Services
          if (_trendingServices.isNotEmpty) ...[
            const Text('Trending Services',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
            const SizedBox(height: 10),
            SizedBox(
              height: 158,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _trendingServices.length,
                itemBuilder: (ctx, i) {
                  final s = _trendingServices[i];
                  final imgUrl = s['image_url'] != null && '${s['image_url']}'.isNotEmpty
                      ? '${AppConfig.imageBaseUrl}${s['image_url']}'
                      : null;
                  return InkWell(
                    onTap: () => _openCategory({
                      'id': s['category_id'],
                      'name': s['category_name'] ?? 'Services',
                    }),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 145,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                            child: imgUrl != null
                                ? Image.network(imgUrl, height: 82, width: double.infinity, fit: BoxFit.cover)
                                : Container(
                                    height: 82,
                                    width: double.infinity,
                                    color: AppConfig.softOrange,
                                    child: const Icon(Icons.build_rounded, color: AppConfig.primaryColor, size: 32),
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${s['name']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                const SizedBox(height: 3),
                                Text('₹${s['base_price']}',
                                    style: const TextStyle(
                                        color: AppConfig.primaryColor, fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
          ],

          // 2. Why Choose Geenei?
          const Text('Why Choose Geenei?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(child: _WhyTile(icon: Icons.verified_user_rounded, title: 'Verified\nPartners', color: Color(0xFF10B981))),
              SizedBox(width: 10),
              Expanded(child: _WhyTile(icon: Icons.currency_rupee_rounded, title: 'Transparent\nPricing', color: AppConfig.primaryColor)),
              SizedBox(width: 10),
              Expanded(child: _WhyTile(icon: Icons.timer_rounded, title: '60-Min\nArrival', color: Color(0xFF2563EB))),
            ],
          ),
          const SizedBox(height: 22),

          // 3. What Customers Say
          const Text('What Customers Say',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
          const SizedBox(height: 10),
          SizedBox(
            height: 122,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: const [
                _ReviewCard(
                  name: 'Amit Verma',
                  city: 'Lucknow',
                  text: 'AC foam-jet service bahut badhiya thi. Partner time par aaye!',
                ),
                _ReviewCard(
                  name: 'Priya Singh',
                  city: 'Gomti Nagar',
                  text: 'Fixed rate card ki wajah se koi bargaining nahi karni padi.',
                ),
                _ReviewCard(
                  name: 'Rahul Tiwari',
                  city: 'Aliganj',
                  text: 'Plumber ne 30 minute me leakage fix kar diya. Great app!',
                ),
              ],
            ),
          ),
          const SizedBox(height: 90),
        ],
      ),
    );
  }

  Widget _buildAllCategoriesTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('सेवा श्रेणियाँ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const Text('अपनी आवश्यकता के अनुसार सेवा चुनें', style: TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.05,
          ),
          itemCount: _categories.length,
          itemBuilder: (ctx, i) {
            final c = _categories[i];
            final bg = _tileColors[i % _tileColors.length];
            return InkWell(
              onTap: () => _openCategory(c),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.build_circle_outlined, color: AppConfig.primaryColor),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text('${c['description'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBookingsTab() {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: _bookings.isEmpty
          ? const Center(child: Text('अभी तक कोई बुकिंग नहीं है'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _bookings.length,
              itemBuilder: (ctx, i) {
                final b = _bookings[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    title: Text('${b['category_name']} • ${b['booking_code']}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${b['scheduled_date']} • ${b['slot_hour']}:00 • ₹${b['total_amount']}'),
                    trailing: Chip(
                      backgroundColor: AppConfig.softOrange,
                      label: Text('${b['status']}',
                          style: const TextStyle(color: AppConfig.primaryColor, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BookingTrackingScreen(
                          bookingId: int.parse('${b['id']}'),
                          customerId: int.parse('${widget.customer['id']}'),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildProfileTab(String name, String initial) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: AppConfig.softOrange,
                child: Text(initial,
                    style: const TextStyle(fontSize: 28, color: AppConfig.primaryColor, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 10),
              Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
              Text('${widget.customer['phone'] ?? ''}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.book_outlined, color: AppConfig.primaryColor),
                title: const Text('Address Book', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_address, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right),
                onTap: _editLocation,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined, color: AppConfig.primaryColor),
                title: const Text('My Bookings', style: TextStyle(fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => _tabIndex = 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined, color: Colors.black87),
                title: const Text('Privacy Policy'),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _showWebLinkInfo('Privacy Policy', 'https://Geenei.in/privacy-policy'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.description_outlined, color: Colors.black87),
                title: const Text('Terms & Conditions'),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _showWebLinkInfo('Terms & Conditions', 'https://Geenei.in/terms'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.support_agent_outlined, color: Colors.black87),
                title: const Text('Help & Support'),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _showWebLinkInfo('Help & Support', 'https://Geenei.in/support'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
            onTap: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('customer_json');
              if (!mounted) return;
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
          ),
        ),
      ],
    );
  }

  void _showWebLinkInfo(String title, String url) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$title: $url')),
    );
  }

  Future<void> _openCategory(dynamic c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RateCardScreen(
          customer: widget.customer,
          category: c,
          address: _address,
        ),
      ),
    );
    _loadData();
  }
}

class _WhyTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  const _WhyTile({required this.icon, required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withValues(alpha: 0.85), color],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppConfig.darkColor),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final String name;
  final String city;
  final String text;
  const _ReviewCard({required this.name, required this.city, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 16),
              const Icon(Icons.star, color: Colors.amber, size: 16),
              const Icon(Icons.star, color: Colors.amber, size: 16),
              const Icon(Icons.star, color: Colors.amber, size: 16),
              const Icon(Icons.star, color: Colors.amber, size: 16),
              const Spacer(),
              Text(city, style: const TextStyle(fontSize: 11, color: Colors.black45)),
            ],
          ),
          const SizedBox(height: 6),
          Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
          const Spacer(),
          Text('— $name', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
        ],
      ),
    );
  }
}
