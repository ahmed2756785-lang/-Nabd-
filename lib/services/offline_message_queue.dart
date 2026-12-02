import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Persistent, user-scoped outbox. Idempotent IDs make retry safe after timeouts.
class OfflineMessageQueue {
  OfflineMessageQueue(this.userId, this.client);
  final String userId;
  final SupabaseClient client;
  String get _key => 'nabd_outbox_$userId';
  final _uuid = const Uuid();

  Future<List<Map<String,dynamic>>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); }
    catch (_) { await prefs.remove(_key); return []; }
  }

  Future<void> enqueue({required String conversationId, required String body}) async {
    final items = await read();
    if (items.any((e)=>e['body']==body && e['conversation_id']==conversationId)) return;
    items.add({'client_message_id':_uuid.v4(),'conversation_id':conversationId,
      'message_type':'text','body':body,'queued_at':DateTime.now().toUtc().toIso8601String()});
    await _write(items);
  }

  Future<int> flush() async {
    var sent = 0;
    final items = await read();
    for (final item in items) {
      try {
        await client.from('messages').upsert({
          'conversation_id':item['conversation_id'],
          'sender_id':userId,
          'message_type':'text',
          'body':item['body'],
          'client_message_id':item['client_message_id'],
        }, onConflict:'sender_id,client_message_id');
        items.remove(item);
        sent++;
        await _write(items);
      } catch (_) { break; }
    }
    return sent;
  }

  Future<void> _write(List<Map<String,dynamic>> items) async {
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString(_key,jsonEncode(items));
  }
}
