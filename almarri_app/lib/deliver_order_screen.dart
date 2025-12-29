import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb
import 'services/database_helper.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class DeliverOrderScreen extends StatefulWidget {
  const DeliverOrderScreen({super.key});

  @override
  State<DeliverOrderScreen> createState() => _DeliverOrderScreenState();
}

class _DeliverOrderScreenState extends State<DeliverOrderScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _paymentController = TextEditingController();
  
  // State
  bool _isLoading = false;
  List<dynamic> _searchResults = [];
  Map<String, dynamic>? _selectedOrder;
  File? _idImage;
  final ImagePicker _picker = ImagePicker();

  // Colors
  final Color _colorPrimary = const Color(0xFF1e293b);
  final Color _colorGreen = const Color(0xFF10b981);

  // API Helpers
  String get _baseUrl {
    final String serverIP = kIsWeb ? "127.0.0.1" : "192.168.1.165";
    return "http://$serverIP:8000";
  }

  Future<void> _searchOrder() async {
    if (_searchController.text.isEmpty) return;
    setState(() => _isLoading = true);
    
    // Check Connectivity
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
        // Offline Search
        final db = DatabaseHelper();
        final localOrders = await db.getOrders();
        final query = _searchController.text.toLowerCase();
        
        final results = localOrders.where((order) {
           return (order['order_number']?.toString().contains(query) ?? false) ||
                  (order['sender_phone']?.toString().contains(query) ?? false);
        }).toList();
        
        setState(() {
          _searchResults = results;
          _selectedOrder = null;
          _isLoading = false;
        });
        return;
    }

    try {
      final response = await http.get(Uri.parse('$_baseUrl/api/search-orders/?q=${_searchController.text}'));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        setState(() {
          _searchResults = data['results'];
          _selectedOrder = null; // Reset selection
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchOrderDetails(int id) async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse('$_baseUrl/api/get-order-details/?id=$id'));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        setState(() {
          _selectedOrder = data;
          _searchResults = []; // Clear list to show details
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _submitDelivery() async {
    if (_selectedOrder == null) return;
    
    setState(() => _isLoading = true);

    // 1. Prepare Data
    final formData = {
      'order_id': _selectedOrder!['id'],
      'new_payment': _paymentController.text,
      'image_path': _idImage?.path
    };

    // 2. Check Connectivity
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
        // --- OFFLINE MODE ---
        try {
           final db = DatabaseHelper();
           
           // Queue for Sync
           await db.queueAction('DELIVER_ORDER', jsonEncode(formData));

           // Locally Visual Update (Optional - Update status in local DB if it exists)
           // We'll update the 'status' column locally for this ID if it exists
           // Note: _selectedOrder might come from search API, so it might not be in cache if cache is old.
           // However, if we searched online, we are likely online. 
           // If we searched offline, we used cache.
           
           if (mounted) {
             ScaffoldMessenger.of(context).showSnackBar(
               const SnackBar(content: Text('✅ لا يوجد إنترنت. تم حفظ التسليم وسيرفع لاحقاً.'), backgroundColor: Colors.orange)
             );
           }
           
           setState(() {
             _selectedOrder = null;
             _searchController.clear();
             _paymentController.clear();
             _idImage = null;
             // Clear search results to force refresh
             _searchResults = [];
           });

        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ محلي: $e')));
        } finally {
           setState(() => _isLoading = false);
        }
        return;
    }

    // --- ONLINE MODE (Existing) ---
    try {
      var request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/orders/deliver/'));
      request.fields['order_id'] = _selectedOrder!['id'].toString();
      if (_paymentController.text.isNotEmpty) {
        request.fields['new_payment'] = _paymentController.text;
      }
      
      if (_idImage != null) {
         if (!kIsWeb) {
            request.files.add(await http.MultipartFile.fromPath('receiver_id_image', _idImage!.path));
         }
      }

      var streamResponse = await request.send();
      var response = await http.Response.fromStream(streamResponse);

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم تسليم الشحنة بنجاح'), backgroundColor: Colors.green));
        setState(() {
          _selectedOrder = null;
          _searchController.clear();
          _paymentController.clear();
          _idImage = null;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('فشل التسليم: ${response.body}'), backgroundColor: Colors.red));
      }
    } catch (e) {
       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
    if (photo != null) {
      if (kIsWeb) {
         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('⚠️ رفع الصور غير مدعوم بالكامل في الويب')));
      } else {
        setState(() {
          _idImage = File(photo.path);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('تسليم الشحنات', style: GoogleFonts.tajawal(color: Colors.white)),
        backgroundColor: _colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Search Bar
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'بحث عن شحنة (رقم، هاتف...)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _searchOrder),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onSubmitted: (_) => _searchOrder(),
            ),
             const SizedBox(height: 20),
             
             if (_isLoading) const LinearProgressIndicator(),
             
             // Search Results List
             if (_selectedOrder == null && _searchResults.isNotEmpty)
               Expanded(
                 child: ListView.builder(
                   itemCount: _searchResults.length,
                   itemBuilder: (context, index) {
                     var item = _searchResults[index];
                     return Card(
                       child: ListTile(
                         title: Text('#${item['order_number']} - ${item['sender_name']}', style: GoogleFonts.tajawal(fontWeight: FontWeight.bold)),
                         subtitle: Text(item['status_display'], style: GoogleFonts.tajawal(color: Colors.grey)),
                         trailing: ElevatedButton(
                           onPressed: () => _fetchOrderDetails(item['id']),
                           child: const Text('اختيار'),
                         ),
                       ),
                     );
                   },
                 ),
               ),

             // Selected Order Details & Action
             if (_selectedOrder != null) 
               Expanded(
                 child: SingleChildScrollView(
                   child: Column(
                     children: [
                       _buildInfoCard(),
                       const SizedBox(height: 20),
                       _buildActionCard(),
                     ],
                   ),
                 ),
               )
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.grey.shade300)),
      child: Column(
        children: [
          Text('#${_selectedOrder!['order_number']}', style: GoogleFonts.tajawal(fontSize: 24, fontWeight: FontWeight.bold)),
          const Divider(),
          _infoRow('المستلم', _selectedOrder!['receiver_name']),
          _infoRow('الهاتف', _selectedOrder!['receiver_phone']),
          _infoRow('المدينة', _selectedOrder!['destination_city']),
          const SizedBox(height: 10),
          Container(
             padding: const EdgeInsets.all(10),
             color: Colors.red.shade50,
             child: Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Text('المبلغ المتبقي', style: GoogleFonts.tajawal(fontWeight: FontWeight.bold, color: Colors.red)),
                 Text(
                   '${(double.parse(_selectedOrder!['total_amount']) - double.parse(_selectedOrder!['paid_amount'])).toStringAsFixed(2)} ريال', 
                   style: GoogleFonts.tajawal(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.red)
                 ),
               ],
             ),
          )
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.tajawal(color: Colors.grey)),
          Text(value, style: GoogleFonts.tajawal(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildActionCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _colorGreen, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('تأكيد الاستلام', style: GoogleFonts.tajawal(fontSize: 18, fontWeight: FontWeight.bold, color: _colorGreen), textAlign: TextAlign.center),
          const SizedBox(height: 15),
          TextField(
            controller: _paymentController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'المبلغ المحصل الآن',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              prefixIcon: const Icon(Icons.money),
            ),
          ),
          const SizedBox(height: 15),
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   const Icon(Icons.camera_alt, color: Colors.grey),
                   const SizedBox(width: 10),
                   Text(_idImage != null ? 'تم التقاط الصورة' : 'التقاط صورة الهوية', style: GoogleFonts.tajawal()),
                   if (_idImage != null) const Icon(Icons.check, color: Colors.green),
                ],
              ),
            ),
          ),
           const SizedBox(height: 20),
           ElevatedButton(
             onPressed: _submitDelivery,
             style: ElevatedButton.styleFrom(backgroundColor: _colorGreen, padding: const EdgeInsets.symmetric(vertical: 15)),
             child: Text('إتمام التسليم', style: GoogleFonts.tajawal(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
           )
        ],
      ),
    );
  }
}
