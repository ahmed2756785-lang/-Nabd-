import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class MediaMessageService {
  MediaMessageService(this.client);
  final SupabaseClient client;
  final _picker=ImagePicker();
  final _uuid=const Uuid();

  Future<Map<String,dynamic>?> pickAndSend({
    required String conversationId, required String userId, required String kind,
  }) async {
    File? file; String name=''; String mime='application/octet-stream';
    if(kind=='image'||kind=='video') {
      final XFile? picked=kind=='image'
        ? await _picker.pickImage(source:ImageSource.gallery,imageQuality:88)
        : await _picker.pickVideo(source:ImageSource.gallery);
      if(picked==null)return null;
      file=File(picked.path); name=picked.name;
      mime=picked.mimeType??(kind=='image'?'image/jpeg':'video/mp4');
    } else {
      final result=await FilePicker.platform.pickFiles(withData:false);
      if(result==null||result.files.single.path==null)return null;
      final picked=result.files.single;
      file=File(picked.path!); name=picked.name;
      mime=picked.extension=='pdf'?'application/pdf':'application/octet-stream';
    }
    return sendFile(file:file,name:name,mime:mime,kind:kind,
      conversationId:conversationId,userId:userId);
  }

  Future<Map<String,dynamic>> sendFile({
    required File file, required String name, required String mime,
    required String kind, required String conversationId, required String userId,
  }) async {
    final id=_uuid.v4();
    final safeName=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
    final path='$conversationId/$userId/$id-$safeName';
    await client.storage.from('chat-media').upload(path,file,
      fileOptions:FileOptions(contentType:mime,upsert:false));
    return await client.from('messages').insert({
      'conversation_id':conversationId,'sender_id':userId,
      'message_type':kind,'media_bucket':'chat-media','media_path':path,
      'media_mime_type':mime,'media_size_bytes':await file.length(),
      'client_message_id':id,
    }).select().single();
  }

  Future<String> signedUrl(String path)=>
    client.storage.from('chat-media').createSignedUrl(path,900);
}
