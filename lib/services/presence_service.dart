import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

class PresenceService {
  PresenceService(this.client,this.userId);
  final SupabaseClient client; final String userId;
  RealtimeChannel? _channel; Timer? _heartbeat;
  Future<void> start() async {
    await _touch(true);
    _channel=client.channel('presence:$userId')..onPresenceSync((_) {})..subscribe((status,error) {
      if(status==RealtimeSubscribeStatus.subscribed) { _channel?.track({'user_id':userId,'online_at':DateTime.now().toUtc().toIso8601String()}); }
    });
    _heartbeat=Timer.periodic(const Duration(minutes:1),(_)=>_touch(true));
  }
  Future<void> _touch(bool online) async { try { await client.from('user_presence').upsert({'user_id':userId,'is_online':online,'last_seen_at':DateTime.now().toUtc().toIso8601String(),'updated_at':DateTime.now().toUtc().toIso8601String()}); } catch (_) {} }
  Future<void> stop() async { _heartbeat?.cancel(); await _touch(false); if(_channel!=null) await client.removeChannel(_channel!); }
}
