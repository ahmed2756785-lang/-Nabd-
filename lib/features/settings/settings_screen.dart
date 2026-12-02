import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}
class _SettingsScreenState extends State<SettingsScreen> {
  bool _readReceipts = true;
  bool _loading = true;
  String _lastSeen = 'contacts';
  String _photo = 'everyone';
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final row = await _client.from('profiles').select(
        'read_receipts_enabled,last_seen_visibility,profile_photo_visibility')
        .eq('id', _client.auth.currentUser!.id).single();
      if (!mounted) return;
      setState(() {
        _readReceipts = row['read_receipts_enabled'] as bool? ?? true;
        _lastSeen = row['last_seen_visibility'] as String? ?? 'contacts';
        _photo = row['profile_photo_visibility'] as String? ?? 'everyone';
      });
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _save(String key, dynamic value) async {
    await _client.from('profiles').update({key: value}).eq('id', _client.auth.currentUser!.id);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(appBar: AppBar(title: const Text('الخصوصية والحساب')),
      body: ListView(children: [
        SwitchListTile(title: const Text('مؤشرات قراءة الرسائل'), value: _readReceipts,
          onChanged: (v) async { setState(() => _readReceipts = v); await _save('read_receipts_enabled', v); }),
        ListTile(title: const Text('من يرى آخر ظهور'), trailing: DropdownButton<String>(
          value: _lastSeen, items: const [
            DropdownMenuItem(value: 'everyone', child: Text('الجميع')),
            DropdownMenuItem(value: 'contacts', child: Text('جهات الاتصال')),
            DropdownMenuItem(value: 'nobody', child: Text('لا أحد')),
          ], onChanged: (v) async { if (v == null) return; setState(() => _lastSeen = v); await _save('last_seen_visibility', v); })),
        ListTile(title: const Text('من يرى الصورة الشخصية'), trailing: DropdownButton<String>(
          value: _photo, items: const [
            DropdownMenuItem(value: 'everyone', child: Text('الجميع')),
            DropdownMenuItem(value: 'contacts', child: Text('جهات الاتصال')),
            DropdownMenuItem(value: 'nobody', child: Text('لا أحد')),
          ], onChanged: (v) async { if (v == null) return; setState(() => _photo = v); await _save('profile_photo_visibility', v); })),
        const Divider(),
        ListTile(leading: const Icon(Icons.devices), title: const Text('تسجيل الخروج من جميع الأجهزة'),
          onTap: () async { await _client.auth.signOut(scope: SignOutScope.global); if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst); }),
        ListTile(leading: const Icon(Icons.logout), title: const Text('تسجيل الخروج من هذا الجهاز'),
          onTap: () async { await _client.auth.signOut(); if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst); }),
      ]),
    );
  }
}
