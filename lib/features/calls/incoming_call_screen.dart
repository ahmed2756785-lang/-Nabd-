import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/incoming_call_service.dart';
import 'call_screen.dart';

class IncomingCallScreen extends StatefulWidget{
 const IncomingCallScreen({super.key,required this.call});
 final Map<String,dynamic> call;
 @override State<IncomingCallScreen> createState()=>_IncomingCallScreenState();
}
class _IncomingCallScreenState extends State<IncomingCallScreen>{
 bool _busy=false;String? _error;
 Future<void> _accept() async{
  setState(()=>_busy=true);
  try{
   final service=IncomingCallService(Supabase.instance.client,Supabase.instance.client.auth.currentUser!.id);
   await service.accept(widget.call['id']);
   await service.dispose();
   if(!mounted)return;
   Navigator.pop(context);
   Navigator.of(context).push(MaterialPageRoute(builder:(_)=>CallScreen(
    conversationId:widget.call['conversation_id'],video:widget.call['call_type']=='video',
    existingCallId:widget.call['id'],isCallee:true)));
  }catch(e){if(mounted)setState(()=>_error='$e');}finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _reject() async{
  setState(()=>_busy=true);
  try{final service=IncomingCallService(Supabase.instance.client,Supabase.instance.client.auth.currentUser!.id);await service.reject(widget.call['id']);await service.dispose();if(mounted)Navigator.pop(context);}
  catch(e){if(mounted)setState(()=>_error='$e');}finally{if(mounted)setState(()=>_busy=false);}
 }
 @override Widget build(BuildContext context)=>AlertDialog(
  title:const Text('مكالمة واردة'),
  content:Column(mainAxisSize:MainAxisSize.min,children:[
   Icon(widget.call['call_type']=='video'?Icons.videocam:Icons.call,size:48),
   Text(widget.call['call_type']=='video'?'مكالمة فيديو':'مكالمة صوتية'),
   if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.red))
  ]),
  actions:[
   TextButton(onPressed:_busy?null:_reject,child:const Text('رفض')),
   FilledButton(onPressed:_busy?null:_accept,child:_busy?const CircularProgressIndicator():const Text('قبول'))
  ]);
}
