import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/incoming_call_service.dart';
import 'incoming_call_screen.dart';

class IncomingCallListener extends StatefulWidget {
 const IncomingCallListener({super.key,required this.child});
 final Widget child;
 @override State<IncomingCallListener> createState()=>_IncomingCallListenerState();
}
class _IncomingCallListenerState extends State<IncomingCallListener>{
 IncomingCallService? _service;
 StreamSubscription<Map<String,dynamic>>? _sub;
 final Set<String> _shown={};
 @override void initState(){super.initState();_start();}
 Future<void> _start() async{
  final user=Supabase.instance.client.auth.currentUser;
  if(user==null)return;
  _service=IncomingCallService(Supabase.instance.client,user.id);
  // Subscribe before start(): start() also emits calls already waiting in the database.
  _sub=_service!.incomingCalls.listen((call){
   final id=call['id'] as String;
   if(!mounted||!_shown.add(id))return;
   showDialog(context:context,barrierDismissible:false,builder:(_)=>IncomingCallScreen(call:call));
  });
  await _service!.start();
 }
 @override void dispose(){_sub?.cancel();_service?.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>widget.child;
}
