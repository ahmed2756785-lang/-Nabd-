import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (url.isEmpty || key.isEmpty) {
    runApp(const MaterialApp(home: Scaffold(body: Center(child: Padding(
      padding: EdgeInsets.all(24),
      child: Text('يلزم إعداد SUPABASE_URL و SUPABASE_ANON_KEY قبل تشغيل نبض.'),
    )))));
    return;
  }
  await Supabase.initialize(url: url, anonKey: key,
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce));
  runApp(const NabdApp());
}
