import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}


class _ManageUsersScreenState extends State<ManageUsersScreen> {
  bool _isLoading = false;
  List<dynamic> _users = [];
  final Color _colorPrimary = const Color(0xFF1e293b);

  String get _baseUrl {
    final String serverIP = kIsWeb ? "127.0.0.1" : "192.168.1.165";
    return "http://$serverIP:8000";
  }

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    
    // Offline Check
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('⚠️ إدارة المستخدمين تتطلب اتصالاً بالإنترنت')));
        setState(() => _isLoading = false);
        return;
    }

    try {
      final response = await http.get(Uri.parse('$_baseUrl/api/orders/users-api/list/'));
      if (response.statusCode == 200) {
        setState(() {
          _users = json.decode(utf8.decode(response.bodyBytes));
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteUser(int id) async {
    bool confirm = await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذا المستخدم؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف', style: TextStyle(color: Colors.red))),
        ],
      )
    ) ?? false;

    if (!confirm) return;

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/orders/users-api/delete/'),
        body: {'user_id': id.toString()}
      );
      if (response.statusCode == 200) {
        _fetchUsers();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحذف بنجاح'), backgroundColor: Colors.green));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
    }
  }

  void _showUserDialog({Map<String, dynamic>? user}) {
    final nameCtrl = TextEditingController(text: user?['username']);
    final emailCtrl = TextEditingController(text: user?['email']);
    final passCtrl = TextEditingController();
    String role = user?['is_superuser'] == true ? 'admin' : (user?['is_staff'] == true ? 'auditor' : 'employee');

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(user == null ? 'إضافة مستخدم' : 'تعديل مستخدم', style: GoogleFonts.tajawal(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
                   TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                   TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'كلمة المرور (اتركه فارغاً للإبقاء)')),
                   const SizedBox(height: 10),
                   DropdownButton<String>(
                     value: role,
                     isExpanded: true,
                     items: const [
                       DropdownMenuItem(value: 'employee', child: Text('موظف عادي')),
                       DropdownMenuItem(value: 'auditor', child: Text('مدقق حسابات')),
                       DropdownMenuItem(value: 'admin', child: Text('مدير نظام')),
                     ],
                     onChanged: (v) => setDialogState(() => role = v!),
                   )
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  try {
                    final response = await http.post(
                      Uri.parse('$_baseUrl/api/orders/users-api/manage/'),
                      body: {
                        'user_id': user?['id']?.toString() ?? '',
                        'username': nameCtrl.text,
                        'email': emailCtrl.text,
                        'password': passCtrl.text,
                        'role': role
                      }
                    );
                    if (response.statusCode == 200) {
                       _fetchUsers();
                       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ بنجاح'), backgroundColor: Colors.green));
                    } else {
                       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حدث خطأ أثناء الحفظ'), backgroundColor: Colors.red));
                    }
                  } catch (e) {
                     ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
                  }
                },
                child: const Text('حفظ'),
              )
            ],
          );
        }
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('إدارة المستخدمين', style: GoogleFonts.tajawal(color: Colors.white)),
        backgroundColor: _colorPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: _colorPrimary,
        onPressed: () => _showUserDialog(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator()) 
        : ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: _users.length,
            itemBuilder: (context, index) {
              final user = _users[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text(user['username'][0].toUpperCase())),
                  title: Text(user['username'], style: GoogleFonts.tajawal(fontWeight: FontWeight.bold)),
                  subtitle: Text(user['is_superuser'] ? 'مدير نظام' : (user['is_staff'] ? 'مدقق' : 'موظف')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showUserDialog(user: user)),
                      IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteUser(user['id'])),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}
