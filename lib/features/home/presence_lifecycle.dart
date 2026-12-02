import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/presence_service.dart';

class PresenceLifecycle extends StatefulWidget{
 const PresenceLifecycle({super.key,required this.child});
 final Widget child;
 @override State<PresenceLifecycle> createState()=>_PresenceLifecycleState();
}
class _PresenceLifecycleState extends State<PresenceLifecycle> with WidgetsBindingObserver{
 PresenceService? _presence;
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);_start();}
 Future<void> _start() async{final u=Supabase.instance.client.auth.currentUser;if(u==null)return;_presence=PresenceService(Supabase.instance.client,u.id);await _presence!.start();}
 @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed){_presence?.start();}else if(state==AppLifecycleState.paused||state==AppLifecycleState.detached){_presence?.stop();}}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);_presence?.stop();super.dispose();}
 @override Widget build(BuildContext context)=>widget.child;
}
