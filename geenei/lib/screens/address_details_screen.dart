import 'package:flutter/material.dart';
import '../core/app_config.dart';

class AddressDetailsScreen extends StatefulWidget {
  final double latitude;
  final double longitude;
  final String fetchedAddress;

  const AddressDetailsScreen({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.fetchedAddress,
  });

  @override
  State<AddressDetailsScreen> createState() => _AddressDetailsScreenState();
}

class _AddressDetailsScreenState extends State<AddressDetailsScreen> {
  final _houseCtrl = TextEditingController();
  final _floorCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  late final TextEditingController _areaCtrl;
  String _label = 'Home';

  @override
  void initState() {
    super.initState();
    _areaCtrl = TextEditingController(text: widget.fetchedAddress);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enter Address Details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppConfig.softOrange,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on, color: AppConfig.primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.fetchedAddress.isNotEmpty
                        ? widget.fetchedAddress
                        : 'Lat: ${widget.latitude.toStringAsFixed(5)}, Lng: ${widget.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('Save As', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: ['Home', 'Work', 'Other'].map((lbl) {
              final selected = _label == lbl;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ChoiceChip(
                  label: Text(lbl),
                  selected: selected,
                  selectedColor: AppConfig.softOrange,
                  onSelected: (_) => setState(() => _label = lbl),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _houseCtrl,
            decoration: const InputDecoration(
              labelText: 'House / Flat / Plot No. *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _floorCtrl,
            decoration: const InputDecoration(
              labelText: 'Floor / Building / Apartment Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _landmarkCtrl,
            decoration: const InputDecoration(
              labelText: 'Nearby Landmark (Optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _areaCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Street, Area, City & Pincode *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConfig.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              final parts = [
                _houseCtrl.text.trim(),
                _floorCtrl.text.trim(),
                _landmarkCtrl.text.trim(),
                _areaCtrl.text.trim(),
              ].where((e) => e.isNotEmpty).toList();
              Navigator.pop(context, {
                'label': _label,
                'address': parts.join(', '),
                'latitude': widget.latitude,
                'longitude': widget.longitude,
              });
            },
            child: const Text('Save Address', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
