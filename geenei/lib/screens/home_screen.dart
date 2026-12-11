import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';
import 'rate_card_screen.dart';
import 'service_booking_screen.dart';
import 'booking_tracking_screen.dart';
import 'location_picker_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> customer;
  const HomeScreen({super.key, required this.customer});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  int _tabIndex = 0;
  List<dynamic> _categories = [];
  List<dynamic> _trendingServices = [];
  Map<String, int> _serviceCountByCat = {};
  List<dynamic> _bookings = [];
  String _bookingFilter = 'all';
  bool _loading = true;
  late String _address;
  String _searchQuery = '';
  final PageController _bannerCtrl = PageController();
  int _bannerIndex = 0;
  Timer? _bannerTimer;
  late final AnimationController _iconBorderCtrl;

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
    _iconBorderCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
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
    _iconBorderCtrl.dispose();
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
          final allSrv = (srvRes['data']?['services'] ?? []) as List<dynamic>;
          final counts = <String, int>{};
          for (final s in allSrv) {
            final cid = '${s['category_id']}';
            counts[cid] = (counts[cid] ?? 0) + 1;
          }
          _serviceCountByCat = counts;
          _trendingServices = allSrv.take(8).toList();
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
          Image.network(
            AppConfig.registerBgUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          Container(color: Colors.white.withValues(alpha: 0.78)),
          SafeArea(
            bottom: false,
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppConfig.primaryColor))
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.03, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey<int>(_tabIndex),
                      child: _tabIndex == 0
                          ? _buildHomeTab(initial)
                          : _tabIndex == 1
                              ? _buildAllCategoriesTab()
                              : _tabIndex == 2
                                  ? _buildBookingsTab()
                                  : _buildProfileTab(name, initial),
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Container(
          height: MediaQuery.sizeOf(context).width < 320 ? 48 : 56,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(0, Icons.home_outlined, Icons.home_rounded, 'होम'),
              _buildNavItem(1, Icons.grid_view_outlined, Icons.grid_view_rounded, 'सेवाएँ'),
              _buildNavItem(2, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'बुकिंग'),
              _buildNavItem(3, Icons.person_outline_rounded, Icons.person_rounded, 'प्रोफाइल'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, IconData activeIcon, String label) {
    final active = _tabIndex == index;
    final compact = MediaQuery.sizeOf(context).width < 320;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: EdgeInsets.symmetric(vertical: compact ? 4 : 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: active
                ? const LinearGradient(
                    colors: [Color(0xFFFF8A00), AppConfig.primaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            boxShadow: active
                ? [
                    BoxShadow(
                      color: AppConfig.primaryColor.withValues(alpha: 0.30),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active ? activeIcon : icon,
                size: 19,
                color: active ? Colors.white : Colors.black54,
              ),
              if (!compact) ...[
                const SizedBox(height: 1),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.1,
                    fontWeight: active ? FontWeight.bold : FontWeight.w600,
                    color: active ? Colors.white : Colors.black54,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab(String initial) {
    final cats = _filteredCategories;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            children: [
              // Fixed Top Brand Header
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      AppConfig.appLogoUrl,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(width: 40, height: 40),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Geenei',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
                        Text('Manpower Service Platform',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: Colors.black54)),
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
              const SizedBox(height: 10),

              // Fixed Location Pill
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
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [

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
                      ? AppConfig.resolveImageUrl('${b['image_url']}')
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

          // Responsive Aesthetic Image + Moving Gradient Icon Cards
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 300
                  ? 3
                  : (constraints.maxWidth >= 170 ? 2 : 1);
              final cardW = (constraints.maxWidth - (cols - 1) * 10) / cols;
              final tileH = (cardW - 12) + 72;
              return GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: tileH,
                ),
                itemCount: cats.length,
            itemBuilder: (ctx, i) {
              final c = cats[i];
              final bg = _tileColors[i % _tileColors.length];
              final countLabel = _serviceCountLabel(c).toLowerCase();
              return InkWell(
                onTap: () => _openCategory(c),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                            child: AspectRatio(
                              aspectRatio: 1.0,
                              child: _buildCategoryCardImage(c, bg),
                            ),
                          ),
                          Positioned(
                            bottom: -13,
                            left: 12,
                            child: _buildMovingIconBadge(c, size: 34),
                          ),
                        ],
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(9, 15, 9, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${c['name']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppConfig.darkColor,
                                  height: 1.15,
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      countLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward,
                                    size: 13,
                                    color: AppConfig.primaryColor,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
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
                      ? AppConfig.resolveImageUrl('${s['image_url']}')
                      : null;
                  return InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ServiceBookingScreen(
                          customer: widget.customer,
                          service: s,
                          initialAddress: _address,
                        ),
                      ),
                    ),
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
          ),
        ),
      ],
    );
  }

  Widget _buildAllCategoriesTab() {
    final cats = _filteredCategories;
    final compact = MediaQuery.sizeOf(context).width < 320;
    final imgSize = compact ? 70.0 : 86.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('सेवा श्रेणियाँ',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppConfig.darkColor)),
              const Text('अपनी आवश्यकता के अनुसार सेवा चुनें',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'सेवा खोजें...',
                  hintStyle: const TextStyle(fontSize: 13, color: Colors.black45),
                  prefixIcon: const Icon(Icons.search, color: AppConfig.primaryColor),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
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
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
              itemCount: cats.length,
              itemBuilder: (ctx, i) {
                final c = cats[i];
                final bg = _tileColors[i % _tileColors.length];
                final countLabel = _serviceCountLabel(c).toLowerCase();
                final desc = '${c['description'] ?? ''}'.trim();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () => _openCategory(c),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              SizedBox(
                                width: imgSize,
                                height: imgSize,
                                child: _buildCategoryCardImage(c, bg),
                              ),
                              Positioned(
                                bottom: -4,
                                right: -4,
                                child: _buildMovingIconBadge(c, size: 28),
                              ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c['name']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppConfig.darkColor,
                                  ),
                                ),
                                if (desc.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    desc,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.black54,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppConfig.softOrange,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        countLabel,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppConfig.primaryColor,
                                        ),
                                      ),
                                    ),
                                    const Row(
                                      children: [
                                        Text(
                                          'बुक करें',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppConfig.primaryColor,
                                          ),
                                        ),
                                        SizedBox(width: 3),
                                        Icon(Icons.arrow_forward_rounded, size: 14, color: AppConfig.primaryColor),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  String _formatBookingSlot(dynamic slotHour) {
    final h = int.tryParse('$slotHour') ?? 0;
    if (h == 0) return '00:00';
    if (h == 12) return '12:00 PM';
    if (h > 12) return '${(h - 12).toString().padLeft(2, '0')}:00 PM';
    return '${h.toString().padLeft(2, '0')}:00 AM';
  }

  String _formatBookingDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  ({String label, Color bg, Color fg, IconData icon}) _bookingStatusStyle(String status) {
    switch (status) {
      case 'completed':
        return (label: 'पूर्ण (Completed)', bg: const Color(0xFFDCFCE7), fg: const Color(0xFF15803D), icon: Icons.check_circle_rounded);
      case 'cancelled':
        return (label: 'रद्द (Cancelled)', bg: const Color(0xFFFEE2E2), fg: const Color(0xFFB91C1C), icon: Icons.cancel_rounded);
      case 'in_progress':
        return (label: 'कार्य जारी', bg: const Color(0xFFDBEAFE), fg: const Color(0xFF1D4ED8), icon: Icons.handyman_rounded);
      case 'on_the_way':
      case 'arrived':
        return (label: 'पार्टनर रास्ते में', bg: const Color(0xFFE0F2FE), fg: const Color(0xFF0369A1), icon: Icons.directions_bike_rounded);
      case 'assigned':
      case 'accepted':
        return (label: 'पार्टनर तय', bg: AppConfig.softOrange, fg: AppConfig.primaryColor, icon: Icons.person_pin_circle_rounded);
      default:
        return (label: 'पार्टनर खोज रहे हैं', bg: const Color(0xFFFEF3C7), fg: const Color(0xFFB45309), icon: Icons.hourglass_top_rounded);
    }
  }

  bool _matchesBookingFilter(Map<String, dynamic> b, String filter) {
    final st = '${b['status'] ?? ''}';
    if (filter == 'all') return true;
    if (filter == 'completed') return st == 'completed';
    if (filter == 'cancelled') return st == 'cancelled';
    return st != 'completed' && st != 'cancelled';
  }

  Widget _buildBookingsTab() {
    final filtered = _bookings.where((b) => _matchesBookingFilter(Map<String, dynamic>.from(b), _bookingFilter)).toList();
    final activeCount = _bookings.where((b) => _matchesBookingFilter(Map<String, dynamic>.from(b), 'active')).length;
    final completedCount = _bookings.where((b) => _matchesBookingFilter(Map<String, dynamic>.from(b), 'completed')).length;
    final cancelledCount = _bookings.where((b) => _matchesBookingFilter(Map<String, dynamic>.from(b), 'cancelled')).length;

    return RefreshIndicator(
      color: AppConfig.primaryColor,
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'मेरी बुकिंग',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppConfig.darkColor),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'आपकी सभी सेवाओं की स्थिति और विवरण',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _loadData,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: const Icon(Icons.refresh_rounded, size: 20, color: AppConfig.primaryColor),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _bookingFilterChip('all', 'सभी (${_bookings.length})'),
                const SizedBox(width: 8),
                _bookingFilterChip('active', 'सक्रिय ($activeCount)'),
                const SizedBox(width: 8),
                _bookingFilterChip('completed', 'पूर्ण ($completedCount)'),
                const SizedBox(width: 8),
                _bookingFilterChip('cancelled', 'रद्द ($cancelledCount)'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(color: AppConfig.softOrange, shape: BoxShape.circle),
                    child: const Icon(Icons.receipt_long_rounded, size: 36, color: AppConfig.primaryColor),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _bookings.isEmpty ? 'अभी तक कोई बुकिंग नहीं है' : 'इस फ़िल्टर में कोई बुकिंग नहीं है',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConfig.darkColor),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'अपनी ज़रूरत के अनुसार सेवा चुनें और तुरंत बुक करें।',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                  if (_bookings.isEmpty) ...[
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: () => setState(() => _tabIndex = 1),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConfig.primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      child: const Text('सेवाएं देखें', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            )
          else
            ...filtered.map((raw) {
              final b = Map<String, dynamic>.from(raw);
              final status = '${b['status'] ?? 'pending_assign'}';
              final st = _bookingStatusStyle(status);
              final isPaid = '${b['payment_status'] ?? 'pending'}' == 'paid';
              final providerName = (b['provider_name'] ?? '').toString().trim();
              final address = (b['service_address'] ?? '').toString().trim();

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BookingTrackingScreen(
                          bookingId: int.parse('${b['id']}'),
                          customerId: int.parse('${widget.customer['id']}'),
                        ),
                      ),
                    ).then((_) => _loadData()),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Row: Category + Code + Status Badge
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppConfig.softOrange,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.home_repair_service_rounded, color: AppConfig.primaryColor, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${b['category_name'] ?? 'Service'}',
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppConfig.darkColor),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '#${b['booking_code'] ?? ''}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: st.bg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(st.icon, size: 13, color: st.fg),
                                    const SizedBox(width: 4),
                                    Text(
                                      st.label,
                                      style: TextStyle(color: st.fg, fontSize: 11, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Schedule & Provider Info
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today_rounded, size: 15, color: AppConfig.primaryColor),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${_formatBookingDate(b['scheduled_date']?.toString())}  •  ${_formatBookingSlot(b['slot_hour'])}',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppConfig.darkColor),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.engineering_rounded, size: 15, color: Color(0xFF64748B)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        providerName.isNotEmpty ? 'पार्टनर: $providerName' : 'पार्टनर असाइन हो रहा है...',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: providerName.isNotEmpty ? AppConfig.darkColor : const Color(0xFFB45309),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (address.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(Icons.location_on_outlined, size: 15, color: Color(0xFF64748B)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          address,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Bottom Row: Amount + Payment + Track CTA
                          Row(
                            children: [
                              Text(
                                '₹${b['total_amount'] ?? '0.00'}',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppConfig.darkColor),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isPaid ? 'Paid' : 'Pay Pending',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: isPaid ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Text(
                                    'विवरण देखें',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppConfig.primaryColor),
                                  ),
                                  SizedBox(width: 4),
                                  Icon(Icons.arrow_forward_rounded, size: 15, color: AppConfig.primaryColor),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _bookingFilterChip(String key, String label) {
    final selected = _bookingFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _bookingFilter = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppConfig.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? AppConfig.primaryColor : Colors.grey.shade300),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : const Color(0xFF475569),
          ),
        ),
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

  Widget _buildMovingIconBadge(dynamic c, {double size = 34}) {
    return AnimatedBuilder(
      animation: _iconBorderCtrl,
      builder: (_, child) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.32),
          gradient: SweepGradient(
            colors: const [
              AppConfig.primaryColor,
              AppConfig.blueColor,
              Color(0xFFFFB703),
              AppConfig.primaryColor,
            ],
            transform: GradientRotation(_iconBorderCtrl.value * 2 * math.pi),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: child,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.26),
        ),
        child: Center(child: _buildCategoryBadgeIcon(c)),
      ),
    );
  }

  Widget _buildCategoryBadgeIcon(dynamic c) {
    final raw = '${c['icon'] ?? ''}'.trim();
    if (raw.isNotEmpty && !raw.startsWith('fa-')) {
      return Text(raw, style: const TextStyle(fontSize: 17));
    }
    return Icon(_mapFaIcon(raw, '${c['name'] ?? ''}'), color: AppConfig.primaryColor, size: 18);
  }

  IconData _mapFaIcon(String rawIcon, String catName) {
    final s = '${rawIcon.toLowerCase()} ${catName.toLowerCase()}';
    if (s.contains('bolt') || s.contains('electric')) return Icons.bolt_outlined;
    if (s.contains('faucet') || s.contains('plumb')) return Icons.plumbing_outlined;
    if (s.contains('snowflake') || s.contains('ac') || s.contains('appliance')) return Icons.ac_unit_outlined;
    if (s.contains('broom') || s.contains('clean')) return Icons.cleaning_services_outlined;
    if (s.contains('paint')) return Icons.format_paint_outlined;
    if (s.contains('hammer') || s.contains('carpent')) return Icons.handyman_outlined;
    if (s.contains('scissors') || s.contains('salon')) return Icons.content_cut_outlined;
    if (s.contains('bug') || s.contains('pest')) return Icons.pest_control_outlined;
    if (s.contains('home')) return Icons.home_outlined;
    return Icons.build_outlined;
  }

  String _serviceCountLabel(dynamic c) {
    final fromApi = int.tryParse('${c['service_count'] ?? ''}');
    final count = fromApi ?? (_serviceCountByCat['${c['id']}'] ?? 0);
    if (count <= 0) return 'Explore';
    return count == 1 ? '1 Service' : '$count Services';
  }

  Widget _buildCategoryCardImage(dynamic c, Color bg) {
    final rawImg = '${c['image_url'] ?? ''}'.trim();
    final fallback = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.home_repair_service_rounded, color: AppConfig.primaryColor, size: 30),
    );
    if (rawImg.isEmpty) return fallback;

    final url = AppConfig.resolveImageUrl(rawImg);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }

  Widget _buildCategoryThumb(dynamic c, Color bg, double size) {
    final rawImg = '${c['image_url'] ?? ''}'.trim();
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(Icons.home_repair_service_rounded, color: AppConfig.primaryColor, size: 26),
    );
    if (rawImg.isEmpty) return fallback;

    final url = AppConfig.resolveImageUrl(rawImg);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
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
