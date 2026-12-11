import 'package:flutter/material.dart';
import '../core/app_config.dart';
import '../services/api_service.dart';
import 'service_booking_screen.dart';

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
  bool _loading = true;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.category['name']} Services')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            AppConfig.registerBgUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          Container(color: Colors.white.withValues(alpha: 0.84)),
          _loading
              ? const Center(child: CircularProgressIndicator(color: AppConfig.primaryColor))
              : _services.isEmpty
                  ? const Center(child: Text('इस श्रेणी में अभी कोई सेवा उपलब्ध नहीं है।'))
                  : RefreshIndicator(
                      onRefresh: _loadServices,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _services.length,
                        itemBuilder: (ctx, i) {
                          final s = _services[i];
                          final imgUrl = s['image_url'] != null && '${s['image_url']}'.trim().isNotEmpty
                              ? AppConfig.resolveImageUrl('${s['image_url']}')
                              : null;
                          final desc = '${s['description'] ?? ''}'.trim();
                          final price = double.tryParse('${s['base_price'] ?? 0}') ?? 0.0;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ServiceBookingScreen(
                                      customer: widget.customer,
                                      service: s,
                                      initialAddress: widget.address,
                                    ),
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                padding: const EdgeInsets.all(12),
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
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: imgUrl != null
                                          ? Image.network(imgUrl, width: 78, height: 78, fit: BoxFit.cover)
                                          : Container(
                                              width: 78,
                                              height: 78,
                                              color: AppConfig.softOrange,
                                              child: const Icon(Icons.home_repair_service_rounded,
                                                  color: AppConfig.primaryColor, size: 32),
                                            ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${s['name'] ?? ''}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                              color: AppConfig.darkColor,
                                            ),
                                          ),
                                          if (desc.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              desc,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                '₹${price.toStringAsFixed(0)} • ${s['duration_minutes'] ?? 45} mins',
                                                style: const TextStyle(
                                                  color: AppConfig.primaryColor,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: AppConfig.softOrange,
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: const Row(
                                                  children: [
                                                    Text('चुनें',
                                                        style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.bold,
                                                            color: AppConfig.primaryColor)),
                                                    SizedBox(width: 2),
                                                    Icon(Icons.arrow_forward_rounded,
                                                        size: 13, color: AppConfig.primaryColor),
                                                  ],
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
                            ),
                          );
                        },
                      ),
                    ),
        ],
      ),
    );
  }
}
