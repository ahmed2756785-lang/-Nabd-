import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class OfflineMessageQueue {
  OfflineMessageQueue(this.userId);
  final String userId;
  String get _key => 'nabd_outbox_$userId';
  final _uuid = const Uuid();
  Future<List<Map<String, dynamic>>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).map((e) => Map<String,dynamic>.from(e as Map)).toList(); }
    catch (_) { await prefs.remove(_key); return []; }
  }
  Future<Map<String,dynamic>> enqueue({required String conversationId, required String type, String? body, String? mediaPath, String? mimeType, int? sizeBytes}) async {
    final item = <String,dynamic>{'client_message_id':_uuid.v4(),'conversation_id':conversationId,'message_type':type,'body':body,'media_path':mediaPath,'media_mime_type':mimeType,'media_size_bytes':sizeBytes,'queued_at':DateTime.now().toUtc().toIso8601String()};
    final items = await read()..add(item); await _write(items); return item;
  }
  Future<void> remove(String id) async { final items = await read()..removeWhere((e)=>e['client_message_id']==id); await _write(items); }
  Future<void> _write(List<Map<String,dynamic>> items) async { final prefs=await SharedPreferences.getInstance(); await prefs.setString(_key,jsonEncode(items)); }
}
