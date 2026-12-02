import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../calls/call_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId, required this.title});
  final String conversationId;
  final String title;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _uuid = const Uuid();
  final List<Map<String, dynamic>> _messages = [];
  RealtimeChannel? _channel;
  bool _sending = false;
  SupabaseClient get _client => Supabase.instance.client;
  String get _me => _client.auth.currentUser!.id;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _client.channel('chat:${widget.conversationId}')
      ..onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public',
        table: 'messages',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq,
          column: 'conversation_id', value: widget.conversationId),
        callback: (payload) {
          final row = Map<String, dynamic>.from(payload.newRecord);
          if (row['sender_id'] == _me) return;
          if (mounted) setState(() => _messages.add(row));
        })
      ..subscribe();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'nabd_messages_${widget.conversationId}';
    final cached = prefs.getString(cacheKey);
    if (cached != null && mounted) {
      try {
        final decoded = (jsonDecode(cached) as List)
            .cast<Map<String, dynamic>>();
        setState(() { _messages..clear()..addAll(decoded); });
        _toBottom();
      } catch (_) {
        await prefs.remove(cacheKey);
      }
    }
    try {
      final rows = await _client.from('messages')
        .select('id, sender_id, message_type, body, created_at, client_message_id')
        .eq('conversation_id', widget.conversationId)
        .isFilter('deleted_for_everyone_at', null)
        .order('created_at');
      final messages = rows.cast<Map<String, dynamic>>();
      await prefs.setString(cacheKey, jsonEncode(messages));
      if (!mounted) return;
      setState(() { _messages..clear()..addAll(messages); });
      _markRead();
      _toBottom();
    } catch (_) {
      if (mounted && _messages.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا يوجد اتصال. ستظهر الرسائل المحفوظة محلياً إن توفرت.')),
        );
      }
    }
  }

  Future<void> _markRead() async {
    try {
      await _client.rpc('mark_conversation_read',
        params: {'p_conversation_id': widget.conversationId});
    } catch (_) {}
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    final id = _uuid.v4();
    final optimistic = <String, dynamic>{
      'id': id, 'sender_id': _me, 'message_type': 'text',
      'body': body, 'created_at': DateTime.now().toUtc().toIso8601String(),
      'local_status': 'sending',
    };
    setState(() { _sending = true; _messages.add(optimistic); });
    _text.clear();
    _toBottom();
    try {
      final saved = await _client.from('messages').insert({
        'conversation_id': widget.conversationId, 'sender_id': _me,
        'message_type': 'text', 'body': body, 'client_message_id': id,
      }).select().single();
      if (!mounted) return;
      setState(() {
        final index = _messages.indexWhere((m) => m['id'] == id);
        if (index >= 0) _messages[index] = saved;
      });
    } catch (_) {
      if (mounted) setState(() {
        final index = _messages.indexWhere((m) => m['id'] == id);
        if (index >= 0) _messages[index]['local_status'] = 'failed';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _retry(Map<String, dynamic> message) async {
    setState(() => message['local_status'] = 'sending');
    try {
      final saved = await _client.from('messages').insert({
        'conversation_id': widget.conversationId, 'sender_id': _me,
        'message_type': 'text', 'body': message['body'],
        'client_message_id': message['id'],
      }).select().single();
      if (mounted) setState(() {
        final i = _messages.indexOf(message);
        if (i >= 0) _messages[i] = saved;
      });
    } catch (_) {
      if (mounted) setState(() => message['local_status'] = 'failed');
    }
  }

  Future<void> _delete(Map<String, dynamic> message) async {
    await _client.from('messages').update({
      'deleted_for_everyone_at': DateTime.now().toUtc().toIso8601String(),
      'body': null,
    }).eq('id', message['id']).eq('sender_id', _me);
    if (mounted) setState(() => _messages.remove(message));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title), actions: [
      IconButton(tooltip: 'مكالمة صوتية', onPressed: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => CallScreen(conversationId: widget.conversationId))),
        icon: const Icon(Icons.call_outlined)),
      IconButton(tooltip: 'مكالمة مرئية', onPressed: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => CallScreen(conversationId: widget.conversationId, video: true))),
        icon: const Icon(Icons.videocam_outlined)),
    ]),
    body: Column(children: [
      Expanded(child: ListView.builder(controller: _scroll, padding: const EdgeInsets.all(12),
        itemCount: _messages.length, itemBuilder: (context, i) {
          final m = _messages[i];
          final mine = m['sender_id'] == _me;
          final status = m['local_status'] as String?;
          return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: GestureDetector(
              onLongPress: mine && status == null ? () => showModalBottomSheet<void>(
                context: context, builder: (context) => SafeArea(child: ListTile(
                  leading: const Icon(Icons.delete_outline), title: const Text('حذف لدى الطرفين'),
                  onTap: () { Navigator.pop(context); _delete(m); },
                ))) : null,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: mine ? const Color(0xFFD9F4EC) : Colors.white,
                  borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(m['body'] as String? ?? 'رسالة محذوفة'),
                  if (status == 'failed') TextButton(onPressed: () => _retry(m),
                    child: const Text('فشل الإرسال — إعادة المحاولة'))
                  else if (status == 'sending') const Icon(Icons.schedule, size: 13)
                  else if (mine) const Icon(Icons.done_all, size: 13),
                ]),
              ),
            ),
          );
        })),
      SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
        child: Row(children: [
          Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 5,
            decoration: const InputDecoration(hintText: 'اكتب رسالة...'))),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _sending ? null : _send, icon: const Icon(Icons.send_rounded)),
        ]))),
    ]),
  );
}
