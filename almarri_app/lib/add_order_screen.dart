import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img_pkg;
import 'services/database_helper.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AddOrderScreen extends StatefulWidget {
  const AddOrderScreen({super.key});

  @override
  State<AddOrderScreen> createState() => _AddOrderScreenState();
}

class _AddOrderScreenState extends State<AddOrderScreen> {
  // Controllers
  final _senderName = TextEditingController();
  final _senderPhone = TextEditingController();
  final _receiverName = TextEditingController();
  final _receiverPhone = TextEditingController();
  final _city = TextEditingController();
  final _branch = TextEditingController();
  final _packagesCount = TextEditingController(text: '1');
  final _description = TextEditingController();
  final _totalAmount = TextEditingController();
  final _paidAmount = TextEditingController();
  final _remainingController = TextEditingController(text: '0.00 ريال');

  String _status = 'RECEIVED';
  File? _senderIdImage;
  File? _shipmentImage;
  Uint8List? _senderIdBytes;
  Uint8List? _shipmentBytes;
  bool _isLoading = false;
  List<String> _cities = [];
  String? _selectedCity;

  // Colors from CSS
  final Color _colorPrimary = const Color(0xFF1e293b);
  final Color _colorSecondary = const Color(0xFF3b82f6);
  final Color _colorGold = const Color(0xFFFFD700);
  final Color _colorBg = const Color(0xFFf1f5f9);

  final ImagePicker _picker = ImagePicker();

  // Compress native file to bytes using flutter_image_compress
  Future<Uint8List?> _compressFileToBytes(String path,
      {int quality = 85, int minWidth = 800}) async {
    try {
      final result = await FlutterImageCompress.compressWithFile(
        path,
        quality: quality,
        minWidth: minWidth,
      );
      return result != null ? Uint8List.fromList(result) : null;
    } catch (e) {
      print('❌ compressFileToBytes error: $e');
      return null;
    }
  }

  // Compress raw bytes (web) using the pure-Dart image package
  Uint8List _compressBytesWeb(Uint8List input,
      {int quality = 85, int maxWidth = 1200}) {
    try {
      final img = img_pkg.decodeImage(input);
      if (img == null) return input;
      final resized = img.width > maxWidth
          ? img_pkg.copyResize(img, width: maxWidth)
          : img;
      final jpg = img_pkg.encodeJpg(resized, quality: quality);
      return Uint8List.fromList(jpg);
    } catch (e) {
      print('❌ compressBytesWeb error: $e');
      return input;
    }
  }

  @override
  void initState() {
    super.initState();
    _totalAmount.addListener(_calculateRemaining);
    _paidAmount.addListener(_calculateRemaining);
    _fetchCities();
  }

  @override
  void dispose() {
    _totalAmount.dispose();
    _paidAmount.dispose();
    _senderName.dispose();
    _senderPhone.dispose();
    _receiverName.dispose();
    _receiverPhone.dispose();
    _city.dispose();
    _branch.dispose();
    _packagesCount.dispose();
    _description.dispose();
    _remainingController.dispose();
    super.dispose();
  }

  void _calculateRemaining() {
    double total = double.tryParse(_totalAmount.text) ?? 0.0;
    double paid = double.tryParse(_paidAmount.text) ?? 0.0;
    double rem = total - paid;
    setState(() {
      _remainingController.text = '${rem.toStringAsFixed(2)} ريال';
    });
  }

