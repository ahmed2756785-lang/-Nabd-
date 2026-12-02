import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chat/chat_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void initState() { super.initState(); _load(); _search.addListener(() => setState(() {})); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('conversation_members')
        .select('conversation_id, conversations(id, conversation_type, title, last_message_at)')
        .eq('user_id', _client.auth.currentUser!.id).isFilter('left_at', null);
      _items = rows.cast<Map<String, dynamic>>();
    } catch (e) {
      _error = 'تعذر تحميل المحادثات. تحقق من تنفيذ schema.sql. $e';
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _newChat() async {
    final controller = TextEditingController();
    final username = await showDialog<String>(context: context, builder: (context) => AlertDialog(
      title: const Text('محادثة جديدة'),
      content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('متابعة')),
      ],
    ));
    controller.dispose();
    if (username == null || username.isEmpty) return;
    try {
      final profiles = await _client.rpc('find_user_by_username', params: {'p_username': username});
      if ((profiles as List).isEmpty) throw Exception('لم يتم العثور على المستخدم.');
      final profile = profiles.first as Map<String, dynamic>;
      final id = await _client.rpc('create_direct_conversation', params: {'p_other_user': profile['user_id']});
      await _load();
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) =>
        ChatScreen(conversationId: id as String, title: username)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إنشاء المحادثة: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _items.where((row) {
      final c = row['conversations'] as Map<String, dynamic>?;
      return ((c?['title'] as String?) ?? 'محادثة خاصة').toLowerCase().contains(_search.text.toLowerCase());
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('نبض'), actions: [
        IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          icon: const Icon(Icons.settings_outlined)),
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: _newChat, child: const Icon(Icons.edit)),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: TextField(controller: _search,
          decoration: const InputDecoration(hintText: 'بحث في المحادثات', prefixIcon: Icon(Icons.search)))),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) :
          _error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center))) :
          filtered.isEmpty ? const Center(child: Text('لا توجد محادثات بعد. ابدأ محادثة جديدة.')) :
          RefreshIndicator(onRefresh: _load, child: ListView.separated(
            itemCount: filtered.length, separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final c = filtered[i]['conversations'] as Map<String, dynamic>;
              final id = c['id'] as String;
              final title = (c['title'] as String?) ?? 'محادثة خاصة';
              return ListTile(leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(title), subtitle: const Text('افتح المحادثة لعرض الرسائل'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
                  ChatScreen(conversationId: id, title: title))));
            },
          )),
        ),
      ]),
    );
  }
}
