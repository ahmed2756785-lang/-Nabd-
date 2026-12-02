import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/auth_screen.dart';
import 'features/home/home_screen.dart';
import 'features/calls/incoming_call_listener.dart';
import 'features/home/presence_lifecycle.dart';

class NabdApp extends StatelessWidget {
 const NabdApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(
  title:'نبض',debugShowCheckedModeBanner:false,
  theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFF087F73)),scaffoldBackgroundColor:const Color(0xFFF5F7F7),appBarTheme:const AppBarTheme(backgroundColor:Color(0xFF087F73),foregroundColor:Colors.white)),
  home:StreamBuilder<AuthState>(stream:Supabase.instance.client.auth.onAuthStateChange,builder:(context,snapshot)=>Supabase.instance.client.auth.currentSession==null?const AuthScreen():PresenceLifecycle(child:IncomingCallListener(child:HomeScreen()))),
 );
}
