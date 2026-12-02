import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsScreen extends StatefulWidget {
 const SettingsScreen({super.key});
 @override State<SettingsScreen> createState()=>_SettingsScreenState();
}
class _SettingsScreenState extends State<SettingsScreen>{
 final _name=TextEditingController(),_username=TextEditingController(),_bio=TextEditingController();
 bool _read=true,_loading=true,_busy=false;String _last='contacts',_photo='everyone',_bioVisibility='everyone';
 SupabaseClient get _db=>Supabase.instance.client;String get _uid=>_db.auth.currentUser!.id;
 @override void initState(){super.initState();_load();}
 @override void dispose(){_name.dispose();_username.dispose();_bio.dispose();super.dispose();}
 Future<void> _load() async{
  try{final p=await _db.from('profiles').select().eq('id',_uid).single();
   _name.text=p['display_name']??'';_username.text=p['username']??'';_bio.text=p['bio']??'';
   _read=p['read_receipts_enabled']??true;_last=p['last_seen_visibility']??'contacts';_photo=p['profile_photo_visibility']??'everyone';_bioVisibility=p['bio_visibility']??'everyone';
  }catch(_){}finally{if(mounted)setState(()=>_loading=false);}
 }
 Future<void> _save(Map<String,dynamic> values) async{await _db.from('profiles').update(values).eq('id',_uid);}
 Future<void> _editProfile() async{
  await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('تعديل الملف الشخصي'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:_name,decoration:const InputDecoration(labelText:'الاسم الظاهر')),
   TextField(controller:_username,decoration:const InputDecoration(labelText:'اسم المستخدم')),
   TextField(controller:_bio,maxLines:3,decoration:const InputDecoration(labelText:'نبذة عنك')),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إلغاء')),FilledButton(onPressed:() async{
   try{await _save({'display_name':_name.text.trim(),'username':_username.text.trim(),'bio':_bio.text.trim()});if(context.mounted)Navigator.pop(context);}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر الحفظ: $e')));}
  },child:const Text('حفظ'))]));
 }
 Future<void> _blockUser() async{
  final c=TextEditingController();
  final username=await showDialog<String>(context:context,builder:(_)=>AlertDialog(title:const Text('حظر مستخدم'),content:TextField(controller:c,decoration:const InputDecoration(labelText:'اسم المستخدم')),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(context,c.text.trim()),child:const Text('حظر'))]));
  c.dispose();if(username==null||username.isEmpty)return;
  try{final found=await _db.rpc('find_user_by_username',params:{'p_username':username}) as List;if(found.isEmpty)throw Exception('لم يتم العثور على المستخدم');await _db.from('blocked_users').insert({'blocker_id':_uid,'blocked_id':found.first['user_id']});if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حظر المستخدم')));}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر الحظر: $e')));}
 }
 Future<void> _showBlocked() async{
  try{final rows=await _db.from('blocked_users').select('blocked_id,profiles!blocked_users_blocked_id_fkey(username,display_name)').eq('blocker_id',_uid);
   if(!mounted)return;
   await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('المستخدمون المحظورون'),content:SizedBox(width:320,child:rows.isEmpty?const Text('لا يوجد مستخدمون محظورون'):ListView(shrinkWrap:true,children:rows.map((r){final p=r['profiles'] as Map<String,dynamic>?;return ListTile(title:Text(p?['display_name']??p?['username']??'مستخدم'),trailing:TextButton(onPressed:() async{await _db.from('blocked_users').delete().eq('blocker_id',_uid).eq('blocked_id',r['blocked_id']);if(context.mounted)Navigator.pop(context);_showBlocked();},child:const Text('إلغاء الحظر')));}).toList())),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إغلاق'))]));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر عرض القائمة: $e')));}
 }
 Future<void> _devices() async{
  try{final rows=await _db.from('user_devices').select().eq('user_id',_uid).isFilter('revoked_at',null).order('last_active_at',ascending:false);if(!mounted)return;
   showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('الأجهزة والجلسات المسجلة'),content:SizedBox(width:320,child:rows.isEmpty?const Text('لا توجد جلسات مسجلة من التطبيق حالياً'):ListView(shrinkWrap:true,children:rows.map((r)=>ListTile(title:Text(r['device_name']??'جهاز'),subtitle:Text(r['platform']??''),trailing:TextButton(onPressed:() async{await _db.from('user_devices').update({'revoked_at':DateTime.now().toUtc().toIso8601String()}).eq('id',r['id']).eq('user_id',_uid);if(context.mounted)Navigator.pop(context);_devices();},child:const Text('إلغاء')))).toList())),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إغلاق'))]));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر عرض الجلسات: $e')));}
 }
 Future<void> _deleteAccount() async{
  final yes=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('حذف الحساب نهائياً؟'),content:const Text('سيتم حذف حسابك وبياناته المرتبطة. لا يمكن التراجع عن هذه العملية.'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('إلغاء')),FilledButton(style:FilledButton.styleFrom(backgroundColor:Colors.red),onPressed:()=>Navigator.pop(context,true),child:const Text('حذف نهائياً'))]));
  if(yes!=true)return;setState(()=>_busy=true);
  try{await _db.functions.invoke('delete-account');await _db.auth.signOut(scope:SignOutScope.global);if(mounted)Navigator.popUntil(context,(r)=>r.isFirst);}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حذف الحساب: $e')));}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 @override Widget build(BuildContext context){
  if(_loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));
  return Scaffold(appBar:AppBar(title:const Text('الملف الشخصي والخصوصية')),body:ListView(padding:const EdgeInsets.all(12),children:[
   ListTile(leading:const Icon(Icons.person),title:const Text('تعديل الملف الشخصي'),subtitle:Text(_name.text),onTap:_editProfile),
   const Divider(),
   SwitchListTile(title:const Text('إيصالات القراءة'),value:_read,onChanged:(v)async{setState(()=>_read=v);await _save({'read_receipts_enabled':v});}),
   _choice('من يرى آخر ظهور',_last,(v)async{setState(()=>_last=v);await _save({'last_seen_visibility':v});}),
   _choice('من يرى الصورة الشخصية',_photo,(v)async{setState(()=>_photo=v);await _save({'profile_photo_visibility':v});}),
   _choice('من يرى النبذة',_bioVisibility,(v)async{setState(()=>_bioVisibility=v);await _save({'bio_visibility':v});}),
   const Divider(),
   ListTile(leading:const Icon(Icons.block),title:const Text('حظر مستخدم'),onTap:_blockUser),
   ListTile(leading:const Icon(Icons.list),title:const Text('إدارة المحظورين'),onTap:_showBlocked),
   ListTile(leading:const Icon(Icons.devices),title:const Text('الأجهزة والجلسات'),onTap:_devices),
   ListTile(leading:const Icon(Icons.logout),title:const Text('تسجيل الخروج من هذا الجهاز'),onTap:()=>_db.auth.signOut()),
   ListTile(leading:const Icon(Icons.logout_outlined),title:const Text('تسجيل الخروج من جميع الأجهزة'),onTap:()=>_db.auth.signOut(scope:SignOutScope.global)),
   ListTile(leading:const Icon(Icons.delete_forever,color:Colors.red),title:const Text('حذف الحساب نهائياً',style:TextStyle(color:Colors.red)),onTap:_busy?null:_deleteAccount),
  ]));
 }
 Widget _choice(String title,String value,ValueChanged<String> changed)=>ListTile(title:Text(title),trailing:DropdownButton<String>(value:value,items:const[
  DropdownMenuItem(value:'everyone',child:Text('الجميع')),DropdownMenuItem(value:'contacts',child:Text('جهات الاتصال')),DropdownMenuItem(value:'nobody',child:Text('لا أحد')),
 ],onChanged:(v){if(v!=null)changed(v);}));
}
