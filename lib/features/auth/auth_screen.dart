import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  bool _accepted = false;
  bool _busy = false;
  bool _register = false;
  String? _message;
  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() { _email.dispose(); _password.dispose(); _username.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_register && !_accepted) {
      setState(() => _message = 'يجب الموافقة على شروط الاستخدام وسياسة الخصوصية.');
      return;
    }
    if (_email.text.trim().isEmpty || _password.text.length < 8 ||
        (_register && !RegExp(r'^[a-zA-Z0-9_]{3,32}
      setState(() => _message = 'أدخل بريداً صحيحاً وكلمة مرور من 8 أحرف على الأقل واسم مستخدم من 3 إلى 32 حرفاً إنجليزياً أو رقماً أو _.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      if (_register) {
        await _client.auth.signUp(email: _email.text.trim(), password: _password.text,
          data: {'display_name': _email.text.trim().split('@').first,
            'terms_accepted': true, 'terms_version': '1.0', 'privacy_policy_version': '1.0'});
        if (mounted) setState(() => _message = 'تحقق من بريدك الإلكتروني لتأكيد الحساب.');
      } else {
        await _client.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (e) {
      if (mounted) setState(() => _message = 'تعذر إكمال العملية: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _magicLink() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _message = 'أدخل البريد الإلكتروني أولاً.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.signInWithOtp(email: _email.text.trim());
      if (mounted) setState(() => _message = 'تم إرسال رابط الدخول إلى بريدك.');
    } on AuthException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.forum_rounded, size: 72, color: Color(0xFF087F73)),
          const SizedBox(height: 12),
          const Text('نبض', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
          const Text('تواصل أقرب، أينما كنت', textAlign: TextAlign.center),
          const SizedBox(height: 32),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.email_outlined))),
          const SizedBox(height: 12),
          if (_register) ...[
            const SizedBox(height: 12),
            TextField(controller: _username, autocorrect: false,
              decoration: const InputDecoration(labelText: 'اسم المستخدم (فريد)', prefixIcon: Icon(Icons.alternate_email))),
          ],
          TextField(controller: _password, obscureText: true,
            decoration: const InputDecoration(labelText: 'كلمة المرور — 8 أحرف على الأقل', prefixIcon: Icon(Icons.lock_outline))),
          if (_register) CheckboxListTile(value: _accepted,
            onChanged: (v) => setState(() => _accepted = v ?? false),
            contentPadding: EdgeInsets.zero,
            title: const Text('أوافق على شروط الاستخدام وسياسة الخصوصية (الإصدار 1.0).', style: TextStyle(fontSize: 13))),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 18),
          FilledButton(onPressed: _busy ? null : _submit,
            child: _busy ? const CircularProgressIndicator() : Text(_register ? 'إنشاء حساب' : 'تسجيل الدخول')),
          TextButton(onPressed: _busy ? null : () => setState(() { _register = !_register; _message = null; }),
            child: Text(_register ? 'لدي حساب بالفعل' : 'إنشاء حساب جديد')),
          TextButton.icon(onPressed: _busy ? null : _magicLink,
            icon: const Icon(Icons.link), label: const Text('إرسال رابط دخول إلى البريد')),
        ]),
      ),
    ))),
  );
}
).hasMatch(_username.text.trim()))) {
      setState(() => _message = 'أدخل بريداً صحيحاً وكلمة مرور من 8 أحرف على الأقل.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      if (_register) {
        await _client.auth.signUp(email: _email.text.trim(), password: _password.text,
          data: {'display_name': _email.text.trim().split('@').first,
            'terms_accepted': true, 'terms_version': '1.0', 'privacy_policy_version': '1.0'});
        if (mounted) setState(() => _message = 'تحقق من بريدك الإلكتروني لتأكيد الحساب.');
      } else {
        await _client.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (e) {
      if (mounted) setState(() => _message = 'تعذر إكمال العملية: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _magicLink() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _message = 'أدخل البريد الإلكتروني أولاً.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await _client.auth.signInWithOtp(email: _email.text.trim());
      if (mounted) setState(() => _message = 'تم إرسال رابط الدخول إلى بريدك.');
    } on AuthException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.forum_rounded, size: 72, color: Color(0xFF087F73)),
          const SizedBox(height: 12),
          const Text('نبض', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
          const Text('تواصل أقرب، أينما كنت', textAlign: TextAlign.center),
          const SizedBox(height: 32),
          TextField(controller: _email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.email_outlined))),
          const SizedBox(height: 12),
          TextField(controller: _password, obscureText: true,
            decoration: const InputDecoration(labelText: 'كلمة المرور — 8 أحرف على الأقل', prefixIcon: Icon(Icons.lock_outline))),
          if (_register) CheckboxListTile(value: _accepted,
            onChanged: (v) => setState(() => _accepted = v ?? false),
            contentPadding: EdgeInsets.zero,
            title: const Text('أوافق على شروط الاستخدام وسياسة الخصوصية (الإصدار 1.0).', style: TextStyle(fontSize: 13))),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 18),
          FilledButton(onPressed: _busy ? null : _submit,
            child: _busy ? const CircularProgressIndicator() : Text(_register ? 'إنشاء حساب' : 'تسجيل الدخول')),
          TextButton(onPressed: _busy ? null : () => setState(() { _register = !_register; _message = null; }),
            child: Text(_register ? 'لدي حساب بالفعل' : 'إنشاء حساب جديد')),
          TextButton.icon(onPressed: _busy ? null : _magicLink,
            icon: const Icon(Icons.link), label: const Text('إرسال رابط دخول إلى البريد')),
        ]),
      ),
    ))),
  );
}
