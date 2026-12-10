import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/app_logo.dart';
import '../../verification/presentation/pending_screen.dart';
import 'location_picker_screen.dart';

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

class ExtraKycDocItem {
  String type;
  TextEditingController numberController;
  String? fileName;
  String? fileBase64;
  Uint8List? fileBytes;

  ExtraKycDocItem({
    required this.type,
    String initialNumber = '',
  }) : numberController = TextEditingController(text: initialNumber);
}

class RegisterScreen extends StatefulWidget {
  final String? initialPhone;
  const RegisterScreen({super.key, this.initialPhone});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _cityController = TextEditingController();
  final _addressStreetController = TextEditingController();
  final _addressPincodeController = TextEditingController();
  final _experienceController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  double? _selectedLatitude;
  double? _selectedLongitude;
  double _serviceRadius = 15.0;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isDeclarationAccepted = false;

  // Real-time inline validation error messages
  String? _nameError;
  String? _phoneError;
  String? _emailError;
  String? _passwordError;
  String? _confirmPasswordError;
  String? _cityError;
  String? _pincodeError;
  String? _bankNameError;
  String? _ifscError;
  String? _accNumberError;
  String? _confirmAccNumberError;
  String? _aadhaarError;
  String? _panError;

  List<String> _selectedCategories = [];
  bool _isLoading = false;
  bool _isLoadingCategories = true;
  List<Map<String, dynamic>> _allCategories = [];

  List<Map<String, dynamic>> _districts = [];
  List<Map<String, dynamic>> _tehseels = [];
  List<Map<String, dynamic>> _blocks = [];
  List<Map<String, dynamic>> _pacsList = [];

  String? _selectedDistrictId;
  String? _selectedDistrictName;
  String? _selectedTehseelId;
  String? _selectedTehseelName;
  String? _selectedBlockId;
  String? _selectedBlockName;
  String? _selectedPacsId;
  String? _selectedPacsName;

  bool _loadingDistricts = false;
  bool _loadingTehseels = false;
  bool _loadingBlocks = false;
  bool _loadingPacs = false;

  final ImagePicker _picker = ImagePicker();
  String? _profilePhotoBase64;
  Uint8List? _profilePhotoBytes;

  final _bankNameController = TextEditingController();
  final _accHolderNameController = TextEditingController();
  final _accNumberController = TextEditingController();
  final _confirmAccNumberController = TextEditingController();
  final _ifscController = TextEditingController();
  final _branchController = TextEditingController();

  final _aadhaarNumberController = TextEditingController();
  String? _aadhaarFileName;
  String? _aadhaarBase64;
  Uint8List? _aadhaarBytes;

  final _panNumberController = TextEditingController();
  String? _panFileName;
  String? _panBase64;
  Uint8List? _panBytes;

  final List<ExtraKycDocItem> _extraDocs = [];
  final List<String> _extraDocTypes = [
    'बैंक पासबुक (Bank Passbook)',
    'ड्राइविंग लाइसेंस (Driving License)',
    'वोटर आईडी (Voter ID)',
    'राशन कार्ड / बिजली बिल (Address Proof)',
    'व्यावसायिक / ITI प्रमाण पत्र (Skill Certificate)',
  ];

