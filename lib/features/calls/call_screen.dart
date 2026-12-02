import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CallScreen extends StatefulWidget {
 const CallScreen({super.key,required this.conversationId,this.video=false,this.existingCallId,this.isCallee=false});
 final String conversationId; final bool video; final String? existingCallId; final bool isCallee;
 @override State<CallScreen> createState()=>_CallScreenState();
}
class _CallScreenState extends State<CallScreen>{
 final _local=RTCVideoRenderer(),_remote=RTCVideoRenderer();
 RTCPeerConnection? _peer; MediaStream? _stream; RealtimeChannel? _channel;
 String? _callId; bool _muted=false,_camera=true,_busy=true; String _status='جارٍ الاتصال'; int _seconds=0;
 Timer? _timer;
 SupabaseClient get _db=>Supabase.instance.client;
 String get _uid=>_db.auth.currentUser!.id;
 @override void initState(){super.initState();_start();}
 @override void dispose(){_timer?.cancel();_channel?.unsubscribe();_peer?.close();_stream?.dispose();_local.dispose();_remote.dispose();super.dispose();}

 Future<void> _start() async{
  try{
   await _local.initialize();await _remote.initialize();
   _callId=widget.existingCallId;
   if(!widget.isCallee){
    final members=await _db.from('conversation_members').select('user_id').eq('conversation_id',widget.conversationId).isFilter('left_at',null);
    final other=members.map((e)=>e['user_id'] as String).firstWhere((id)=>id!=_uid);
    final row=await _db.from('calls').insert({'conversation_id':widget.conversationId,'caller_id':_uid,'callee_id':other,'call_type':widget.video?'video':'audio','status':'ringing'}).select('id').single();
    _callId=row['id'] as String;
   }
   _stream=await navigator.mediaDevices.getUserMedia({'audio':true,'video':widget.video});
   _local.srcObject=_stream;
   final ice=<Map<String,dynamic>>[{'urls':'stun:stun.l.google.com:19302'}];
   const turn=String.fromEnvironment('TURN_URL');
   if(turn.isNotEmpty)ice.add({'urls':turn,'username':const String.fromEnvironment('TURN_USERNAME'),'credential':const String.fromEnvironment('TURN_CREDENTIAL')});
   _peer=await createPeerConnection({'iceServers':ice});
   for(final track in _stream!.getTracks()){await _peer!.addTrack(track,_stream!);}
   _peer!.onTrack=(event){if(event.streams.isNotEmpty){_remote.srcObject=event.streams.first;if(mounted)setState(()=>_status='متصل');_timer??=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState(()=>_seconds++);});}};
   _peer!.onIceConnectionState=(state){if(state==RTCIceConnectionState.RTCIceConnectionStateFailed){_peer?.restartIce();if(mounted)setState(()=>_status='إعادة محاولة الاتصال');}};
   _peer!.onIceCandidate=(c){if(c.candidate!=null)_sendSignal('ice',{'candidate':c.candidate,'sdpMid':c.sdpMid,'sdpMLineIndex':c.sdpMLineIndex});};
   _listen();
   if(widget.isCallee){await _answerExistingOffer();}
   else{
    final offer=await _peer!.createOffer();await _peer!.setLocalDescription(offer);
    await _sendSignal('offer',{'sdp':offer.sdp,'type':offer.type});
   }
   if(mounted)setState(()=>_busy=false);
  }catch(e){if(mounted)setState(()=>_busy=false);if(mounted)setState(()=>_status='تعذر بدء المكالمة: $e');}
 }
 void _listen(){
  _channel=_db.channel('call:${_callId!}')
   ..onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'call_signals',
    filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'call_id',value:_callId!),
    callback:(p) async{
     final row=p.newRecord;if(row['sender_id']==_uid)return;
     final data=Map<String,dynamic>.from(row['payload'] as Map);
     try{
      switch(row['signal_type']){
       case 'offer':
        if(widget.isCallee&&_peer?.getRemoteDescription()==null){
         await _peer!.setRemoteDescription(RTCSessionDescription(data['sdp'],data['type']));
         final answer=await _peer!.createAnswer();await _peer!.setLocalDescription(answer);
         await _sendSignal('answer',{'sdp':answer.sdp,'type':answer.type});
        }
        break;
       case 'answer':
        await _peer?.setRemoteDescription(RTCSessionDescription(data['sdp'],data['type']));
        if(mounted)setState(()=>_status='تم قبول المكالمة');
        break;
       case 'ice':
        await _peer?.addCandidate(RTCIceCandidate(data['candidate'],data['sdpMid'],data['sdpMLineIndex']));
        break;
       case 'reject':
       case 'hangup':
       case 'busy':
        if(mounted){setState(()=>_status=row['signal_type']=='reject'?'تم رفض المكالمة':'انتهت المكالمة');Navigator.pop(context);}
        break;
      }
     }catch(e){if(mounted)setState(()=>_status='مشكلة في الاتصال: $e');}
    })..subscribe();
 }
 Future<void> _answerExistingOffer() async{
  final rows=await _db.from('call_signals').select().eq('call_id',_callId!).eq('signal_type','offer').order('created_at');
  if(rows.isEmpty)throw StateError('لم يتم العثور على عرض المكالمة');
  final data=Map<String,dynamic>.from(rows.first['payload'] as Map);
  await _peer!.setRemoteDescription(RTCSessionDescription(data['sdp'],data['type']));
  final answer=await _peer!.createAnswer();await _peer!.setLocalDescription(answer);
  await _sendSignal('answer',{'sdp':answer.sdp,'type':answer.type});
 }
 Future<void> _sendSignal(String type,Map<String,dynamic> payload) async{
  await _db.from('call_signals').insert({'call_id':_callId,'sender_id':_uid,'signal_type':type,'payload':payload});
 }
 Future<void> _hangup() async{
  try{await _sendSignal('hangup',{});await _db.from('calls').update({'status':'ended','ended_at':DateTime.now().toUtc().toIso8601String(),'ended_by':_uid}).eq('id',_callId!);}catch(_){}
  if(mounted)Navigator.pop(context);
 }
 @override Widget build(BuildContext context){
  final time='${(_seconds~/60).toString().padLeft(2,'0')}:${(_seconds%60).toString().padLeft(2,'0')}';
  return Scaffold(backgroundColor:const Color(0xFF10211F),body:SafeArea(child:Stack(children:[
   if(widget.video)Positioned.fill(child:RTCVideoView(_remote,objectFit:RTCVideoViewObjectFit.RTCVideoViewObjectFitCover))else const Center(child:Icon(Icons.person,size:120,color:Colors.white70)),
   Positioned(top:18,left:18,width:112,height:160,child:RTCVideoView(_local,mirror:true)),
   Align(alignment:Alignment.bottomCenter,child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
    Text(_status=='متصل'?time:_status,style:const TextStyle(color:Colors.white,fontSize:18)),
    if(_busy)const Padding(padding:EdgeInsets.all(16),child:CircularProgressIndicator(color:Colors.white)),
    const SizedBox(height:22),
    Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
     IconButton.filled(onPressed:(){setState(()=>_muted=!_muted);for(final t in _stream?.getAudioTracks()??<MediaStreamTrack>[]){t.enabled=!_muted;}},icon:Icon(_muted?Icons.mic_off:Icons.mic)),
     if(widget.video)IconButton.filled(onPressed:(){setState(()=>_camera=!_camera);for(final t in _stream?.getVideoTracks()??<MediaStreamTrack>[]){t.enabled=_camera;}},icon:Icon(_camera?Icons.videocam:Icons.videocam_off)),
     IconButton.filled(style:IconButton.styleFrom(backgroundColor:Colors.red),onPressed:_hangup,icon:const Icon(Icons.call_end)),
    ])
   ])))
  ])));
 }
}
