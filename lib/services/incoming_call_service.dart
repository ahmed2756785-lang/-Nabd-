import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Incoming-call event stream and safe state transitions for the callee.
/// A foreground app can subscribe and display an accept/reject screen.
class IncomingCallService {
  IncomingCallService(this.client, this.userId);
  final SupabaseClient client;
  final String userId;
  RealtimeChannel? _channel;
  final _controller = StreamController<Map<String,dynamic>>.broadcast();
  Stream<Map<String,dynamic>> get incomingCalls => _controller.stream;

  Future<void> start() async {
    _channel = client.channel('incoming-calls:$userId')
      ..onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public',
        table: 'calls',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq,
          column: 'callee_id', value: userId),
        callback: (payload) {
          final call = Map<String,dynamic>.from(payload.newRecord);
          if (call['status'] == 'ringing' || call['status'] == 'incoming') {
            _controller.add(call);
          }
        })
      ..subscribe();
    final pending = await client.from('calls').select()
      .eq('callee_id', userId).inFilter('status', ['ringing','incoming'])
      .order('started_at', ascending: false);
    for (final row in pending) {
      _controller.add(Map<String,dynamic>.from(row));
    }
  }

  Future<void> accept(String callId) async {
    final changed = await client.from('calls').update({
      'status':'accepted',
      'accepted_at':DateTime.now().toUtc().toIso8601String(),
    }).eq('id',callId).eq('callee_id',userId)
      .inFilter('status',['ringing','incoming']).select('id');
    if (changed.isEmpty) throw StateError('المكالمة لم تعد متاحة.');
  }

  Future<void> reject(String callId) async {
    final changed = await client.from('calls').update({
      'status':'rejected',
      'ended_at':DateTime.now().toUtc().toIso8601String(),
      'ended_by':userId,
      'end_reason':'rejected',
    }).eq('id',callId).eq('callee_id',userId)
      .inFilter('status',['ringing','incoming']).select('id');
    if (changed.isEmpty) throw StateError('المكالمة لم تعد متاحة.');
    await client.from('call_signals').insert({
      'call_id':callId,'sender_id':userId,'signal_type':'reject','payload':{},
    });
  }

  Future<void> dispose() async {
    if (_channel != null) await client.removeChannel(_channel!);
    await _controller.close();
  }
}
