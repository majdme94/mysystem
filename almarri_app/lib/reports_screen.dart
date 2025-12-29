import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}


class _ReportsScreenState extends State<ReportsScreen> {
  // Filters
  DateTime? _startDate;
  DateTime? _endDate;
  String? _selectedCity;
  
  // Data
  bool _isLoading = false;
  Map<String, dynamic>? _stats;
  List<dynamic> _orders = [];

  final Color _colorPrimary = const Color(0xFF1e293b);

  // Cities List (Hardcoded for now matching Django models usually, or we can fetch)
  final List<String> _cities = [
    "الكل", "صنعاء", "عدن", "تعز", "الحديدة", "إب", "المكلا", "ذمار", "مأرب", "سيئون", "الغيضة", "سقطرى"
  ];

  String get _baseUrl {
    final String serverIP = kIsWeb ? "127.0.0.1" : "192.168.1.165";
    return "http://$serverIP:8000";
  }

  Future<void> _fetchReport() async {
    setState(() => _isLoading = true);
    
    // Offline Check
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('⚠️ لا يمكن عرض التقارير بدون اتصال')));
        setState(() => _isLoading = false);
        return;
    }

    try {
      String url = '$_baseUrl/api/orders/reports-api/?';
      if (_startDate != null) {
        url += 'start_date=${_startDate!.toIso8601String().substring(0, 10)}&';
      }
      if (_endDate != null) {
        url += 'end_date=${_endDate!.toIso8601String().substring(0, 10)}&';
      }
      if (_selectedCity != null && _selectedCity != "الكل") {
        url += 'city=$_selectedCity';
      }

      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        setState(() {
          _stats = data['stats'];
          _orders = data['orders'];
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  Future<void> _selectDate(bool isStart) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isStart) _startDate = picked; else _endDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('التقارير المالية', style: GoogleFonts.tajawal(color: Colors.white)),
        backgroundColor: _colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Filter Section
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(_startDate == null ? 'من تاريخ' : _startDate!.toIso8601String().substring(0, 10)),
                        onPressed: () => _selectDate(true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(_endDate == null ? 'إلى تاريخ' : _endDate!.toIso8601String().substring(0, 10)),
                        onPressed: () => _selectDate(false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'المدينة', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
                  value: _selectedCity,
                  items: _cities.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) => setState(() => _selectedCity = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.amber.shade700, foregroundColor: Colors.white),
                    icon: const Icon(Icons.filter_list),
                    label: Text('عرض التقرير', style: GoogleFonts.tajawal(fontWeight: FontWeight.bold)),
                    onPressed: _fetchReport,
                  ),
                )
              ],
            ),
          ),
          
          if (_isLoading) const LinearProgressIndicator(),

          // Stats Cards
          if (_stats != null)
            Container(
              padding: const EdgeInsets.all(10),
              color: Colors.grey.shade100,
              child: Row(
                children: [
                   Expanded(child: _statCard('العدد', '${_stats!['total_count']}', Colors.blue)),
                   Expanded(child: _statCard('الإجمالي', '${_stats!['total_amount']}', Colors.purple)),
                   Expanded(child: _statCard('المدفوع', '${_stats!['total_paid']}', Colors.green)),
                   Expanded(child: _statCard('المتبقي', '${_stats!['total_remaining']}', Colors.red)),
                ],
              ),
            ),
          
          // List
          Expanded(
            child: _orders.isEmpty 
             ? Center(child: Text('لا توجد بيانات', style: GoogleFonts.tajawal(color: Colors.grey)))
             : ListView.builder(
                 itemCount: _orders.length,
                 itemBuilder: (context, index) {
                   final o = _orders[index];
                   return Card(
                     margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                     child: ListTile(
                       title: Text('#${o['order_number']} - ${o['destination_city']}', style: GoogleFonts.tajawal(fontWeight: FontWeight.bold)),
                       subtitle: Text('${o['created_at'].toString().substring(0, 10)} | ${o['status_display'] ?? o['status']}'),
                       trailing: Column(
                         mainAxisAlignment: MainAxisAlignment.center,
                         crossAxisAlignment: CrossAxisAlignment.end,
                         children: [
                           Text('${o['total_amount']} ريال', style: GoogleFonts.tajawal(fontWeight: FontWeight.bold, fontSize: 12)),
                           Text('المتبقي: ${(double.parse(o['total_amount']) - double.parse(o['paid_amount'])).toStringAsFixed(0)}', style: GoogleFonts.tajawal(color: Colors.red, fontSize: 10)),
                         ],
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

  Widget _statCard(String label, String value, Color color) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            Text(label, style: GoogleFonts.tajawal(fontSize: 10, color: Colors.grey.shade600)),
            Text(value, style: GoogleFonts.tajawal(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}
