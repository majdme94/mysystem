import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file/file.dart';
import 'package:http/http.dart' as http;
import '../services/database_helper.dart';
import 'package:flutter/foundation.dart';

class SyncService {
   static final SyncService _instance = SyncService._internal();
   factory SyncService() => _instance;
   SyncService._internal();

   final DatabaseHelper _db = DatabaseHelper();
   bool _isSyncing = false;

   // Change this to your Server IP
   final String _serverIP = kIsWeb ? "127.0.0.1" : "192.168.1.165";
   String get _baseUrl => "http://$_serverIP:8000";

   void startMonitoring() {
     Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
       // connectivity_plus returns a list now
       if (results.contains(ConnectivityResult.mobile) || 
           results.contains(ConnectivityResult.wifi) || 
           results.contains(ConnectivityResult.ethernet)) {
         syncPendingActions();
       }
     });
   }

   Future<void> syncPendingActions() async {
     if (_isSyncing) return;
     _isSyncing = true;

     print("🔄 Starting Sync...");
     final actions = await _db.getPendingActions();
     
     if (actions.isEmpty) {
        print("✅ No pending actions to sync.");
        _isSyncing = false;
        return;
     }

     for (var action in actions) {
       bool success = false;
       try {
         final payload = jsonDecode(action['payload']);
         
         if (action['action_type'] == 'CREATE_ORDER') {
           success = await _syncCreateOrder(payload);
         } else if (action['action_type'] == 'DELIVER_ORDER') {
           success = await _syncDeliverOrder(payload);
         }

         if (success) {
           await _db.removeAction(action['id']);
           print("✅ Action ${action['id']} synced successfully.");
         } else {
           print("❌ Action ${action['id']} failed to sync.");
         }
       } catch (e) {
         print("❌ Error processing action ${action['id']}: $e");
       }
     }

     _isSyncing = false;
   }

   Future<bool> _syncCreateOrder(Map<String, dynamic> data) async {
     try {
       var request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/orders/api/create/'));
       
       // Add all text fields
       data.forEach((key, value) {
         if (key != 'sender_id_image_path' && key != 'shipment_image_path' && value != null) {
           request.fields[key] = value.toString();
         }
       });

       // Add Files: support both path (native) and base64 bytes (web)
       if (data['sender_id_image_base64'] != null && data['sender_id_image_base64'].toString().isNotEmpty) {
         try {
           final bytes = base64Decode(data['sender_id_image_base64']);
           request.files.add(http.MultipartFile.fromBytes('sender_id_image', bytes, filename: 'sender_id.jpg'));
         } catch (e) {
           print('❌ Failed to decode sender image bytes: $e');
         }
       } else if (data['sender_id_image_path'] != null && data['sender_id_image_path'].toString().isNotEmpty) {
         request.files.add(await http.MultipartFile.fromPath('sender_id_image', data['sender_id_image_path']));
       }

       if (data['shipment_image_base64'] != null && data['shipment_image_base64'].toString().isNotEmpty) {
         try {
           final bytes = base64Decode(data['shipment_image_base64']);
           request.files.add(http.MultipartFile.fromBytes('shipment_image', bytes, filename: 'shipment.jpg'));
         } catch (e) {
           print('❌ Failed to decode shipment image bytes: $e');
         }
       } else if (data['shipment_image_path'] != null && data['shipment_image_path'].toString().isNotEmpty) {
         request.files.add(await http.MultipartFile.fromPath('shipment_image', data['shipment_image_path']));
       }

       final response = await request.send();
       return response.statusCode == 200 || response.statusCode == 201;
     } catch (e) {
       print("❌ Create Sync Error: $e");
       return false;
     }
   }

   Future<bool> _syncDeliverOrder(Map<String, dynamic> data) async {
      try {
        // Multipart request for image + data
        var request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/orders/deliver/'));
        request.fields['order_id'] = data['order_id'].toString();
        request.fields['new_payment'] = data['new_payment'].toString();
        
        // Note: Image path might not be valid if cache cleared, but we try.
        // If image storage is needed robustly, we'd save bytes to DB. 
        // For now MVP stores path.
        if (data['image_path'] != null && data['image_path'].toString().isNotEmpty) {
           // We need to handle file reading here, assuming path is valid.
           // If using 'file' package for mocking, or standard io.
           // Since we don't have dart:io available easily in this snippet without File File,
           // we assume standard usage.
           // Implementing basic http.MultipartFile.fromPath
           request.files.add(await http.MultipartFile.fromPath('receiver_id_image', data['image_path']));
        }

        final response = await request.send();
        return response.statusCode == 200;
      } catch (e) {
        return false;
      }
   }
}
