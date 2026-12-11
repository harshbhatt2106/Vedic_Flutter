import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../../core/widgets/brand_app_bar.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../admin/presentation/widgets/admin_motion.dart';
import '../../../../auth/data/models/auth_models.dart';

class UserDashboardScreen extends StatefulWidget {
 const UserDashboardScreen({super.key,required this.apiClient,required this.session,required this.onSignOut,required this.onNavigate, required this.onOpenMenu});
 final ApiClient apiClient; final AuthSession session; final Future<void> Function() onSignOut; final ValueChanged<int> onNavigate;
  final VoidCallback onOpenMenu;
 @override State<UserDashboardScreen> createState()=>_UserDashboardScreenState();
}
class _UserDashboardScreenState extends State<UserDashboardScreen>{
 bool _loading=true; String? _error; Map<String,dynamic>? _profile; Map<String,dynamic>? _myStory;
 List<dynamic> _photos=[],_shortlist=[],_notifications=[],_stories=[]; int _referenceCount=0,_matchCount=0,_unreadCount=0; Uint8List? _primaryPhotoBytes;
 bool _notificationsFailed=false,_shortlistFailed=false;
 Timer? _autoRefreshTimer;
 @override void initState(){super.initState();_load();_autoRefreshTimer=Timer.periodic(const Duration(seconds:45),(_)=>_load(silent:true));}
 @override void dispose(){_autoRefreshTimer?.cancel();super.dispose();}
 Future<void> _load({bool silent=false}) async{
 if(!silent)setState((){_loading=true;_error=null;});
 _notificationsFailed=false;_shortlistFailed=false;
 try{
 final r=await Future.wait([
  widget.apiClient.get('/user-profile',authenticated:true),
  widget.apiClient.get('/user-profile/photos',authenticated:true).catchError((_)=> <String,dynamic>{'data':<dynamic>[]}),
  widget.apiClient.get('/shortlists',authenticated:true).catchError((_){_shortlistFailed=true;return <String,dynamic>{'data':<dynamic>[]};}),
  widget.apiClient.get('/notifications?take=4',authenticated:true).catchError((_){_notificationsFailed=true;return <String,dynamic>{'data':<dynamic>[]};}),
  widget.apiClient.get('/user-references',authenticated:true).catchError((_)=> <String,dynamic>{'data':<dynamic>[]}),
  widget.apiClient.get('/public/success-stories').catchError((_)=> <String,dynamic>{'data':<dynamic>[]}),
  widget.apiClient.get('/notifications/unread-count',authenticated:true).catchError((_)=> <String,dynamic>{'data':{'count':0}}),
  widget.apiClient.get('/partner-preferences',authenticated:true).catchError((_)=> <String,dynamic>{'data':null}),
  widget.apiClient.get('/user/success-story',authenticated:true).catchError((_)=> <String,dynamic>{'data':null}),
 ]);
 if(!mounted)return;
 _profile=r[0]['data'] is Map<String,dynamic>?r[0]['data'] as Map<String,dynamic>:null;
 _photos=r[1]['data'] is List?r[1]['data'] as List:[];
 _shortlist=r[2]['data'] is List?r[2]['data'] as List:[];
 _notifications=r[3]['data'] is List?r[3]['data'] as List:[];
 _referenceCount=r[4]['data'] is List?(r[4]['data'] as List).length:0;
 _stories=r[5]['data'] is List?r[5]['data'] as List:[];
 // GET /notifications/unread-count returns {success, data:{count}} (NotificationsController.cs:35),
 // not a bare number - casting r[6]['data'] straight to num threw "Map<String, dynamic> is not a
 // subtype of type 'num?'".
 _unreadCount=(r[6]['data'] is Map?(r[6]['data']['count'] as num?):null)?.toInt()??0;
 _myStory=r[8]['data'] is Map?Map<String,dynamic>.from(r[8]['data'] as Map):null;
 // Match count must come from the same discovery endpoint used by Find Matches.
 // Reuse the user's saved preference groups rather than showing a permanent zero.
 try {
   final rawPreference=r[7]['data'];
   if(rawPreference is! Map){
     _matchCount=0;
   } else {
   final preference=Map<String,dynamic>.from(rawPreference);
   final params=<String,String>{'pageNumber':'1','pageSize':'1'};
   void addValue(String key,dynamic value){if(value!=null&&value.toString().trim().isNotEmpty)params[key]=value.toString();}
   addValue('preferredGender',preference['preferredGender']);
   addValue('maritalStatus',preference['maritalStatus']);
   final age=preference['age'];
   if(age is Map){addValue('minAge',age['minAge']);addValue('maxAge',age['maxAge']);}
   final height=preference['height'];
   if(height is Map){addValue('minHeightFeet',height['minFeet']);addValue('minHeightInches',height['minInches']);addValue('maxHeightFeet',height['maxFeet']);addValue('maxHeightInches',height['maxInches']);}
   final community=preference['community'];
   if(community is Map){for(final key in ['religionId','casteId','subCasteId','motherTongue']){addValue(key,community[key]);}}
   final career=preference['career'];
   if(career is Map){for(final key in ['educationFieldId','courseId','qualificationId','occupationId','professionId','workType','minYearlyIncome','maxYearlyIncome']){addValue(key,career[key]);}}
   final location=preference['location'];
   if(location is Map){for(final key in ['countryId','stateId','cityId']){addValue(key,location[key]);}}
   final matches=await widget.apiClient.get('/user-profile/discover?${Uri(queryParameters:params).query}',authenticated:true);
   final page=matches['data'];
   if(page is Map)_matchCount=(page['totalCount'] as num?)?.toInt()??0;
   }
 } catch (_) {
   _matchCount=0;
 }
 final primary=_photos.whereType<Map>().cast<Map>().where((x)=>x['isPrimary']==true).firstOrNull??(_photos.isNotEmpty?_photos.first:null);
 if(primary is Map&&primary['id']!=null){try{_primaryPhotoBytes=await widget.apiClient.getBytes('/user-profile/photos/${primary['id']}/content',authenticated:true);}catch(_){_primaryPhotoBytes=null;}}
 _stories.sort((a,b)=>DateTime.tryParse(b is Map?(b['marriedOn']??'').toString():'')?.compareTo(DateTime.tryParse(a is Map?(a['marriedOn']??'').toString():'')??DateTime(1900))??0);
 }catch(e){if(!silent&&mounted)_error=e.toString().replaceFirst('ApiException: ','');}
 finally{if(mounted)setState(()=>_loading=false);}
 }
 bool _filled(Map<String,dynamic> p,List<String> keys)=>keys.every((k)=>p[k]!=null&&p[k].toString().trim().isNotEmpty);
 // Labels and grouping mirror DashboardPage.tsx's biodataSections exactly.
 static const _sections=<String,List<String>>{
   'Personal details':['firstName','dateOfBirth','gender'],
   'Religion & community':['religionId','casteId','motherTongue'],
   'Education & career':['education','profession'],
   'Physical details':['heightFeet','heightInches','weight'],
   'Family details':['fatherName','motherName'],
   'Location':['countryId','stateId','cityId'],
   'Residence':['pinCode'],
   'About me':['aboutMe'],
 };
 List<String> get _missingSections{final p=_profile;final out=<String>[];
   for(final entry in _sections.entries){if(p==null||!_filled(p,entry.value))out.add(entry.key);}
   // The completion meter has ten requirements: eight biodata sections,
   // three verified references, and at least one profile photo.
   if(_referenceCount<3)out.add('Three relative contacts');
   if(_photos.isEmpty)out.add('Profile photo');
   return out;
 }
 int get _done=>10-_missingSections.length;
 int _age(dynamic raw){final d=DateTime.tryParse(raw?.toString()??'');if(d==null)return 0;final now=DateTime.now();var a=now.year-d.year;if(now.month<d.month||(now.month==d.month&&now.day<d.day))a--;return a;}
 String get _name{final n='${_profile?['firstName']??''} ${_profile?['lastName']??''}'.trim();final fallback=widget.session.userName.trim();return n.isEmpty?(fallback.isEmpty?'VedicVivah member':fallback):n;}
 String get _initial=>_name.trim().isEmpty?'V':_name.trim()[0].toUpperCase();
 String get _greeting{final h=DateTime.now().hour;return h<12?'GOOD MORNING':h<17?'GOOD AFTERNOON':'GOOD EVENING';}
 // Mirrors toLocaleDateString('en-IN', { month: 'short', year: 'numeric' }), e.g. "Dec 2026".
 static const _months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
 String _shortMonthYear(DateTime d)=>'${_months[d.month-1]} ${d.year}';
 String _ago(dynamic raw){final d=DateTime.tryParse(raw?.toString()??'');if(d==null)return '';final m=DateTime.now().difference(d.toLocal()).inMinutes;if(m<1)return 'Just now';if(m<60)return '$m m ago';final h=(m/60).round();if(h<24)return '$h h ago';return '${(h/24).round()}d ago';}
 @override Widget build(BuildContext context){
 final p=_profile;final done=_done;final percent=done*10;final unread=_unreadCount;
 if(_loading)return Scaffold(backgroundColor:AppPalette.background,appBar:_appBar(),body:_skeleton());
 return Scaffold(backgroundColor:AppPalette.background,appBar:_appBar(),
 body:RefreshIndicator(color:AppPalette.maroon,onRefresh:_load,child:ListView(padding:const EdgeInsets.fromLTRB(18,8,18,34),children:[
 if(_error!=null)_errorCard(),
 if(_myStory!=null)_myStoryBanner(_myStory!),
 if(_stories.isNotEmpty)_successStories(),const SizedBox(height:15),
 AdminFadeIn(delay:const Duration(milliseconds:30),child:_hero(p)),const SizedBox(height:15),
 AdminFadeIn(delay:const Duration(milliseconds:60),child:_strength(percent,done)),const SizedBox(height:15),
 AdminFadeIn(delay:const Duration(milliseconds:90),child:LayoutBuilder(builder:(context,constraints){
   final width=constraints.maxWidth;
   final ratio=width<360?1.08:width<420?1.2:width<620?1.35:1.55;
   return GridView.extent(
     maxCrossAxisExtent:250,
     shrinkWrap:true,
     physics:const NeverScrollableScrollPhysics(),
     mainAxisSpacing:12,
     crossAxisSpacing:12,
     childAspectRatio:ratio,
     children:[
       _stat('MATCHES FOR YOU',_matchCount,AppIcons.search,()=>widget.onNavigate(10),const Color(0xFF8B2942)),
       _stat('SHORTLISTED',_shortlist.length,AppIcons.successStories,()=>widget.onNavigate(2),const Color(0xFFAD5B79)),
       _stat('UNREAD UPDATES',unread,Icons.notifications_none_rounded,()=>widget.onNavigate(1),const Color(0xFFB68A55)),
       _stat('PHOTOS UPLOADED',_photos.length,Icons.photo_camera_outlined,()=>widget.onNavigate(12),const Color(0xFF477F91)),
     ],
   );
 })),
 const SizedBox(height:14),AdminFadeIn(delay:const Duration(milliseconds:110),child:_quickActions()),
 const SizedBox(height:23),_heading('Latest updates','See all',()=>widget.onNavigate(1)),const SizedBox(height:9),AdminFadeIn(delay:const Duration(milliseconds:130),child:_notificationsCard()),
 const SizedBox(height:22),_heading('Your shortlist','Open',()=>widget.onNavigate(2)),const SizedBox(height:9),AdminFadeIn(delay:const Duration(milliseconds:150),child:_shortlistCard()),
 ])));
 }
 PreferredSizeWidget _appBar()=>BrandAppBar(
   title:'Dashboard',
   leading:IconButton(tooltip:'Open navigation menu',onPressed:widget.onOpenMenu,icon:const Icon(Icons.menu_rounded,color:AppPalette.darkMaroon)),
   actions:[
     IconButton(tooltip:'Refresh dashboard',onPressed:_load,icon:const Icon(AppIcons.refresh,color:Color(0xFFB68A55))),
     IconButton(tooltip:'Sign out',onPressed:widget.onSignOut,icon:const Icon(AppIcons.signOut,color:Color(0xFF9B4D5D))),
   ],
 );
 Widget _skeleton()=>ListView(padding:const EdgeInsets.fromLTRB(18,14,18,34),children:const [
   AdminShimmer(height:150,borderRadius:22),SizedBox(height:15),
   AdminShimmer(height:90,borderRadius:17),SizedBox(height:15),
   AdminShimmer(height:120,borderRadius:17),SizedBox(height:14),
   AdminShimmer(height:70,borderRadius:17),SizedBox(height:22),
   AdminShimmer(height:140,borderRadius:17),
 ]);
 Widget _hero(Map<String,dynamic>? p){
 final complete=p?['isProfileComplete']==true;final status=p?['approvalStatus']?.toString()??'Pending';
 final age=p?['dateOfBirth']==null?null:_age(p?['dateOfBirth']);
 final sub=[if(age!=null&&age>0)'$age yrs',p?['profession']?.toString(),p?['cityName']?.toString()].where((x)=>x!=null&&x.isNotEmpty).join(' · ');
 final label=p==null||!complete?'BIODATA INCOMPLETE':status=='Approved'?'PROFILE LIVE':status=='Rejected'?'CHANGES REQUESTED':'UNDER REVIEW';
 return Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(colors:[AppPalette.darkMaroon,AppPalette.maroon],begin:Alignment.topLeft,end:Alignment.bottomRight),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.15),blurRadius:20,offset:const Offset(0,9))]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Row(children:[
   Stack(clipBehavior:Clip.none,children:[
     Container(width:56,height:56,clipBehavior:Clip.antiAlias,decoration:BoxDecoration(shape:BoxShape.circle,color:AppPalette.champagne.withValues(alpha:.18),border:Border.all(color:AppPalette.gold)),child:_primaryPhotoBytes!=null?Image.memory(_primaryPhotoBytes!,fit:BoxFit.cover):Center(child:Text(_initial,style:const TextStyle(color:AppPalette.champagne,fontSize:24)))),
     if(_photos.isEmpty)Positioned(right:-4,bottom:-4,child:InkWell(onTap:()=>widget.onNavigate(12),borderRadius:BorderRadius.circular(20),child:Container(padding:const EdgeInsets.all(5),decoration:const BoxDecoration(shape:BoxShape.circle,color:AppPalette.gold),child:const Icon(Icons.add_a_photo_rounded,size:13,color:AppPalette.darkMaroon)))),
   ]),
   const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(_greeting,style:const TextStyle(color:AppPalette.champagne,fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.4,fontFamily:'sans-serif')),
     const SizedBox(height:3),
     Text(_name,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w600)),
     if(sub.isNotEmpty)Text(sub,style:const TextStyle(color:AppPalette.champagne,fontSize:11,fontFamily:'sans-serif')),
   ]))]),
 const SizedBox(height:15),Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:7),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.13),borderRadius:BorderRadius.circular(24)),child:Text(label,style:const TextStyle(color:AppPalette.champagne,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1,fontFamily:'sans-serif'))),
 if(status=='Rejected'&&(p?['rejectionReason']?.toString().isNotEmpty??false))Padding(padding:const EdgeInsets.only(top:10),child:Text('Reason: ${p?['rejectionReason']}',style:const TextStyle(color:Colors.white70,fontSize:12))),
 const SizedBox(height:16),Wrap(spacing:10,runSpacing:10,children:[
   ElevatedButton(onPressed:()=>widget.onNavigate(10),style:ElevatedButton.styleFrom(backgroundColor:AppPalette.gold,foregroundColor:AppPalette.darkMaroon),child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('Find matches'),SizedBox(width:6),Icon(Icons.arrow_forward_rounded,size:16)])),
   OutlinedButton(onPressed:()=>widget.onNavigate(11),style:OutlinedButton.styleFrom(foregroundColor:Colors.white,side:const BorderSide(color:Colors.white54)),child:const Text('View my biodata')),
 ]),
 ]));
 }
 Widget _myStoryBanner(Map<String,dynamic> story){final date=DateTime.tryParse(story['marriedOn']?.toString()??'');
  return AdminFadeIn(child:Container(margin:const EdgeInsets.only(bottom:15),padding:const EdgeInsets.all(16),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]),boxShadow:[BoxShadow(color:AppPalette.gold.withValues(alpha:.3),blurRadius:16,offset:const Offset(0,6))]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('A VEDICVIVAH CELEBRATION',style:TextStyle(color:AppPalette.darkMaroon,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.4)),
    const SizedBox(height:6),
    Text('Congratulations ${story['husbandName']??''} & ${story['wifeName']??''}!',style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700,fontSize:16)),
    if((story['message']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(story['message'].toString(),style:const TextStyle(color: Color(0xFF5B4330),fontSize:12))),
    if(date!=null)Padding(padding:const EdgeInsets.only(top:4),child:Text(_shortMonthYear(date),style:const TextStyle(color:AppPalette.darkMaroon,fontSize:11,fontWeight:FontWeight.w600))),
  ])));
 }
 Widget _successStories()=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  const Text('VEDICVIVAH CELEBRATIONS',style:TextStyle(color:AppPalette.gold,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.5)),
  const SizedBox(height:8),
  ..._stories.take(3).map((raw){final story=raw is Map?raw:<String,dynamic>{};final date=DateTime.tryParse(story['marriedOn']?.toString()??'');return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('Congratulations to ${story['husbandName']??'Our members'} & ${story['wifeName']??''}!',style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700,fontSize:15)),
    if((story['message']??'').toString().isNotEmpty)Text(story['message'].toString(),style:const TextStyle(color:AppPalette.secondary,fontSize:12)),
    if(date!=null)Text('${date.month.toString().padLeft(2,'0')}/${date.year}',style:const TextStyle(color:AppPalette.gold,fontSize:11)),
  ]));}),
  const SizedBox(height:8),
 ]);
 Widget _strength(int percent,int done){final missing=_missingSections;final complete=missing.isEmpty;
  return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Row(children:[const Expanded(child:Text('BIODATA STRENGTH',style:TextStyle(color:AppPalette.gold,fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.4,fontFamily:'sans-serif'))),Text('$percent%',style:const TextStyle(color:AppPalette.maroon,fontSize:22,fontWeight:FontWeight.w700))]),
 const SizedBox(height:10),ClipRRect(borderRadius:BorderRadius.circular(20),child:TweenAnimationBuilder<double>(tween:Tween(begin:0,end:percent/100),duration:const Duration(milliseconds:600),curve:Curves.easeOutCubic,builder:(_,value,__)=>LinearProgressIndicator(value:value,minHeight:8,backgroundColor:AppPalette.champagne,color:AppPalette.maroon))),
 const SizedBox(height:9),Text(complete?'Complete & ready':'$done of ${_sections.length+2} sections complete',style:const TextStyle(color:AppPalette.ink,fontSize:14,fontWeight:FontWeight.w600,fontFamily:'sans-serif')),
 const SizedBox(height:3),Text(complete?'Families can see a full picture of you.':'Complete profiles receive more genuine interest.',style:const TextStyle(color:AppPalette.secondary,fontSize:12,fontFamily:'sans-serif')),
 if(complete)Padding(padding:const EdgeInsets.only(top:10),child:Row(children:const[Icon(Icons.check_circle_rounded,size:17,color:Color(0xFF356B4A)),SizedBox(width:6),Text('All sections complete',style:TextStyle(color:Color(0xFF356B4A),fontSize:13,fontWeight:FontWeight.w600))]))
 else Padding(padding:const EdgeInsets.only(top:10),child:Wrap(spacing:6,runSpacing:6,children:[
   ...missing.take(4).map((name)=>ActionChip(
     onPressed:()=>widget.onNavigate(11),
     backgroundColor:AppPalette.champagne.withValues(alpha:.5),
     side:BorderSide(color:AppPalette.gold.withValues(alpha:.4)),
     label:Text(name,style:const TextStyle(fontSize:11,color:AppPalette.darkMaroon,fontWeight:FontWeight.w600)),
     labelPadding:const EdgeInsets.symmetric(horizontal:2),
   )),
   if(missing.length>4)Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Text('+${missing.length-4} more to complete',style:const TextStyle(color:AppPalette.secondary,fontSize:11))),
 ])),
 ]));
 }
 Widget _stat(String title,int value,IconData icon,VoidCallback onTap,Color accent)=>Material(
   color:Colors.transparent,
   child:InkWell(
     onTap:onTap,
     borderRadius:BorderRadius.circular(18),
     child:Ink(
       decoration:BoxDecoration(
         color:AppPalette.surface,
         borderRadius:BorderRadius.circular(18),
         border:Border.all(color:accent.withValues(alpha:.22)),
         boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.055),blurRadius:14,offset:const Offset(0,5))],
       ),
       child:Padding(
         padding:const EdgeInsets.all(13),
         child:Column(
           crossAxisAlignment:CrossAxisAlignment.start,
           mainAxisAlignment:MainAxisAlignment.spaceBetween,
           children:[
             Row(children:[
               Container(
                 width:36,height:36,
                 decoration:BoxDecoration(color:accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(12)),
                 child:Icon(icon,color:accent,size:19),
               ),
               const Spacer(),
               Icon(Icons.arrow_outward_rounded,size:15,color:accent.withValues(alpha:.72)),
             ]),
             Column(
               crossAxisAlignment:CrossAxisAlignment.start,
               mainAxisSize:MainAxisSize.min,
               children:[
                 AnimatedSwitcher(
                   duration:const Duration(milliseconds:250),
                   child:Text(
                     value.toString(),
                     key:ValueKey(value),
                     maxLines:1,
                     overflow:TextOverflow.ellipsis,
                     style:const TextStyle(color:AppPalette.darkMaroon,fontSize:25,fontWeight:FontWeight.w700,height:1.05,),
                   ),
                 ),
                 const SizedBox(height:5),
                 Text(
                   title,
                   maxLines:2,
                   overflow:TextOverflow.ellipsis,
                   style:const TextStyle(color:AppPalette.secondary,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:.55,height:1.2,fontFamily:'sans-serif'),
                 ),
               ],
             ),
           ],
         ),
       ),
     ),
   ),
 );
 Widget _quickActions()=>_panel(Wrap(spacing:8,runSpacing:8,children:[
  OutlinedButton.icon(onPressed:()=>widget.onNavigate(10),icon:Icon(AppIcons.search,size:17,color:const Color(0xFF5276A5)),label:const Text('Find matches')),
  OutlinedButton.icon(onPressed:()=>widget.onNavigate(11),icon:Icon(AppIcons.myProfile,size:17,color:const Color(0xFF477F91)),label:const Text('Edit biodata')),
  OutlinedButton.icon(onPressed:()=>widget.onNavigate(5),icon:Icon(AppIcons.successStories,size:17,color:const Color(0xFFAD5B79)),label:const Text('Interests')),
  OutlinedButton.icon(onPressed:()=>widget.onNavigate(14),icon:const Icon(Icons.chat_bubble_outline_rounded,size:17,color:Color(0xFF477F91)),label:const Text('Messages')),
 ]));
 Widget _heading(String title,String linkLabel,VoidCallback onLink)=>Row(children:[
   Expanded(child:Text(title,style:const TextStyle(color:AppPalette.darkMaroon,fontSize:21,fontWeight:FontWeight.w600))),
   TextButton(onPressed:onLink,child:Row(mainAxisSize:MainAxisSize.min,children:[Text(linkLabel,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)),const SizedBox(width:3),const Icon(Icons.arrow_forward_rounded,size:15)])),
 ]);
 Widget _notificationsCard(){
   if(_notificationsFailed)return _empty('Updates are unavailable right now.');
   if(_notifications.isEmpty)return _empty("You're all caught up. Review decisions and other updates appear here.");
   return _panel(Column(children:_notifications.take(4).map((raw){final x=raw as Map<String,dynamic>;return ListTile(dense:true,onTap:()=>widget.onNavigate(1),leading:Icon(x['isRead']==true?Icons.notifications_none_rounded:Icons.notifications_active_outlined,color:AppPalette.gold),title:Text(x['title']?.toString()??'Update',style:const TextStyle(fontSize:13,color:AppPalette.ink,fontWeight:FontWeight.w600)),subtitle:Text(x['message']?.toString()??'',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,color:AppPalette.secondary)),trailing:Text(_ago(x['createdAtUtc']),style:const TextStyle(fontSize:10,color:AppPalette.secondary)));}).toList()));
 }
 Widget _shortlistCard(){
   if(_shortlistFailed)return _empty('Your shortlist is unavailable right now.');
   if(_shortlist.isEmpty)return _empty('Tap the heart on any profile to save it here for later.');
   return _panel(Column(children:_shortlist.take(4).map((raw){
     final x=raw as Map<String,dynamic>;
     final name='${x['firstName']??''} ${x['lastName']??''}'.trim();
     final age=x['dateOfBirth']==null?null:_age(x['dateOfBirth']);
     final nameWithAge=name.isEmpty?'VedicVivah member':(age!=null&&age>0?'$name, $age':name);
     final detail=[x['profession'],x['cityName']].where((v)=>v!=null&&v.toString().isNotEmpty).join(' · ');
     return ListTile(dense:true,onTap:()=>widget.onNavigate(2),leading:Container(width:40,height:40,decoration:const BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[AppPalette.gold,AppPalette.champagne])),child:Center(child:Text(name.isEmpty?'V':name[0].toUpperCase(),style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700)))),title:Text(nameWithAge,style:const TextStyle(fontSize:13,color:AppPalette.ink,fontWeight:FontWeight.w600)),subtitle:Text(detail.isEmpty?'VedicVivah member':detail,style:const TextStyle(fontSize:11,color:AppPalette.secondary)),trailing:const Icon(Icons.favorite_rounded,color:AppPalette.maroon,size:17));
   }).toList()));
 }
 Widget _empty(String message)=>_panel(Row(children:[const Icon(Icons.auto_awesome_outlined,color:AppPalette.gold),const SizedBox(width:10),Expanded(child:Text(message,style:const TextStyle(color:AppPalette.secondary,fontSize:12,height:1.4,fontFamily:'sans-serif')))]));
 Widget _panel(Widget child,{EdgeInsets padding=const EdgeInsets.all(16)})=>Container(padding:padding,decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(17),border:Border.all(color:AppPalette.border),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.04),blurRadius:10,offset:const Offset(0,3))]),child:child);
 Widget _errorCard()=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.07),borderRadius:BorderRadius.circular(13),border:Border.all(color:AppPalette.error.withValues(alpha:.25))),child:Row(children:[const Icon(Icons.error_outline,color:AppPalette.error),const SizedBox(width:8),Expanded(child:Text(_error!,style:const TextStyle(color:AppPalette.error,fontSize:12))),TextButton(onPressed:_load,child:const Text('Retry'))]));
}
