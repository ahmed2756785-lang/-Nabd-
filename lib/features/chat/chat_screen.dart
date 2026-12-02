import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import '../../services/media_message_service.dart';
import '../../services/offline_message_queue.dart';
import '../calls/call_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key,required this.conversationId,required this.title});
  final String conversationId,title;
  @override State<ChatScreen> createState()=>_ChatScreenState();
}
class _ChatScreenState extends State<ChatScreen> {
 final _text=TextEditingController(),_scroll=ScrollController();
 final _uuid=const Uuid(),_recorder=AudioRecorder(),_audio=AudioPlayer();
 final List<Map<String,dynamic>> _messages=[];
 RealtimeChannel? _channel,_typingChannel;
 Timer? _typingTimer;
 StreamSubscription<dynamic>? _connectivitySub;
 bool _sending=false,_recording=false,_peerTyping=false;
 String? _recordPath;
 SupabaseClient get _db=>Supabase.instance.client;
 String get _me=>_db.auth.currentUser!.id;
 OfflineMessageQueue get _queue=>OfflineMessageQueue(_me,_db);
 MediaMessageService get _media=>MediaMessageService(_db);

 @override void initState(){super.initState();_load();_listen();_text.addListener(_typingChanged);_connectivitySub=Connectivity().onConnectivityChanged.listen((states){final values=states is Iterable ? states : <dynamic>[states];if(values.any((s)=>s.toString().split('.').last!='none')){_queue.flush();}});}
 void _listen(){
  _channel=_db.channel('chat:${widget.conversationId}')
   ..onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'messages',
    filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:widget.conversationId),
    callback:(p){final row=Map<String,dynamic>.from(p.newRecord);if(mounted&&!_messages.any((m)=>m['id']==row['id']))setState(()=>_messages.add(row));})
   ..onPostgresChanges(event:PostgresChangeEvent.update,schema:'public',table:'message_receipts',
    callback:(p){if(mounted)setState((){});})
   ..subscribe();
  _typingChannel=_db.channel('typing:${widget.conversationId}')
   ..onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'typing_indicators',
    filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:widget.conversationId),
    callback:(p){if(p.newRecord['user_id']!=_me&&mounted)setState(()=>_peerTyping=p.newRecord['is_typing']==true);})
   ..subscribe();
 }
 @override void dispose(){_connectivitySub?.cancel();_typingTimer?.cancel();_text.removeListener(_typingChanged);_channel?.unsubscribe();_typingChannel?.unsubscribe();_text.dispose();_scroll.dispose();_recorder.dispose();_audio.dispose();super.dispose();}
 Future<void> _typingChanged() async {
  if(_text.text.isNotEmpty){try{await _db.from('typing_indicators').upsert({'conversation_id':widget.conversationId,'user_id':_me,'is_typing':true,'updated_at':DateTime.now().toUtc().toIso8601String()});}catch(_){} }
  _typingTimer?.cancel();_typingTimer=Timer(const Duration(seconds:2),_stopTyping);
 }
 Future<void> _stopTyping() async {try{await _db.from('typing_indicators').upsert({'conversation_id':widget.conversationId,'user_id':_me,'is_typing':false,'updated_at':DateTime.now().toUtc().toIso8601String()});}catch(_){} }
 Future<void> _load() async {
  final prefs=await SharedPreferences.getInstance(),key='nabd_messages_${widget.conversationId}',cached=prefs.getString(key);
  if(cached!=null&&mounted){try{setState(()=>_messages.addAll((jsonDecode(cached) as List).cast<Map<String,dynamic>>()));}catch(_){}}
  try{final rows=await _db.from('messages').select().eq('conversation_id',widget.conversationId).isFilter('deleted_for_everyone_at',null).order('created_at');await prefs.setString(key,jsonEncode(rows));if(!mounted)return;setState(()=>_messages..clear()..addAll(rows.cast<Map<String,dynamic>>()));await _db.rpc('mark_conversation_read',params:{'p_conversation_id':widget.conversationId});}catch(_){}
  try{await _queue.flush();}catch(_){}
  _bottom();
 }
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(_scroll.hasClients)_scroll.jumpTo(_scroll.position.maxScrollExtent);});
 Future<void> _send() async {
  final body=_text.text.trim();if(body.isEmpty||_sending)return;
  final id=_uuid.v4();_text.clear();await _stopTyping();
  final optimistic={'id':id,'sender_id':_me,'message_type':'text','body':body,'created_at':DateTime.now().toUtc().toIso8601String(),'local_status':'sending'};
  setState(()=>_messages.add(optimistic));_bottom();setState(()=>_sending=true);
  try{final row=await _db.from('messages').insert({'conversation_id':widget.conversationId,'sender_id':_me,'message_type':'text','body':body,'client_message_id':id}).select().single();if(mounted){final i=_messages.indexWhere((m)=>m['id']==id);if(i>=0)setState(()=>_messages[i]=row);}}
  catch(_){await _queue.enqueue(conversationId:widget.conversationId,body:body,clientMessageId:id);if(mounted){final i=_messages.indexWhere((m)=>m['id']==id);if(i>=0)setState(()=>_messages[i]['local_status']='queued');}}
  finally{if(mounted)setState(()=>_sending=false);}
 }
 Future<void> _sendMedia(String kind) async {try{final row=await _media.pickAndSend(conversationId:widget.conversationId,userId:_me,kind:kind);if(row!=null&&mounted)setState(()=>_messages.add(row));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إرسال الملف: $e')));}}
 Future<void> _startRecording() async {
  if(!await _recorder.hasPermission()){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('يرجى السماح باستخدام الميكروفون')));return;}
  final dir=Directory.systemTemp;_recordPath='${dir.path}/nabd-${_uuid.v4()}.m4a';
  await _recorder.start(const RecordConfig(encoder:AudioEncoder.aacLc),path:_recordPath!);
  if(mounted)setState(()=>_recording=true);
 }
 Future<void> _stopRecording() async {
  final path=await _recorder.stop();if(mounted)setState(()=>_recording=false);
  if(path==null)return;
  try{final row=await _media.sendFile(file:File(path),name:'voice.m4a',mime:'audio/mp4',kind:'audio',conversationId:widget.conversationId,userId:_me);if(mounted)setState(()=>_messages.add(row));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إرسال التسجيل: $e')));}
 }
 Future<void> _play(Map<String,dynamic> m) async {try{final url=await _media.signedUrl(m['media_path'] as String);await _audio.play(UrlSource(url));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تشغيل الصوت: $e')));}}
 Widget _bubble(Map<String,dynamic> m){
  final mine=m['sender_id']==_me,type=m['message_type'],status=m['local_status'];
  return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.symmetric(vertical:4),padding:const EdgeInsets.all(12),constraints:const BoxConstraints(maxWidth:300),decoration:BoxDecoration(color:mine?const Color(0xFFD9F4EC):Colors.white,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
   if(type=='image') FutureBuilder<String>(future:_media.signedUrl(m['media_path']),builder:(c,s)=>s.hasData?Image.network(s.data!,width:210):const CircularProgressIndicator()),
   if(type=='video'||type=='file') TextButton.icon(onPressed:()=>_media.signedUrl(m['media_path']).then((u)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('رابط الملف صالح لفترة محدودة: $u')))),icon:Icon(type=='video'?Icons.video_file:Icons.attach_file),label:Text(type=='video'?'مقطع فيديو':'ملف مرفق')),
   if(type=='audio') IconButton(onPressed:()=>_play(m),icon:const Icon(Icons.play_circle_fill,size:34)),
   if(type=='text') Text(m['body']??''),
   if(status=='queued')const Text('محفوظ للإرسال عند عودة الاتصال',style:TextStyle(fontSize:10,color:Colors.orange)),
   if(mine&&status==null)const Icon(Icons.done_all,size:13),
  ])));
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(widget.title),if(_peerTyping)const Text('يكتب الآن...',style:TextStyle(fontSize:12))]),actions:[
  IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CallScreen(conversationId:widget.conversationId))),icon:const Icon(Icons.call)),
  IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CallScreen(conversationId:widget.conversationId,video:true))),icon:const Icon(Icons.videocam)),
 ]),
 body:Column(children:[
 Expanded(child:ListView.builder(controller:_scroll,padding:const EdgeInsets.all(12),itemCount:_messages.length,itemBuilder:(c,i)=>_bubble(_messages[i]))),
 SafeArea(child:Padding(padding:const EdgeInsets.all(8),child:Row(children:[
  PopupMenuButton<String>(onSelected:_sendMedia,itemBuilder:(_)=>const [PopupMenuItem(value:'image',child:Text('صورة')),PopupMenuItem(value:'video',child:Text('فيديو')),PopupMenuItem(value:'file',child:Text('ملف'))],icon:const Icon(Icons.attach_file)),
  Expanded(child:TextField(controller:_text,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'اكتب رسالة...'))),
  IconButton(onPressed:_recording?_stopRecording:_startRecording,icon:Icon(_recording?Icons.stop_circle:Icons.mic,color:_recording?Colors.red:null)),
  IconButton.filled(onPressed:_sending?null:_send,icon:const Icon(Icons.send)),
 ])))
 ]));
}