  Map<String, dynamic>? _parseMap(dynamic data) {
    if (data == null) return null;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialPhone != null) {
      _phoneController.text = widget.initialPhone!;
    }
    _loadCategories();
    _loadDistricts();
    AppConfig.loadDynamicSettings().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _cityController.dispose();
    _addressStreetController.dispose();
    _addressPincodeController.dispose();
    _experienceController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _bankNameController.dispose();
    _accHolderNameController.dispose();
    _accNumberController.dispose();
    _confirmAccNumberController.dispose();
    _ifscController.dispose();
    _branchController.dispose();
    _aadhaarNumberController.dispose();
    _panNumberController.dispose();
    for (final doc in _extraDocs) {
      doc.numberController.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final response = await ApiClient.dio.get(
      '',
      queryParameters: {'action': ApiEndpoints.categories},
    );
    if (!mounted) return;
    final map = _parseMap(response.data);
    if (map != null && map['success'] == true) {
      final List raw = map['data'] ?? [];
      setState(() {
        _allCategories = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        _isLoadingCategories = false;
        // Default categories list remains empty as requested by user
      });
    } else {
      setState(() => _isLoadingCategories = false);
      final msg = map?['message'] ?? 'Failed to load categories';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  void _validateName(String val) {
    setState(() {
      if (val.trim().isEmpty) {
        _nameError = 'Please enter full name';
      } else if (val.trim().length < 3) {
        _nameError = 'Name must be at least 3 characters';
      } else {
        _nameError = null;
      }
    });
  }

  void _validatePhone(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _phoneError = 'Please enter mobile number';
      } else if (trimmed.length < 10) {
        _phoneError = 'Mobile number must be 10 digits';
      } else if (!RegExp(r'^[6-9]\d{9}$').hasMatch(trimmed)) {
        _phoneError = 'Must be 10 digits starting with 6, 7, 8, or 9';
      } else {
        _phoneError = null;
      }
    });
  }

  void _validateEmail(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _emailError = 'Please enter email address';
      } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(trimmed)) {
        _emailError = 'Enter a valid email (e.g. name@domain.com)';
      } else {
        _emailError = null;
      }
    });
  }

  void _validatePassword(String val) {
    setState(() {
      if (val.isEmpty) {
        _passwordError = 'Please enter password';
      } else if (val.length < 6) {
        _passwordError = 'Password must be at least 6 characters';
      } else {
        _passwordError = null;
      }
      if (_confirmPasswordController.text.isNotEmpty) {
        if (_confirmPasswordController.text != val) {
          _confirmPasswordError = 'Passwords do not match';
        } else {
          _confirmPasswordError = null;
        }
      }
    });
  }

  void _validateConfirmPassword(String val) {
    setState(() {
      if (val.isEmpty) {
        _confirmPasswordError = 'Please confirm your password';
      } else if (val != _passwordController.text) {
        _confirmPasswordError = 'Passwords do not match';
      } else {
        _confirmPasswordError = null;
      }
    });
  }

  void _validateCity(String val) {
    setState(() {
      if (val.trim().isEmpty) {
        _cityError = 'Please enter or pick service city/area';
      } else {
        _cityError = null;
      }
    });
  }

  void _validatePincode(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isNotEmpty && (trimmed.length != 6 || !RegExp(r'^[1-9][0-9]{5}$').hasMatch(trimmed))) {
        _pincodeError = 'Enter valid 6-digit Pincode';
      } else {
        _pincodeError = null;
      }
    });
  }

  void _validateBankName(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _bankNameError = 'Please enter bank name';
      } else if (trimmed.length < 3) {
        _bankNameError = 'Bank name must be at least 3 letters';
      } else {
        _bankNameError = null;
      }
    });
  }

  void _validateIfsc(String val) {
    final trimmed = val.trim().toUpperCase();
    setState(() {
      if (trimmed.isEmpty) {
        _ifscError = 'Please enter IFSC code';
      } else if (trimmed.length != 11 || !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(trimmed)) {
        _ifscError = 'Invalid IFSC code (e.g. SBIN0001234)';
      } else {
        _ifscError = null;
      }
    });
  }

  void _validateAccNumber(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _accNumberError = 'Please enter account number';
      } else if (trimmed.length < 9 || trimmed.length > 18) {
        _accNumberError = 'Account number must be 9 to 18 digits';
      } else {
        _accNumberError = null;
      }
      if (_confirmAccNumberController.text.isNotEmpty) {
        if (_confirmAccNumberController.text.trim() != trimmed) {
          _confirmAccNumberError = 'Account numbers do not match';
        } else {
          _confirmAccNumberError = null;
        }
      }
    });
  }

  void _validateConfirmAccNumber(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _confirmAccNumberError = 'Please re-enter account number';
      } else if (trimmed != _accNumberController.text.trim()) {
        _confirmAccNumberError = 'Account numbers do not match';
      } else {
        _confirmAccNumberError = null;
      }
    });
  }

  void _validateAadhaar(String val) {
    final trimmed = val.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _aadhaarError = 'Please enter Aadhaar number';
      } else if (trimmed.length != 12 || !RegExp(r'^\d{12}$').hasMatch(trimmed)) {
        _aadhaarError = 'Aadhaar must be exactly 12 digits';
      } else {
        _aadhaarError = null;
      }
    });
  }

  void _validatePan(String val) {
    final trimmed = val.trim().toUpperCase();
    setState(() {
      if (trimmed.isEmpty) {
        _panError = 'Please enter PAN card number';
      } else if (trimmed.length != 10 || !RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$').hasMatch(trimmed)) {
        _panError = 'Invalid PAN format (e.g. ABCDE1234F)';
      } else {
        _panError = null;
      }
    });
  }

  Future<void> _loadDistricts() async {
    setState(() => _loadingDistricts = true);
    final response = await ApiClient.dio.get(
      '',
      queryParameters: {'action': ApiEndpoints.districts},
    );
    if (!mounted) return;
    final map = _parseMap(response.data);
    setState(() {
      _loadingDistricts = false;
      if (map != null && map['success'] == true) {
        final List raw = map['data'] ?? [];
        _districts = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
    });
  }

  Future<void> _onDistrictChanged(String? distId) async {
    if (distId == null) return;
    final dist = _districts.firstWhere((d) => d['id'].toString() == distId, orElse: () => {});
    setState(() {
      _selectedDistrictId = distId;
      _selectedDistrictName = dist['name']?.toString() ?? '';
      _selectedTehseelId = null;
      _selectedTehseelName = null;
      _selectedBlockId = null;
      _selectedBlockName = null;
      _selectedPacsId = null;
      _selectedPacsName = null;
      _tehseels = [];
      _blocks = [];
      _pacsList = [];
      _loadingTehseels = true;
      _loadingBlocks = true;
      _loadingPacs = false;
      if (_cityController.text.trim().isEmpty) {
        _cityController.text = _selectedDistrictName ?? '';
      }
    });

    final tehseelsRes = await ApiClient.dio.get('', queryParameters: {
      'action': ApiEndpoints.tehseels,
      'district_id': distId,
    });
    final blocksRes = await ApiClient.dio.get('', queryParameters: {
      'action': ApiEndpoints.blocks,
      'district_id': distId,
    });

    if (!mounted) return;
    final tehMap = _parseMap(tehseelsRes.data);
    final blkMap = _parseMap(blocksRes.data);
    setState(() {
      _loadingTehseels = false;
      _loadingBlocks = false;
      if (tehMap != null && tehMap['success'] == true) {
        final List raw = tehMap['data'] ?? [];
        _tehseels = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
      if (blkMap != null && blkMap['success'] == true) {
        final List raw = blkMap['data'] ?? [];
        _blocks = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
    });
  }

  Future<void> _onTehseelChanged(String? tehId) async {
    if (tehId == null) return;
    final teh = _tehseels.firstWhere((t) => t['id'].toString() == tehId, orElse: () => {});
    setState(() {
      _selectedTehseelId = tehId;
      _selectedTehseelName = teh['name']?.toString() ?? '';
      _selectedBlockId = null;
      _selectedBlockName = null;
      _selectedPacsId = null;
      _selectedPacsName = null;
      _loadingBlocks = true;
      _loadingPacs = false;
    });

    final blocksRes = await ApiClient.dio.get('', queryParameters: {
      'action': ApiEndpoints.blocks,
      'district_id': _selectedDistrictId,
      'tehseel_id': tehId,
    });

    if (!mounted) return;
    final blkMap = _parseMap(blocksRes.data);
    setState(() {
      _loadingBlocks = false;
      if (blkMap != null && blkMap['success'] == true) {
        final List raw = blkMap['data'] ?? [];
        _blocks = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
    });
  }

  Future<void> _onBlockChanged(String? blkId) async {
    if (blkId == null) return;
    final blk = _blocks.firstWhere((b) => b['id'].toString() == blkId, orElse: () => {});
    setState(() {
      _selectedBlockId = blkId;
      _selectedBlockName = blk['name']?.toString() ?? '';
      _selectedPacsId = null;
      _selectedPacsName = null;
      _pacsList = [];
      _loadingPacs = true;
      if (_selectedDistrictName != null && _selectedDistrictName!.isNotEmpty) {
        _cityController.text = '${_selectedDistrictName!} - ${_selectedBlockName!}';
      }
    });

    final pacsRes = await ApiClient.dio.get('', queryParameters: {
      'action': ApiEndpoints.pacs,
      'district_id': _selectedDistrictId,
      'block_id': blkId,
    });

    if (!mounted) return;
    final pacsMap = _parseMap(pacsRes.data);
    setState(() {
      _loadingPacs = false;
      if (pacsMap != null && pacsMap['success'] == true) {
        final List raw = pacsMap['data'] ?? [];
        _pacsList = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
    });
  }

  void _onPacsChanged(String? pacsId) {
    if (pacsId == null) return;
    final pacs = _pacsList.firstWhere((p) => p['id'].toString() == pacsId, orElse: () => {});
    setState(() {
      _selectedPacsId = pacsId;
      _selectedPacsName = pacs['name']?.toString() ?? '';
    });
  }

  Future<void> _pickProfilePhoto() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 500,
      maxHeight: 500,
      imageQuality: 75,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);
      setState(() {
        _profilePhotoBytes = bytes;
        _profilePhotoBase64 = 'data:image/jpeg;base64,$base64Str';
      });
    }
  }

  Future<void> _pickAadhaarFile() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      maxHeight: 1000,
      imageQuality: 75,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);
      setState(() {
        _aadhaarFileName = file.name;
        _aadhaarBytes = bytes;
        _aadhaarBase64 = 'data:image/jpeg;base64,$base64Str';
      });
    }
  }

  Future<void> _pickPanFile() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      maxHeight: 1000,
      imageQuality: 75,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);
      setState(() {
        _panFileName = file.name;
        _panBytes = bytes;
        _panBase64 = 'data:image/jpeg;base64,$base64Str';
      });
    }
  }

  Future<void> _pickExtraDocFile(int index) async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      maxHeight: 1000,
      imageQuality: 75,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);
      setState(() {
        _extraDocs[index].fileName = file.name;
        _extraDocs[index].fileBytes = bytes;
        _extraDocs[index].fileBase64 = 'data:image/jpeg;base64,$base64Str';
      });
    }
  }

  Future<void> _openLocationPicker() async {
    final result = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialQuery: _cityController.text.trim().isNotEmpty
              ? _cityController.text.trim()
              : (_selectedDistrictName ?? ''),
          initialLatitude: _selectedLatitude,
          initialLongitude: _selectedLongitude,
          initialRadiusKm: _serviceRadius,
        ),
      ),
    );

    if (result != null) {
      AppFirebaseService.logEvent('location_selected', parameters: {
        'radius_km': result.radiusKm.round(),
        'city': (result.city ?? result.district ?? 'custom').toString(),
      });
      setState(() {
        _selectedLatitude = result.latitude;
        _selectedLongitude = result.longitude;
        _serviceRadius = result.radiusKm;

        if (result.road != null && result.road!.isNotEmpty) {
          _addressStreetController.text = result.road!;
        } else if (result.landmark != null && result.landmark!.isNotEmpty) {
          _addressStreetController.text = result.landmark!;
        }

        final cityPart = result.city ?? result.district ?? '';
        if (cityPart.isNotEmpty) {
          _cityController.text = cityPart;
        } else {
          _cityController.text = result.address;
        }

        if (result.postcode != null && result.postcode!.isNotEmpty) {
          _addressPincodeController.text = result.postcode!;
        }
      });
    }
  }

  void _openMultiSelectDialog() {
    String searchQuery = '';
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final filtered = _allCategories.where((c) {
              final name = (c['name'] ?? '').toString().toLowerCase();
              final desc = (c['description'] ?? '').toString().toLowerCase();
              return name.contains(searchQuery.toLowerCase()) || desc.contains(searchQuery.toLowerCase());
            }).toList();

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480, maxHeight: 600),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'सेवा श्रेणियां चुनें',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textHeading),
                              ),
                              Text(
                                'अपनी कार्य कुशलता के अनुसार श्रेणियां चुनें',
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'श्रेणी खोजें (Search category)...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.brandOrange),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          filled: true,
                          fillColor: const Color(0xFFFFFDFB),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8)),
                        ),
                        onChanged: (val) => setDialogState(() => searchQuery = val),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: _isLoadingCategories
                            ? const Center(child: CircularProgressIndicator(color: AppColors.brandOrange))
                            : filtered.isEmpty
                                ? const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(20),
                                      child: Text('कोई श्रेणी नहीं मिली', style: TextStyle(color: Colors.grey)),
                                    ),
                                  )
                                : ListView.builder(
                                    shrinkWrap: true,
                                    itemCount: filtered.length,
                                    itemBuilder: (context, i) {
                                      final cat = filtered[i];
                                      final catName = cat['name']?.toString() ?? '';
                                      final catDesc = cat['description']?.toString() ?? '';
                                      final isSelected = _selectedCategories.contains(catName);

                                      return CheckboxListTile(
                                        value: isSelected,
                                        activeColor: AppColors.brandOrange,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        title: Text(
                                          catName,
                                          style: TextStyle(
                                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                            fontSize: 14,
                                            color: isSelected ? AppColors.brandOrangeDark : AppColors.textHeading,
                                          ),
                                        ),
                                        subtitle: catDesc.isNotEmpty ? Text(catDesc, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)) : null,
                                        onChanged: (val) {
                                          setDialogState(() {
                                            if (val == true) {
                                              if (!_selectedCategories.contains(catName)) {
                                                _selectedCategories.add(catName);
                                              }
                                            } else {
                                              if (_selectedCategories.length > 1) {
                                                _selectedCategories.remove(catName);
                                              } else {
                                                _showAlert('कम से कम 1 श्रेणी चुनना आवश्यक है');
                                              }
                                            }
                                          });
                                          setState(() {});
                                        },
                                      );
                                    },
                                  ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: AppColors.brandGradient,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(
                            'पूर्ण करें (${_selectedCategories.length} चयनित)',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAlert(String message, {String title = 'आवश्यक सूचना'}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF7ED),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x1AFF7A00), blurRadius: 12, offset: Offset(0, 4)),
                    ],
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.brandOrange,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSubheading,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandOrange,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(
                      'ठीक है (OK)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showError(String message) {
    _showAlert(message);
  }

  Future<void> _register() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();
    final city = _cityController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    final pincode = _addressPincodeController.text.trim();
    final bankName = _bankNameController.text.trim();
    final ifscCode = _ifscController.text.trim().toUpperCase();
    final accNumber = _accNumberController.text.trim();
    final confirmAccNumber = _confirmAccNumberController.text.trim();
    final aadhaarNo = _aadhaarNumberController.text.trim();
    final panNo = _panNumberController.text.trim().toUpperCase();

    // Trigger all inline validations at once to highlight all invalid fields
    _validateName(name);
    _validatePhone(phone);
    _validateEmail(email);
    _validatePassword(password);
    _validateConfirmPassword(confirmPassword);
    _validateCity(city);
    _validatePincode(pincode);
    _validateBankName(bankName);
    _validateIfsc(ifscCode);
    _validateAccNumber(accNumber);
    _validateConfirmAccNumber(confirmAccNumber);
    _validateAadhaar(aadhaarNo);
    _validatePan(panNo);

    if (name.isEmpty || name.length < 3) {
      _showError('Please enter a valid full name (at least 3 characters)');
      return;
    }

    if (phone.isEmpty || !RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      _showError('Please enter a valid 10-digit mobile number (starts with 6, 7, 8, or 9)');
      return;
    }

    if (email.isEmpty || !RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      _showError('Please enter a valid email address (e.g. name@domain.com)');
      return;
    }

    if (password.isEmpty || password.length < 6) {
      _showError('Password must be at least 6 characters');
      return;
    }
    if (password != confirmPassword) {
      _showError('Password and Confirm Password do not match');
      return;
    }

    if (city.isEmpty) {
      _showError('Please enter service city/area or pick from map');
      return;
    }
    if (pincode.isNotEmpty && !RegExp(r'^[1-9][0-9]{5}$').hasMatch(pincode)) {
      _showError('Please enter a valid 6-digit Pincode');
      return;
    }

    if (_profilePhotoBase64 == null) {
      _showError('Please upload your profile photo (Profile Photo Required)');
      return;
    }

    if (_selectedCategories.isEmpty) {
      _showError('Please select at least one service category (कौशल / सेवा श्रेणी)');
      return;
    }

    if (_selectedDistrictId == null) {
      _showError('Please select your District (जिला चुनें)');
      return;
    }
    if (_selectedBlockId == null) {
      _showError('Please select your Block (विकास खण्ड / ब्लॉक चुनें)');
      return;
    }
    if (_selectedPacsId == null) {
      _showError('Please select your registered PACS committee (पंजीकृत पैक्स समिति)');
      return;
    }

    if (bankName.isEmpty || bankName.length < 3) {
      _showError('Please enter a valid bank name');
      return;
    }

    if (ifscCode.isEmpty || !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(ifscCode)) {
      _showError('Please enter a valid 11-character IFSC code (e.g. SBIN0001234)');
      return;
    }

    if (accNumber.isEmpty || accNumber.length < 9 || accNumber.length > 18) {
      _showError('Bank account number must be between 9 and 18 digits');
      return;
    }
    if (accNumber != confirmAccNumber) {
      _showError('Account Number and Confirm Account Number do not match');
      return;
    }

    if (aadhaarNo.isEmpty || !RegExp(r'^\d{12}$').hasMatch(aadhaarNo)) {
      _showError('Aadhaar number must be exactly 12 digits');
      return;
    }
    if (_aadhaarBase64 == null) {
      _showError('Please upload Aadhaar card document/photo');
      return;
    }

    if (panNo.isEmpty || !RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$').hasMatch(panNo)) {
      _showError('Please enter a valid 10-character PAN number (e.g. ABCDE1234F)');
      return;
    }
    if (_panBase64 == null) {
      _showError('Please upload PAN card document/photo');
      return;
    }

    for (int i = 0; i < _extraDocs.length; i++) {
      final extra = _extraDocs[i];
      final num = extra.numberController.text.trim();
      if (num.isEmpty) {
        _showError('Please enter document number for extra document #${i + 1}');
        return;
      }
      if (extra.fileBase64 == null) {
        _showError('Please upload file for extra document #${i + 1}');
        return;
      }
    }

    if (!_isDeclarationAccepted) {
      _showAlert('Please check the declaration checkbox to confirm your details before submitting.');
      return;
    }

    final List<Map<String, dynamic>> documentsList = [
      {
        'type': 'आधार कार्ड (Aadhaar Card)',
        'number': aadhaarNo,
        'file_base64': _aadhaarBase64,
      },
      {
        'type': 'पैन कार्ड (PAN Card)',
        'number': panNo.toUpperCase(),
        'file_base64': _panBase64,
      },
    ];

    for (final extra in _extraDocs) {
      final num = extra.numberController.text.trim();
      if (extra.type.isNotEmpty && num.isNotEmpty && extra.fileBase64 != null) {
        documentsList.add({
          'type': extra.type,
          'number': num,
          'file_base64': extra.fileBase64,
        });
      }
    }

    final String streetAddress = _addressStreetController.text.trim();
    final String enteredHolderName = _accHolderNameController.text.trim();
    final String bankBranch = _branchController.text.trim();
    final int expYears = (int.tryParse(_experienceController.text.trim()) ?? 0).clamp(0, 70);

    setState(() => _isLoading = true);
    if (NotificationService.fcmToken == null || NotificationService.fcmToken!.isEmpty) {
      await NotificationService.initialize();
    }
    final response = await ApiClient.dio.post(
      '',
      queryParameters: {'action': ApiEndpoints.register},
      data: {
        'name': name,
        'phone': phone,
        'email': email,
        'category': _selectedCategories.join(', '),
        'city': city,
        'street_address': streetAddress,
        'pincode': pincode,
        'latitude': _selectedLatitude,
        'longitude': _selectedLongitude,
        'service_radius': _serviceRadius.round(),
        'password': password,
        'experience_years': expYears,
        'district_id': _selectedDistrictId,
        'district_name': _selectedDistrictName,
        'tehseel_id': _selectedTehseelId,
        'tehseel_name': _selectedTehseelName,
        'block_id': _selectedBlockId,
        'block_name': _selectedBlockName,
        'pacs_id': _selectedPacsId,
        'pacs_name': _selectedPacsName,
        'profile_photo_base64': _profilePhotoBase64,
        'bank_name': bankName,
        'account_holder_name': enteredHolderName.isNotEmpty ? enteredHolderName : name,
        'account_number': accNumber,
        'ifsc_code': ifscCode,
        'bank_branch': bankBranch,
        'declaration_accepted': _isDeclarationAccepted,
        'documents': documentsList,
        'fcm_token': NotificationService.fcmToken ?? '',
      },
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    final data = _parseMap(response.data);
    if (data != null && data['success'] == true) {
      AppFirebaseService.logEvent('registration_completed', parameters: {
        'category_count': _selectedCategories.length,
        'district_id': _selectedDistrictId ?? 'none',
        'pacs_id': _selectedPacsId ?? 'none',
        'service_radius': _serviceRadius.round(),
        'docs_count': documentsList.length,
      });
      AppFirebaseService.triggerInAppEvent('new_partner_registered');
      final token = data['data']['auth_token'];
      if (token != null) {
        await ApiClient.saveToken(token.toString());
        NotificationService.ensureTokenSynced();
      }
      final prov = data['data']['provider'];
      if (prov != null && prov is Map) {
        final provMap = Map<String, dynamic>.from(prov);
        if (_profilePhotoBase64 != null && (provMap['profile_photo'] == null || provMap['profile_photo'].toString().isEmpty)) {
          provMap['profile_photo'] = _profilePhotoBase64;
        }
        await ApiClient.saveProvider(provMap);
      } else if (_profilePhotoBase64 != null) {
        await ApiClient.saveProvider({
          'name': name,
          'phone': phone,
          'email': email,
          'category': _selectedCategories.join(', '),
          'city': city,
          'street_address': streetAddress,
          'pincode': pincode,
          'latitude': _selectedLatitude,
          'longitude': _selectedLongitude,
          'service_radius': _serviceRadius.round(),
          'experience_years': expYears,
          'account_holder_name': enteredHolderName.isNotEmpty ? enteredHolderName : name,
          'bank_branch': bankBranch,
          'declaration_accepted': _isDeclarationAccepted,
          'profile_photo': _profilePhotoBase64,
          'verification_status': 'pending_verification',
        });
      }

      if (!mounted) return;
      final cachedProv = await ApiClient.getProvider();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => PendingScreen(
            phone: phone,
            initialProviderData: cachedProv,
          ),
        ),
        (route) => false,
      );
    } else {
      final msg = data?['message'] ?? 'रजिस्ट्रेशन विफल';
      AppFirebaseService.logEvent('registration_failed', parameters: {'reason': msg.toString()});
      _showAlert(msg.toString(), title: 'रजिस्ट्रेशन सूचना');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/register_bg.webp'),
            fit: BoxFit.fill,
            alignment: Alignment.topCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 768;

                    return Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 14, vertical: 14),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 880),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildHeaderBanner(context),
                              const SizedBox(height: 16),

                              Container(
                                padding: EdgeInsets.all(isWide ? 28 : 18),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x10FF7A00),
                                      blurRadius: 26,
                                      offset: Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                              _buildHeaderAndPhotoSection(isWide),
                              const SizedBox(height: 22),
                              const Divider(color: Color(0xFFFFEDD5), height: 1, thickness: 1),
                              const SizedBox(height: 22),

                              _buildSectionHeader(
                                icon: Icons.person_rounded,
                                title: 'Personal Details (व्यक्तिगत विवरण)',
                              ),
                              const SizedBox(height: 16),
                              _buildResponsiveRow(
                                isWide,
                                _buildField(
                                  'Full Name (पूरा नाम) *',
                                  _nameController,
                                  'e.g. Ramesh Kumar',
                                  Icons.person_rounded,
                                  keyboardType: TextInputType.name,
                                  textCapitalization: TextCapitalization.words,
                                  errorText: _nameError,
                                  onChanged: _validateName,
                                ),
                                _buildField(
                                  'Mobile Number (मोबाइल नंबर) *',
                                  _phoneController,
                                  '98XXXXXXXX',
                                  Icons.phone_android_rounded,
                                  keyboardType: TextInputType.phone,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  maxLength: 10,
                                  errorText: _phoneError,
                                  onChanged: _validatePhone,
                                ),
                              ),
                              _buildResponsiveRow(
                                isWide,
                                _buildField(
                                  'Email Address (ईमेल पता) *',
                                  _emailController,
                                  'ramesh@gmail.com',
                                  Icons.mail_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                                  ],
                                  errorText: _emailError,
                                  onChanged: _validateEmail,
                                ),
                                _buildPasswordField(
                                  'Password (पासवर्ड) *',
                                  _passwordController,
                                  'Min 6 characters',
                                  _obscurePassword,
                                  () {
                                    setState(() => _obscurePassword = !_obscurePassword);
                                  },
                                  errorText: _passwordError,
                                  onChanged: _validatePassword,
                                ),
                              ),
                              _buildPasswordField(
                                'Confirm Password (पासवर्ड पुष्टि) *',
                                _confirmPasswordController,
                                'Re-enter password',
                                _obscureConfirmPassword,
                                () {
                                  setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                                },
                                errorText: _confirmPasswordError,
                                onChanged: _validateConfirmPassword,
                              ),
                              const SizedBox(height: 12),

                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFDFB),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: _selectedLatitude != null ? const Color(0xFFBFDBFE) : const Color(0xFFFED7AA),
                                    width: 1.2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x06000000), blurRadius: 10, offset: Offset(0, 3)),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: _selectedLatitude != null ? const Color(0xFFEFF6FF) : const Color(0xFFFFF7ED),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            _selectedLatitude != null ? Icons.check_circle_rounded : Icons.location_on_rounded,
                                            color: _selectedLatitude != null ? AppColors.brandBlue : AppColors.brandOrange,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Service Area & Address *',
                                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.textHeading),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                _selectedLatitude != null
                                                    ? '📍 Location: (${_selectedLatitude!.toStringAsFixed(3)}, ${_selectedLongitude!.toStringAsFixed(3)})'
                                                    : 'Pin on map or type address below',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: _selectedLatitude != null ? AppColors.brandBlue : AppColors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: _openLocationPicker,
                                          borderRadius: BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              gradient: _selectedLatitude != null ? null : AppColors.brandGradient,
                                              color: _selectedLatitude != null ? const Color(0xFFEFF6FF) : null,
                                              borderRadius: BorderRadius.circular(10),
                                              border: _selectedLatitude != null ? Border.all(color: AppColors.brandBlue, width: 1.2) : null,
                                              boxShadow: _selectedLatitude == null
                                                  ? const [BoxShadow(color: Color(0x22FF7A00), blurRadius: 4, offset: Offset(0, 2))]
                                                  : null,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _selectedLatitude != null ? Icons.edit_location_alt_rounded : Icons.my_location_rounded,
                                                  size: 13,
                                                  color: _selectedLatitude != null ? AppColors.brandBlue : Colors.white,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _selectedLatitude != null ? 'Change' : 'Pick on Map',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: _selectedLatitude != null ? AppColors.brandBlue : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    _buildResponsiveRow(
                                      isWide,
                                      _buildField(
                                        'City / District (शहर / जिला) *',
                                        _cityController,
                                        'e.g. Lucknow / Ayodhya',
                                        Icons.location_city_rounded,
                                        errorText: _cityError,
                                        onChanged: _validateCity,
                                      ),
                                      _buildField(
                                        'Pincode (पिनकोड)',
                                        _addressPincodeController,
                                        'e.g. 226001',
                                        Icons.pin_drop_rounded,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.digitsOnly,
                                          LengthLimitingTextInputFormatter(6),
                                        ],
                                        maxLength: 6,
                                        errorText: _pincodeError,
                                        onChanged: _validatePincode,
                                      ),
                                    ),
                                    const SizedBox(height: 8),

                                    _buildField('House / Shop / Landmark (मकान / दुकान नं. या लैंडमार्क)', _addressStreetController, 'e.g. Shop No. 4, near Bus Stand', Icons.storefront_rounded),
                                    const SizedBox(height: 10),

                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF7ED),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFFED7AA)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              const Row(
                                                children: [
                                                  Icon(Icons.radar_rounded, color: Color(0xFFEA580C), size: 16),
                                                  SizedBox(width: 6),
                                                  Text(
                                                    'Service Radius (कार्यक्षेत्र दायरा):',
                                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textHeading),
                                                  ),
                                                ],
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                                decoration: BoxDecoration(
                                                  color: AppColors.brandOrange,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  '${_serviceRadius.round()} km',
                                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Text('1 km', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                                              Expanded(
                                                child: SliderTheme(
                                                  data: SliderTheme.of(context).copyWith(
                                                    activeTrackColor: AppColors.brandOrange,
                                                    inactiveTrackColor: const Color(0xFFFED7AA),
                                                    thumbColor: AppColors.brandOrangeDark,
                                                    overlayColor: AppColors.brandOrange.withOpacity(0.18),
                                                    trackHeight: 3,
                                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                                  ),
                                                  child: Slider(
                                                    value: _serviceRadius,
                                                    min: 1,
                                                    max: 50,
                                                    divisions: 49,
                                                    onChanged: (val) {
                                                      setState(() => _serviceRadius = val);
                                                    },
                                                  ),
                                                ),
                                              ),
                                              const Text('50 km', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildCategorySelectorField(),
                              const SizedBox(height: 12),
                              _buildField(
                                'Work Experience in Years (कार्य अनुभव - वर्षों में)',
                                _experienceController,
                                'e.g. 3 (वैकल्पिक)',
                                Icons.workspace_premium_rounded,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(2),
                                ],
                                maxLength: 2,
                              ),

                              const SizedBox(height: 22),
                              const Divider(color: Color(0xFFFFEDD5), height: 1, thickness: 1),
                              const SizedBox(height: 22),

                              _buildPacsSection(isWide),

                              const SizedBox(height: 22),
                              const Divider(color: Color(0xFFFFEDD5), height: 1, thickness: 1),
                              const SizedBox(height: 22),

                              _buildBankSection(isWide),

                              const SizedBox(height: 22),
                              const Divider(color: Color(0xFFFFEDD5), height: 1, thickness: 1),
                              const SizedBox(height: 22),

                              _buildKycSection(isWide),

                              const SizedBox(height: 20),

                              _buildDeclarationSection(),

                              const SizedBox(height: 24),

                              _buildSubmitButton(),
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

        const _BottomWavesBar(),
      ],
    ),
  ),
),
);
  }

  // Curved Header Banner Matching Reference Design (Image 2)
  Widget _buildHeaderBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x35FF6A00),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x18000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const ClipOval(
              child: Padding(
                padding: EdgeInsets.all(3),
                child: AppLogo(fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'पार्टनर रजिस्ट्रेशन | सेवा साथी',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16.5,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppConfig.appName,
                  style: const TextStyle(
                    color: Color(0xFFFFE4D6),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildResponsiveRow(bool isWide, Widget left, Widget right) {
    if (isWide) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 16),
            Expanded(child: right),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          left,
          const SizedBox(height: 14),
          right,
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    String? badgeText,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: AppColors.brandGradient,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(color: Color(0x33FF7A00), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textHeading),
          ),
        ),
        if (badgeText != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFED7AA)),
            ),
            child: Text(
              badgeText,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFEA580C)),
            ),
          ),
      ],
    );
  }

  Widget _buildHeaderAndPhotoSection(bool isWide) {
    return Container(
      padding: EdgeInsets.all(isWide ? 18 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDFB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x18FF7A00), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: CircleAvatar(
                  radius: isWide ? 38 : 32,
                  backgroundColor: const Color(0xFFFFF7ED),
                  backgroundImage: _profilePhotoBytes != null ? MemoryImage(_profilePhotoBytes!) : null,
                  child: _profilePhotoBytes == null
                      ? const Icon(Icons.person_rounded, size: 38, color: Color(0xFFEA580C))
                      : null,
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: InkWell(
                  onTap: _pickProfilePhoto,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                      gradient: AppColors.brandGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Color(0x33000000), blurRadius: 4),
                      ],
                    ),
                    child: const Icon(Icons.camera_alt_rounded, size: 13, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'पार्टनर फोटो (Profile Photo) *',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textHeading),
                ),
                const SizedBox(height: 2),
                Text(
                  _profilePhotoBytes != null
                      ? '✓ फोटो चयनित (Ready to upload)'
                      : 'स्पष्ट पासपोर्ट साइज फोटो अपलोड करें',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _profilePhotoBytes != null ? const Color(0xFF059669) : AppColors.textMuted,
                    fontWeight: _profilePhotoBytes != null ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: _pickProfilePhoto,
                  icon: const Icon(Icons.cloud_upload_rounded, size: 15, color: Color(0xFFEA580C)),
                  label: Text(
                    _profilePhotoBytes != null ? 'फोटो बदलें' : 'फोटो अपलोड करें',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFEA580C)),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFF7ED),
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFFFED7AA), width: 1.2),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPacsSection(bool isWide) {
    return Container(
      padding: EdgeInsets.all(isWide ? 18 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDFB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            icon: Icons.account_balance_rounded,
            title: 'रजिस्टर्ड पैक्स विवरण (Registered PACS) *',
          //  badgeText: 'सहकारी नेटवर्क',
          ),
          const SizedBox(height: 16),

          _buildResponsiveRow(
            isWide,
            _buildDropdownField(
              label: '1. जिला चुनें (Select District) *',
              hint: _loadingDistricts ? 'लोड हो रहा है...' : 'जिला चुनें',
              value: _selectedDistrictId,
              items: _districts.map((d) {
                return DropdownMenuItem<String>(
                  value: d['id'].toString(),
                  child: Text(d['name'].toString(), overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: _onDistrictChanged,
              isLoading: _loadingDistricts,
            ),
            _buildDropdownField(
              label: '2. तहसील चुनें (Select Tehseel)',
              hint: _selectedDistrictId == null
                  ? 'पहले जिला चुनें'
                  : (_loadingTehseels ? 'लोड हो रहा है...' : 'तहसील चुनें (वैकल्पिक)'),
              value: _selectedTehseelId,
              items: _tehseels.map((t) {
                return DropdownMenuItem<String>(
                  value: t['id'].toString(),
                  child: Text(t['name'].toString(), overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: _selectedDistrictId == null ? null : _onTehseelChanged,
              isLoading: _loadingTehseels,
            ),
          ),
          _buildResponsiveRow(
            isWide,
            _buildDropdownField(
              label: '3. विकास खण्ड / ब्लॉक चुनें (Select Block) *',
              hint: _selectedDistrictId == null
                  ? 'पहले जिला चुनें'
                  : (_loadingBlocks ? 'लोड हो रहा है...' : 'ब्लॉक चुनें'),
              value: _selectedBlockId,
              items: _blocks.map((b) {
                return DropdownMenuItem<String>(
                  value: b['id'].toString(),
                  child: Text(b['name'].toString(), overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: _selectedDistrictId == null ? null : _onBlockChanged,
              isLoading: _loadingBlocks,
            ),
            _buildDropdownField(
              label: '4. पंजीकृत पैक्स समिति (Registered PACS) *',
              hint: _selectedDistrictId == null
                  ? 'पहले जिला व ब्लॉक चुनें'
                  : (_loadingPacs
                      ? 'पैक्स लोड हो रहे हैं...'
                      : (_pacsList.isEmpty ? 'इस ब्लॉक में कोई पैक्स नहीं मिला' : 'पैक्स समिति चुनें')),
              value: _selectedPacsId,
              items: _pacsList.map((p) {
                return DropdownMenuItem<String>(
                  value: p['id'].toString(),
                  child: Text(p['name'].toString(), overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: _selectedDistrictId == null || _pacsList.isEmpty ? null : _onPacsChanged,
              isLoading: _loadingPacs,
            ),
          ),

          if (_selectedPacsName != null && _selectedPacsName!.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0), width: 1.2),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'सत्यापित पैक्स समिति: $_selectedPacsName',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBankSection(bool isWide) {
    return Container(
      padding: EdgeInsets.all(isWide ? 18 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDFB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            icon: Icons.account_balance_wallet_rounded,
            title: 'Bank Account Details (बैंक खाता विवरण) *',
          ),
          const SizedBox(height: 16),
          _buildResponsiveRow(
            isWide,
            _buildField(
              'Bank Name (बैंक का नाम) *',
              _bankNameController,
              'e.g. State Bank of India, HDFC',
              Icons.business_rounded,
              textCapitalization: TextCapitalization.words,
              errorText: _bankNameError,
              onChanged: _validateBankName,
            ),
            _buildField(
              'IFSC Code (आईएफएससी कोड) *',
              _ifscController,
              'e.g. SBIN0001234',
              Icons.pin_rounded,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                UpperCaseTextFormatter(),
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                LengthLimitingTextInputFormatter(11),
              ],
              maxLength: 11,
              errorText: _ifscError,
              onChanged: _validateIfsc,
            ),
          ),
          _buildResponsiveRow(
            isWide,
            _buildField(
              'Bank Account Number (खाता संख्या) *',
              _accNumberController,
              'Enter account number (9-18 digits)',
              Icons.credit_card_rounded,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(18),
              ],
              maxLength: 18,
              errorText: _accNumberError,
              onChanged: _validateAccNumber,
            ),
            _buildField(
              'Confirm Account Number (खाता संख्या पुनः दर्ज करें) *',
              _confirmAccNumberController,
              'Re-enter account number',
              Icons.credit_card_rounded,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(18),
              ],
              maxLength: 18,
              errorText: _confirmAccNumberError,
              onChanged: _validateConfirmAccNumber,
            ),
          ),
          _buildResponsiveRow(
            isWide,
            _buildField(
              'Account Holder Name (खाताधारक का नाम)',
              _accHolderNameController,
              'Same as Full Name if left blank',
              Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.words,
            ),
            _buildField(
              'Bank Branch Name (बैंक शाखा का नाम)',
              _branchController,
              'e.g. Civil Lines, Ayodhya',
              Icons.store_mall_directory_rounded,
              textCapitalization: TextCapitalization.words,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKycSection(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          icon: Icons.verified_user_rounded,
          title: 'KYC Verification (केवाईसी सत्यापन) *',
        ),
        const SizedBox(height: 16),

        _buildDocumentCard(
          docTitle: '1. Aadhaar Card (आधार कार्ड) *',
          icon: Icons.badge_rounded,
          numberController: _aadhaarNumberController,
          numberHint: 'Enter 12-digit Aadhaar number',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(12),
          ],
          maxLength: 12,
          fileName: _aadhaarFileName,
          fileBytes: _aadhaarBytes,
          onPickFile: _pickAadhaarFile,
          isWide: isWide,
          errorText: _aadhaarError,
          onChanged: _validateAadhaar,
        ),
        const SizedBox(height: 14),

        _buildDocumentCard(
          docTitle: '2. PAN Card (पैन कार्ड) *',
          icon: Icons.credit_card_rounded,
          numberController: _panNumberController,
          numberHint: 'Enter 10-character PAN (e.g. ABCDE1234F)',
          keyboardType: TextInputType.text,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            UpperCaseTextFormatter(),
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
            LengthLimitingTextInputFormatter(10),
          ],
          maxLength: 10,
          fileName: _panFileName,
          fileBytes: _panBytes,
          onPickFile: _pickPanFile,
          isWide: isWide,
          errorText: _panError,
          onChanged: _validatePan,
        ),

        if (_extraDocs.isNotEmpty) ...[
          const SizedBox(height: 14),
          ..._extraDocs.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'अतिरिक्त दस्तावेज़ #${idx + 1}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textHeading),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                        onPressed: () {
                          setState(() {
                            item.numberController.dispose();
                            _extraDocs.removeAt(idx);
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: item.type,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      labelText: 'दस्तावेज़ का प्रकार चुनें',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
                    ),
                    items: _extraDocTypes.map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => item.type = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildDocumentCard(
                    docTitle: item.type,
                    icon: Icons.description_rounded,
                    numberController: item.numberController,
                    numberHint: 'दस्तावेज़ संख्या दर्ज करें',
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      UpperCaseTextFormatter(),
                      LengthLimitingTextInputFormatter(25),
                    ],
                    maxLength: 25,
                    fileName: item.fileName,
                    fileBytes: item.fileBytes,
                    onPickFile: () => _pickExtraDocFile(idx),
                    isWide: isWide,
                    hideCardBorder: true,
                  ),
                ],
              ),
            );
          }),
        ],

        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              setState(() {
                _extraDocs.add(ExtraKycDocItem(type: _extraDocTypes.first));
              });
            },
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18, color: AppColors.brandOrange),
            label: const Text(
              '+ अन्य अतिरिक्त दस्तावेज़ जोड़ें (वैकल्पिक)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.brandOrangeDark),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentCard({
    required String docTitle,
    required IconData icon,
    required TextEditingController numberController,
    required String numberHint,
    required String? fileName,
    required Uint8List? fileBytes,
    required VoidCallback onPickFile,
    required bool isWide,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool isNumeric = false,
    bool hideCardBorder = false,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final hasFile = fileBytes != null;
    final effectiveKeyboardType = isNumeric ? TextInputType.number : keyboardType;

    final numberField = TextField(
      controller: numberController,
      keyboardType: effectiveKeyboardType,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
      decoration: InputDecoration(
        hintText: numberHint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        prefixIcon: Icon(icon, color: errorText != null ? const Color(0xFFDC2626) : AppColors.brandOrange, size: 20),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        filled: true,
        fillColor: const Color(0xFFFFFDFB),
        errorText: errorText,
        errorMaxLines: 2,
        errorStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.4)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.8)),
      ),
    );

    final uploadBox = InkWell(
      onTap: onPickFile,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: hasFile ? const Color(0xFFECFDF5) : const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasFile ? const Color(0xFFA7F3D0) : const Color(0xFFFED7AA),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              hasFile ? Icons.check_circle_rounded : Icons.cloud_upload_rounded,
              color: hasFile ? const Color(0xFF059669) : AppColors.brandOrange,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hasFile ? (fileName ?? 'अपलोड तैयार') : 'फ़ाइल / फोटो अपलोड करें',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: hasFile ? FontWeight.bold : FontWeight.w600,
                  color: hasFile ? const Color(0xFF047857) : AppColors.textSubheading,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hasFile ? const Color(0xFFD1FAE5) : Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: hasFile ? const Color(0xFFA7F3D0) : const Color(0xFFFED7AA)),
              ),
              child: Text(
                hasFile ? 'बदलें' : 'अपलोड',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: hasFile ? const Color(0xFF047857) : AppColors.brandOrangeDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (hideCardBorder) {
      if (isWide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 6, child: numberField),
            const SizedBox(width: 14),
            Expanded(flex: 5, child: uploadBox),
          ],
        );
      }
      return Column(
        children: [
          numberField,
          const SizedBox(height: 10),
          uploadBox,
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFED7AA), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                docTitle,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textHeading),
              ),
              if (hasFile)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 14),
                      SizedBox(width: 4),
                      Text(
                        'Ready',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: numberField),
                const SizedBox(width: 14),
                Expanded(flex: 5, child: uploadBox),
              ],
            )
          else ...[
            numberField,
            const SizedBox(height: 10),
            uploadBox,
          ],
        ],
      ),
    );
  }

  Widget _buildCategorySelectorField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'सेवा श्रेणियां (Skills / Categories) *',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textHeading),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _openMultiSelectDialog,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDFB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFED7AA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.category_rounded, color: AppColors.brandOrange, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _selectedCategories.isEmpty
                        ? 'श्रेणियां चुनें (Select Categories)'
                        : '${_selectedCategories.length} श्रेणियां: ${_selectedCategories.join(", ")}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _selectedCategories.isEmpty ? AppColors.textMuted : AppColors.textHeading,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_drop_down_rounded, color: AppColors.brandOrange, size: 24),
              ],
            ),
          ),
        ),
        if (_selectedCategories.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _selectedCategories.map((cat) {
              return Chip(
                label: Text(cat, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFEA580C))),
                backgroundColor: const Color(0xFFFFF7ED),
                deleteIcon: const Icon(Icons.cancel_rounded, size: 15, color: Color(0xFFEA580C)),
                onDeleted: () {
                  if (_selectedCategories.length > 1) {
                    setState(() => _selectedCategories.remove(cat));
                  } else {
                    _showAlert('कम से कम 1 श्रेणी अनिवार्य है');
                  }
                },
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: const BorderSide(color: Color(0xFFFED7AA)),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller,
    String hint,
    IconData icon, {
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool isPhone = false,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final effectiveKeyboardType = isPhone ? TextInputType.phone : keyboardType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textHeading)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: effectiveKeyboardType,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          textCapitalization: textCapitalization,
          onChanged: onChanged,
          buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            prefixIcon: Icon(icon, color: errorText != null ? const Color(0xFFDC2626) : AppColors.brandOrange, size: 20),
            filled: true,
            fillColor: const Color(0xFFFFFDFB),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            errorText: errorText,
            errorMaxLines: 2,
            errorStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.4)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.8)),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField(
    String label,
    TextEditingController controller,
    String hint,
    bool obscureText,
    VoidCallback onToggle, {
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textHeading)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            prefixIcon: Icon(Icons.lock_rounded, color: errorText != null ? const Color(0xFFDC2626) : AppColors.brandOrange, size: 20),
            suffixIcon: IconButton(
              icon: Icon(
                obscureText ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                color: const Color(0xFF94A3B8),
                size: 20,
              ),
              onPressed: onToggle,
            ),
            filled: true,
            fillColor: const Color(0xFFFFFDFB),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            errorText: errorText,
            errorMaxLines: 2,
            errorStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.4)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.8)),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String hint,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?>? onChanged,
    bool isLoading = false,
  }) {
    final hasMatchingValue = value != null && items.any((item) => item.value == value);
    final safeValue = hasMatchingValue ? value : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textHeading)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: safeValue,
          hint: Row(
            children: [
              if (isLoading) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brandOrange),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  hint,
                  style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            filled: true,
            fillColor: onChanged == null ? const Color(0xFFF8FAFC) : const Color(0xFFFFFDFB),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFFED7AA))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: onChanged == null ? const Color(0xFFE2E8F0) : const Color(0xFFFED7AA))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.brandOrange, width: 1.8)),
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildDeclarationSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isDeclarationAccepted ? const Color(0xFFF0FDF4) : const Color(0xFFFFFDFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isDeclarationAccepted ? const Color(0xFF86EFAC) : const Color(0xFFFED7AA),
          width: 1.2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              value: _isDeclarationAccepted,
              activeColor: AppColors.brandOrange,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
              onChanged: (val) {
                setState(() => _isDeclarationAccepted = val ?? false);
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _isDeclarationAccepted = !_isDeclarationAccepted);
              },
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'घोषणा पत्र (Declaration) *',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textHeading,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'मैं प्रमाणित करता/करती हूँ कि मेरे द्वारा दिए गए सभी विवरण व दस्तावेज़ पूर्णतः सत्य और सही हैं। किसी भी गलत जानकारी पाए जाने पर मेरी सदस्यता निरस्त की जा सकती है।',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSubheading,
                      height: 1.4,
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

  Widget _buildSubmitButton() {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40FF6A00),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _register,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'रजिस्टर करें (Register)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                ],
              ),
      ),
    );
  }
}

class _BottomWavesBar extends StatelessWidget {
  const _BottomWavesBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      width: double.infinity,
      child: CustomPaint(
        painter: _WavePainter(),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bluePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF1D4ED8), Color(0xFF3B82F6)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Rect.fromLTWH(0, 0, size.width * 0.55, size.height));

    final bluePath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.2)
      ..quadraticBezierTo(size.width * 0.18, 0, size.width * 0.38, size.height * 0.55)
      ..quadraticBezierTo(size.width * 0.48, size.height * 0.9, size.width * 0.6, size.height)
      ..close();
    canvas.drawPath(bluePath, bluePaint);

    final orangePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFF7A00), Color(0xFFFF5200)],
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
      ).createShader(Rect.fromLTWH(size.width * 0.4, 0, size.width * 0.6, size.height));

    final orangePath = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width, size.height * 0.15)
      ..quadraticBezierTo(size.width * 0.8, 0, size.width * 0.55, size.height * 0.6)
      ..quadraticBezierTo(size.width * 0.45, size.height * 0.95, size.width * 0.38, size.height)
      ..close();
    canvas.drawPath(orangePath, orangePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