  Future<void> _pickImage(bool isSenderId) async {
    final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
    if (photo != null) {
      // Logic for Web Support: Web doesn't support File(path)
      if (kIsWeb) {
        try {
          final bytes = await photo.readAsBytes();
          setState(() {
            if (isSenderId) {
              _senderIdBytes = bytes;
            } else {
              _shipmentBytes = bytes;
            }
          });
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('⚠️ خطأ بقراءة الصورة على الويب: $e')),
          );
        }
      } else {
        setState(() {
          if (isSenderId) {
            _senderIdImage = File(photo.path);
          } else {
            _shipmentImage = File(photo.path);
          }
        });
      }
    }
  }

  Future<void> _submitOrder() async {
    setState(() => _isLoading = true);

    // 1. Prepare Data
    final destinationCity = _selectedCity ?? _city.text;
    final formData = {
      'sender_name': _senderName.text,
      'sender_phone': _senderPhone.text,
      'receiver_name': _receiverName.text,
      'receiver_phone': _receiverPhone.text,
      'destination_city': destinationCity,
      'source_branch': _branch.text,
      'packages_count': _packagesCount.text,
      'content_description': _description.text,
      'status': _status,
      'total_amount': _totalAmount.text,
      'paid_amount': _paidAmount.text,
      'sender_id_image_path': _senderIdImage?.path,
      'shipment_image_path': _shipmentImage?.path,
      // When on web we include base64 payload to allow sync later
      'sender_id_image_base64': _senderIdBytes != null
          ? base64Encode(_senderIdBytes!)
          : null,
      'shipment_image_base64': _shipmentBytes != null
          ? base64Encode(_shipmentBytes!)
          : null,
    };

    // 2. Check Connectivity
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      // --- OFFLINE MODE ---
      try {
        final db = DatabaseHelper();

        // Insert into Local DB for immediate UI feedback
        await db.insertOrder({
          'order_number':
              'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}', // Temp Number
          'sender_name': _senderName.text,
          'sender_phone': _senderPhone.text,
          'status': _status,
          'total_amount': double.tryParse(_totalAmount.text) ?? 0.0,
          'paid_amount': double.tryParse(_paidAmount.text) ?? 0.0,
          'destination_city': destinationCity,
          'is_synced': 0,
        });

        // Queue for Sync
        await db.queueAction('CREATE_ORDER', jsonEncode(formData));

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                '✅ لا يوجد إنترنت. تم الحفظ محلياً وستتم المزامنة لاحقاً.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('❌ خطأ في الحفظ المحلي: $e')));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
      return;
    }

    // --- ONLINE MODE (Existing Logic) ---

    // Detect platform for correct URL
    // Detect platform for correct URL
    String serverIP = kIsWeb ? "127.0.0.1" : "192.168.1.165";
    String url = 'http://$serverIP:8000/orders/api/create/';

    try {
      var request = http.MultipartRequest('POST', Uri.parse(url));

      // Fields
      request.fields['sender_name'] = _senderName.text;
      request.fields['sender_phone'] = _senderPhone.text;
      request.fields['receiver_name'] = _receiverName.text;
      request.fields['receiver_phone'] = _receiverPhone.text;
      request.fields['destination_city'] = destinationCity;
      request.fields['source_branch'] = _branch.text;
      request.fields['packages_count'] = _packagesCount.text;
      request.fields['content_description'] = _description.text;
      request.fields['status'] = _status;
      request.fields['total_amount'] = _totalAmount.text;
      request.fields['paid_amount'] = _paidAmount.text;

      // Files
      if (kIsWeb) {
        if (_senderIdBytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'sender_id_image',
              _senderIdBytes!,
              filename: 'sender_id.jpg',
            ),
          );
        }
        if (_shipmentBytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'shipment_image',
              _shipmentBytes!,
              filename: 'shipment.jpg',
            ),
          );
        }
      } else {
        if (_senderIdImage != null) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'sender_id_image',
              _senderIdImage!.path,
            ),
          );
        }
        if (_shipmentImage != null) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'shipment_image',
              _shipmentImage!.path,
            ),
          );
        }
      }

      var streamResponse = await request.send();
      var response = await http.Response.fromStream(streamResponse);

      if (response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ تم تسجيل الشحنة بنجاح'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('فشل التسجيل: ${response.body}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchCities() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getStringList('cached_cities');
      if (cached != null && cached.isNotEmpty) {
        print('[AddOrder] loaded cached cities (${cached.length})');
        if (mounted) setState(() => _cities = cached);
      } else {
        print('[AddOrder] no cached cities');
      }

      String serverIP = kIsWeb ? "127.0.0.1" : "192.168.1.165";
      final url = Uri.parse(
        'http://$serverIP:8000/api/orders/users-api/cities/',
      );
      print('[AddOrder] fetching cities from $url');
      final resp = await http.get(url).timeout(const Duration(seconds: 6));
      print('[AddOrder] cities HTTP status: ${resp.statusCode}');
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map && data['cities'] != null) {
          final List<dynamic> raw = data['cities'];
          final list = raw.map((e) => e.toString()).toList();
          print('[AddOrder] fetched ${list.length} cities');
          if (mounted)
            setState(() {
              _cities = list;
            });
          await prefs.setStringList('cached_cities', list);
        } else {
          print('[AddOrder] unexpected JSON shape: ${resp.body}');
        }
      } else {
        print('[AddOrder] non-200 response: ${resp.body}');
      }
    } catch (e) {
      // ignore network errors silently; keep inline entry available
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _colorBg,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeader(),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildSenderSection(),
                    const SizedBox(height: 16),
                    _buildReceiverSection(),
                    const SizedBox(height: 16),
                    _buildShipmentSection(),
                    const SizedBox(height: 20),
                    _buildFinancialSection(),
                    const SizedBox(height: 30),
                    _buildSubmitButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF0f172a), _colorPrimary],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تسجيل شحنة جديدة',
                style: GoogleFonts.tajawal(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'أدخل بيانات الشحنة بدقة',
                style: GoogleFonts.tajawal(fontSize: 14, color: Colors.white70),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.inventory_2_outlined,
              color: _colorGold,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSenderSection() {
    return _SectionCard(
      title: 'بيانات المرسل',
      icon: Icons.person_pin,
      color: _colorSecondary,
      children: [
        _CustomTextField(
          label: 'رقم الهاتف',
          controller: _senderPhone,
          icon: Icons.phone,
          type: TextInputType.phone,
        ),
        const SizedBox(height: 10),
        _CustomTextField(
          label: 'اسم المرسل',
          controller: _senderName,
          icon: Icons.person,
        ),
        const SizedBox(height: 10),
        _ImagePickerBox(
          label: 'صورة الهوية',
          imageFile: _senderIdImage,
          onTap: () => _pickImage(true),
        ),
      ],
    );
  }

  Widget _buildReceiverSection() {
    return _SectionCard(
      title: 'المستلم والوجهة',
      icon: Icons.local_shipping,
      color: _colorSecondary,
      children: [
        _CustomTextField(
          label: 'رقم هاتف المستلم',
          controller: _receiverPhone,
          icon: Icons.phone_android,
          type: TextInputType.phone,
        ),
        const SizedBox(height: 10),
        _CustomTextField(
          label: 'اسم المستلم',
          controller: _receiverName,
          icon: Icons.person_outline,
        ),
        const SizedBox(height: 10),
        const SizedBox(height: 10),
        // City selector: use autocomplete when cities loaded, otherwise fallback to text input
        _cities.isNotEmpty
            ? Autocomplete<String>(
                optionsBuilder: (TextEditingValue textEditingValue) {
                  if (textEditingValue.text == '') {
                    // show all when empty to allow quick pick
                    return _cities;
                  }
                  return _cities.where((String option) {
                    return option.toLowerCase().contains(
                      textEditingValue.text.toLowerCase(),
                    );
                  });
                },
                initialValue: TextEditingValue(
                  text: _selectedCity ?? _city.text ?? '',
                ),
                onSelected: (String selection) {
                  setState(() {
                    _selectedCity = selection;
                    _city.text = selection;
                  });
                },
                fieldViewBuilder:
                    (
                      context,
                      textEditingController,
                      focusNode,
                      onFieldSubmitted,
                    ) {
                      // keep controller binding with existing _city controller
                      textEditingController.text = _city.text;
                      textEditingController
                          .selection = TextSelection.fromPosition(
                        TextPosition(offset: textEditingController.text.length),
                      );
                      textEditingController.addListener(() {
                        _city.text = textEditingController.text;
                      });
                      return TextField(
                        controller: textEditingController,
                        focusNode: focusNode,
                        decoration: InputDecoration(
                          labelText: 'مدينة الوصول',
                          prefixIcon: const Icon(Icons.location_city),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFf8fafc),
                        ),
                      );
                    },
              )
            : _CustomTextField(
                label: 'مدينة الوصول',
                controller: _city,
                icon: Icons.location_city,
              ),
      ],
    );
  }

  Widget _buildShipmentSection() {
    return _SectionCard(
      title: 'تفاصيل الشحنة',
      icon: Icons.assignment,
      color: _colorSecondary,
      children: [
        Row(
          children: [
            Expanded(
              child: _CustomTextField(
                label: 'الفرع',
                controller: _branch,
                icon: Icons.store,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CustomTextField(
                label: 'عدد القطع',
                controller: _packagesCount,
                icon: Icons.layers,
                type: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _status,
          decoration: InputDecoration(
            labelText: 'حالة الشحنة',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Colors.amber.shade50,
          ),
          items: const [
            DropdownMenuItem(value: 'RECEIVED', child: Text('📦 تم الاستلام')),
            DropdownMenuItem(value: 'DELIVERED', child: Text('✅ تم التسليم')),
            DropdownMenuItem(value: 'CANCELLED', child: Text('🚫 ملغي')),
          ],
          onChanged: (v) => setState(() => _status = v!),
        ),
        const SizedBox(height: 10),
        _ImagePickerBox(
          label: 'صورة الشحنة',
          imageFile: _shipmentImage,
          onTap: () => _pickImage(false),
        ),
        const SizedBox(height: 10),
        _CustomTextField(
          label: 'وصف المحتويات والملاحظات',
          controller: _description,
          icon: Icons.note,
          maxLines: 3,
        ),
      ],
    );
  }

  Widget _buildFinancialSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_colorPrimary, const Color(0xFF334155)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.attach_money, color: Colors.white, size: 28),
              const SizedBox(width: 10),
              Text(
                'التفاصيل المالية',
                style: GoogleFonts.tajawal(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white24, height: 30),
          Row(
            children: [
              Expanded(
                child: _FinancialInput(
                  label: 'الإجمالي',
                  controller: _totalAmount,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: _FinancialInput(
                  label: 'المدفوع',
                  controller: _paidAmount,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              children: [
                Text(
                  'المبلغ المتبقي للتحصيل',
                  style: GoogleFonts.tajawal(color: Colors.white70),
                ),
                const SizedBox(height: 5),
                TextField(
                  controller: _remainingController,
                  textAlign: TextAlign.center,
                  readOnly: true,
                  style: GoogleFonts.tajawal(
                    color: _colorGold,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                  decoration: const InputDecoration.collapsed(hintText: ''),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [_colorGold, Colors.amber.shade600]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _colorGold.withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: MaterialButton(
        onPressed: _submitOrder,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.save_as, color: Color(0xFF1e293b)),
            const SizedBox(width: 10),
            Text(
              'حفظ البيانات وإصدار الفاتورة',
              style: GoogleFonts.tajawal(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1e293b),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: GoogleFonts.tajawal(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1e293b),
                ),
              ),
            ],
          ),
          const Divider(height: 30),
          ...children,
        ],
      ),
    );
  }
}

class _CustomTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final TextInputType type;
  final int maxLines;

  const _CustomTextField({
    required this.label,
    required this.controller,
    required this.icon,
    this.type = TextInputType.text,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: type,
      maxLines: maxLines,
      style: GoogleFonts.tajawal(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.grey),
        filled: true,
        fillColor: const Color(0xFFf8fafc),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFe2e8f0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFe2e8f0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF3b82f6), width: 2),
        ),
      ),
    );
  }
}

class _FinancialInput extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _FinancialInput({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.tajawal(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: GoogleFonts.tajawal(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white.withOpacity(0.1),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

class _ImagePickerBox extends StatelessWidget {
  final String label;
  final File? imageFile;
  final VoidCallback onTap;

  const _ImagePickerBox({
    required this.label,
    required this.imageFile,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.tajawal(
            color: Colors.grey.shade600,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFf8fafc),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFcbd5e1),
                style: BorderStyle.solid,
              ), // Dashed border needs external package or custom painter, solid is fine for now
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1e293b),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Text(
                    imageFile != null
                        ? 'تم التقاط الصورة'
                        : 'اضغط لالتقاط صورة',
                    style: GoogleFonts.tajawal(
                      color: imageFile != null ? Colors.green : Colors.grey,
                    ),
                  ),
                ),
                if (imageFile != null)
                  const Icon(Icons.check_circle, color: Colors.green),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
