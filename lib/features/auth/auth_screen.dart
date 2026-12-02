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
  void dispose() {
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    final validUsername = RegExp(r'^[a-zA-Z0-9_]{3,32}$')
        .hasMatch(_username.text.trim());
    if (!email.contains('@') || password.length < 8 ||
        (_register && !validUsername)) {
      setState(() => _message =
          'تحقق من البريد وكلمة المرور واسم المستخدم (3 إلى 32 حرفاً).');
      return;
    }
    if (_register && !_accepted) {
      setState(() => _message = 'يجب الموافقة على الشروط وسياسة الخصوصية.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      if (_register) {
        await _client.auth.signUp(
          email: email,
          password: password,
          data: {
            'display_name': email.split('@').first,
            'username': _username.text.trim(),
            'terms_accepted': true,
            'terms_version': '1.0',
            'privacy_policy_version': '1.0',
          },
        );
        if (mounted) {
          setState(() => _message = 'تم إنشاء الطلب. تحقق من بريدك لتأكيد الحساب.');
        }
      } else {
        await _client.auth.signInWithPassword(email: email, password: password);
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
    setState(() => _busy = true);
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
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.forum_rounded, size: 72, color: Color(0xFF087F73)),
                const SizedBox(height: 12),
                const Text('نبض', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
                const Text('تواصل أقرب، أينما كنت', textAlign: TextAlign.center),
                const SizedBox(height: 32),
                TextField(controller: _email, keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                const SizedBox(height: 12),
                if (_register)
                  TextField(controller: _username,
                      decoration: const InputDecoration(labelText: 'اسم المستخدم')),
                if (_register)
                  CheckboxListTile(
                    value: _accepted,
                    onChanged: (v) => setState(() => _accepted = v ?? false),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('أوافق على شروط الاستخدام وسياسة الخصوصية (1.0).'),
                  ),
                TextField(controller: _password, obscureText: true,
                    decoration: const InputDecoration(labelText: 'كلمة المرور — 8 أحرف على الأقل')),
                if (_message != null)
                  Padding(padding: const EdgeInsets.only(top: 12),
                    child: Text(_message!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error))),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy ? const CircularProgressIndicator()
                      : Text(_register ? 'إنشاء حساب' : 'تسجيل الدخول'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => setState(() => _register = !_register),
                  child: Text(_register ? 'لدي حساب بالفعل' : 'إنشاء حساب جديد'),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _magicLink,
                  icon: const Icon(Icons.link),
                  label: const Text('إرسال رابط دخول إلى البريد'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
