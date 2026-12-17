import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';

class UserPhotosScreen extends StatefulWidget{
  const UserPhotosScreen({super.key,required this.apiClient});
  final ApiClient apiClient;
  @override State<UserPhotosScreen> createState()=>_UserPhotosScreenState();
}
class _UserPhotosScreenState extends State<UserPhotosScreen>{
  bool loading=true,busy=false;String? error,notice;List<Map<String,dynamic>> photos=[];
  final picker=ImagePicker();
  final Map<String,Uint8List> cache={};
  @override void initState(){super.initState();load();}
  Future<void> load()async{setState(() { loading=true; error=null; });try{final r=await widget.apiClient.get('/user-profile/photos',authenticated:true);final d=r['data'];photos=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];for(final p in photos){final id=p['id']?.toString()??'';if(id.isNotEmpty&&!cache.containsKey(id)){try{cache[id]=await widget.apiClient.getBytes('/user-profile/photos/'+id+'/content',authenticated:true);}catch(_){}}}}catch(e){error=friendlyErrorMessage(e);}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> upload() async {
    if (photos.length >= 6) { setState(()=>error='You can upload up to 6 photos.'); return; }
    final file=await picker.pickImage(source:ImageSource.gallery,imageQuality:88);
    if(!mounted||file==null)return;
    final bytes=await file.readAsBytes();
    if(!mounted)return;
    if(bytes.length>5*1024*1024){setState(()=>error='Photo size cannot exceed 5 MB.');return;}
    final ext=file.name.split('.').last.toLowerCase();
    if(!['jpg','jpeg','png','webp'].contains(ext)){setState(()=>error='Choose a JPG, PNG or WEBP image.');return;}
    setState(()=>busy=true);
    var uploaded=false;
    try{
      await widget.apiClient.postMultipartFile('/user-profile/photos',bytes:bytes,filename:file.name,fieldName:'photo',authenticated:true);
      uploaded=true;
    } catch(e){
      if(mounted)setState(()=>error=friendlyErrorMessage(e));
    } finally {
      if(mounted)setState(()=>busy=false);
    }
    if(mounted&&uploaded){
      setState(()=>notice='Photo uploaded successfully.');
      await load();
    }
  }
  Future<void> action(String id,bool primary)async{
    if(!mounted)return;
    if(!primary){
      final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Delete this photo?'),
        content:const Text('This cannot be undone.'),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
          FilledButton(style:FilledButton.styleFrom(backgroundColor:AppPalette.error),onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete')),
        ],
      ));
      if(confirmed!=true)return;
    }
    setState(()=>busy=true);
    try{
      if(primary){
        await widget.apiClient.put('/user-profile/photos/'+id+'/primary',body:{},authenticated:true);
      }else{
        await widget.apiClient.delete('/user-profile/photos/'+id,authenticated:true);
        cache.remove(id);
      }
      if(mounted)await load();
    }catch(e){
      if(mounted)setState(()=>error=friendlyErrorMessage(e));
    }finally{
      if(mounted)setState(()=>busy=false);
    }
  }
  @override Widget build(BuildContext context){
    if(loading)return const _PhotosSkeleton();
    final remaining=6-photos.length;
    return RefreshIndicator(
      color:AppPalette.maroon,
      onRefresh:load,
      child:LayoutBuilder(builder:(context,constraints){
        final columns=constraints.maxWidth>=760?4:constraints.maxWidth>=520?3:2;
        final ratio=columns==2?0.78:columns==3?0.82:0.88;
        return ListView(padding:const EdgeInsets.fromLTRB(18,18,18,32),children:[
          UserSectionHeader(
            title:'Your photographs',
            subtitle:'Choose clear, recent photos that represent you well.',
            trailing:UserStatusPill(label:'${photos.length} / 6',color:AppPalette.gold),
          ),
          if(error!=null)_banner(error!,AppPalette.error,Icons.error_outline),
          if(notice!=null)_banner(notice!,const Color(0xFF287A55),AppIcons.taskDone),
          UserSurfaceCard(
            padding:const EdgeInsets.symmetric(horizontal:14,vertical:12),
            child:Row(children:[
              const Icon(Icons.photo_outlined,color:AppPalette.gold,size:19),
              const SizedBox(width:10),
              const Expanded(child:Text('Your primary photo is shown first to other members.',style:TextStyle(fontSize:11,height:1.4,color:AppPalette.secondary))),
              Text('$remaining left',style:const TextStyle(color:AppPalette.maroon,fontSize:10,fontWeight:FontWeight.w700)),
            ]),
          ),
          const SizedBox(height:16),
          if(photos.isEmpty)
            _emptyState()
          else
            GridView.builder(
              shrinkWrap:true,
              physics:const NeverScrollableScrollPhysics(),
              gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:columns,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:ratio),
              itemCount:photos.length+(remaining>0?1:0),
              itemBuilder:(context,i){
                if(i==photos.length)return _addTile();
                final p=photos[i];final id=p['id']?.toString()??'';final primary=p['isPrimary']==true;
                return AdminFadeIn(key:ValueKey(id),delay:Duration(milliseconds:25*i),child:_photoTile(p,id,primary,cache[id]));
              },
            ),
        ]);
      }),
    );
  }
  Widget _emptyState()=>UserEmptyState(
    icon:Icons.photo_library_outlined,
    title:'Your gallery is waiting',
    message:'Add a clear profile photo to help families recognise and connect with you.',
    action:FilledButton.icon(onPressed:busy?null:upload,icon:const Icon(Icons.add_a_photo_outlined,size:17),label:const Text('Upload first photo')),
  );
  Widget _addTile()=>Material(
    color:AppPalette.surface,
    borderRadius:BorderRadius.circular(12),
    child:InkWell(
      onTap:busy?null:upload,
      borderRadius:BorderRadius.circular(12),
      child:Container(
        decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),border:Border.all(color:AppPalette.gold,width:1.1)),
        child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          const Icon(Icons.add_photo_alternate_outlined,color:AppPalette.maroon,size:25),
          const SizedBox(height:9),
          const Text('Add photo',style:TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700,fontSize:12)),
          const SizedBox(height:3),
          Text(busy?'Uploading':'${6-photos.length} available',style:const TextStyle(color:AppPalette.secondary,fontSize:10)),
        ]),
      ),
    ),
  );
  Widget _photoTile(Map<String,dynamic> p,String id,bool primary,Uint8List? bytes)=>Container(
    clipBehavior:Clip.antiAlias,
    decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),border:Border.all(color:primary?AppPalette.gold:AppPalette.border,width:primary?1.5:1)),
    child:Stack(fit:StackFit.expand,children:[
      bytes!=null?Image.memory(bytes,fit:BoxFit.cover)
        :Container(color:AppPalette.champagne,child:const Center(child:Icon(AppIcons.noImage,size:34,color:AppPalette.maroon))),
      Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.black.withValues(alpha:.55)],stops:const [0.6,1])))),
      if(primary)Positioned(left:8,top:8,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:AppPalette.gold,borderRadius:BorderRadius.circular(20)),child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.star_rounded,size:12,color:AppPalette.darkMaroon),SizedBox(width:3),Text('Primary',style:TextStyle(fontSize:10,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))]))),
      Positioned(right:6,top:6,child:Material(
        color:Colors.black.withValues(alpha:.48),
        borderRadius:BorderRadius.circular(6),
        child:IconButton(
          visualDensity:VisualDensity.compact,
          constraints:const BoxConstraints.tightFor(width:34,height:34),
          padding:EdgeInsets.zero,
          iconSize:16,
          color:Colors.white,
          onPressed:busy||id.isEmpty?null:()=>action(id,false),
          icon:const Icon(AppIcons.delete,color:Colors.white),
        ),
      )),
      if(!primary)Positioned(left:8,right:8,bottom:8,child:SizedBox(width:double.infinity,child:OutlinedButton(
        style:OutlinedButton.styleFrom(backgroundColor:Colors.white.withValues(alpha:.85),side:const BorderSide(color:AppPalette.gold),padding:const EdgeInsets.symmetric(vertical:6)),
        onPressed:busy||id.isEmpty?null:()=>action(id,true),
        child:const Text('Set as primary',style:TextStyle(fontSize:11,color:AppPalette.darkMaroon,fontWeight:FontWeight.w700)),
      ))),
    ]),
  );
  Widget _banner(String text,Color color,IconData icon)=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:color.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:color.withValues(alpha:.25))),child:Row(children:[Icon(icon,color:color,size:19),const SizedBox(width:9),Expanded(child:Text(text,style:TextStyle(color:color,fontSize:12)))]));
}

class _PhotosSkeleton extends StatelessWidget{
  const _PhotosSkeleton();
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children: const [
    AdminShimmer(height:30,width:180,borderRadius:8),SizedBox(height:16),
    _ShimmerGridRow(),SizedBox(height:12),
    _ShimmerGridRow(),
  ]);
}
class _ShimmerGridRow extends StatelessWidget{
  const _ShimmerGridRow();
  @override Widget build(BuildContext context)=>const Row(children:[
    Expanded(child:AdminShimmer(height:180,borderRadius:16)),
    SizedBox(width:12),
    Expanded(child:AdminShimmer(height:180,borderRadius:16)),
  ]);
}
