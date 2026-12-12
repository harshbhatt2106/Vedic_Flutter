import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../../core/widgets/brand_app_bar.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../widgets/user_design_system.dart';
import '../../../../../app/theme/app_icons.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../admin/presentation/widgets/admin_motion.dart';
import '../../../../auth/data/models/auth_models.dart';

class UserDashboardScreen extends StatefulWidget {
 const UserDashboardScreen({super.key,required this.apiClient,required this.session,required this.onSignOut,required this.onNavigate, required this.onOpenMenu, this.onOpenBiodataSection});
 final ApiClient apiClient; final AuthSession session; final Future<void> Function() onSignOut; final ValueChanged<int> onNavigate;
  final VoidCallback onOpenMenu;
  // Opens My Profile / Biodata straight to the given wizard section id
  // (UserProfileEditorScreen._sectionIds) instead of just the editor's
  // first/last-viewed card.
  final void Function(String sectionId)? onOpenBiodataSection;
 @override State<UserDashboardScreen> createState()=>UserDashboardScreenState();
}
// Public (not _-prefixed) so the shell can hold a GlobalKey to it and force
// a refresh when the user returns to this tab - this screen lives inside an
// IndexedStack, so switching back to it does not rebuild or re-run initState,
// and its own 45s auto-refresh timer is not quick enough to reflect a biodata
// save made moments ago on another tab.
class UserDashboardScreenState extends State<UserDashboardScreen>{
 bool _loading=true; String? _error; Map<String,dynamic>? _profile; Map<String,dynamic>? _myStory;
 List<dynamic> _photos=[],_shortlist=[],_notifications=[],_stories=[]; int _referenceCount=0,_matchCount=0,_unreadCount=0; Uint8List? _primaryPhotoBytes;
 bool _notificationsFailed=false,_shortlistFailed=false;
 Timer? _autoRefreshTimer;
 @override void initState(){super.initState();_load();_autoRefreshTimer=Timer.periodic(const Duration(seconds:45),(_)=>_load(silent:true));}
 @override void dispose(){_autoRefreshTimer?.cancel();super.dispose();}
 // Called by the shell via GlobalKey whenever the user lands back on this
 // tab, so profile/photo/reference counts saved elsewhere show up right away
 // instead of waiting for the 45s timer. silent: true keeps the existing
 // content on screen instead of flashing the loading skeleton.
 Future<void> refresh()=>_load(silent:true);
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
 bool _truthy(Map<String,dynamic> p,String key)=>p[key]?.toString().toLowerCase()=='true';
 // Labels, grouping and field lists mirror UserProfileEditorScreen's 7 wizard
 // cards (_wizardSectionsComplete) field-for-field, including the two
 // conditional fields - not DashboardPage.tsx's 8 narrower groups, because
 // Web's own biodata editor never merges Personal/Physical or
 // Location/Residence into one card the way this app's wizard does. Counting
 // by this app's actual 7 cards (instead of 8 narrower labels that split two
 // of those cards in two) is what keeps this screen's total in step with the
 // editor's: both now count the same 9 requirements (7 cards + photo +
 // 3 references), so one can never show 100% while the other still has
 // something outstanding.
 static const _sections=<String,List<String>>{
   'Personal information':['firstName','lastName','dateOfBirth','gender','timeOfBirth','birthCountryId','birthStateId','birthCityId','disabilityStatus','heightFeet','heightInches','weight'],
   'Religion & community':['religionId','casteId','subCasteId','community','motherTongueId'],
   'Education & career':['qualificationId','courseId','educationFieldId','occupationId','professionId','yearlyIncome'],
   'Family information':['fatherName','motherName','brother','sister','marriedBrotherCount','marriedSisterCount','nanajiName','mosalSurname','maritalStatus'],
   'Location & residence':['countryId','stateId','cityId','pinCode','nativePlace','area','residenceType','areaInSqFt','roomCount'],
   'About me':['aboutMe'],
 };
 // Maps each label above to the matching wizard section id
 // (UserProfileEditorScreen._sectionIds), so tapping a missing chip opens
 // My Profile / Biodata straight to that card.
 static const _bioDataSectionFor=<String,String>{
   'Personal information':'personal',
   'Religion & community':'community',
   'Education & career':'education',
   'Family information':'family',
   'Location & residence':'location',
   'About me':'about',
   'Hobbies & habits':'hobbies-habits',
 };
 List<String> get _missingSections{final p=_profile;final out=<String>[];
   for(final entry in _sections.entries){
     if(p==null||!_filled(p,entry.value)){out.add(entry.key);continue;}
     // Same two conditional requirements as _wizardSectionsComplete: a
     // disability explanation once disability status is set, and a yearly
     // income figure unless the user marked it private.
     if(entry.key=='Personal information'&&_truthy(p,'disabilityStatus')&&!_filled(p,['disabilityDetails'])){out.add(entry.key);continue;}
     if(entry.key=='Family information'&&!_truthy(p,'isYearlyIncomePrivate')&&!_filled(p,['familyYearlyIncome'])){out.add(entry.key);continue;}
   }
   // The completion meter has nine requirements: the 6 field-based cards
   // above, hobbies & habits, three verified references, and at least one
   // profile photo - the exact same 9 My Bio Data's own wizard counts
   // (_overallComplete), so this count and that screen's can never disagree.
   final hobbies=p?['hobbies'],habits=p?['habits'];
   if((hobbies is! List||hobbies.isEmpty)||(habits is! List||habits.isEmpty))out.add('Hobbies & habits');
   if(_referenceCount<3)out.add('Three relative contacts');
   if(_photos.isEmpty)out.add('Profile photo');
   return out;
 }
 int get _done=>9-_missingSections.length;
 int _age(dynamic raw){final d=DateTime.tryParse(raw?.toString()??'');if(d==null)return 0;final now=DateTime.now();var a=now.year-d.year;if(now.month<d.month||(now.month==d.month&&now.day<d.day))a--;return a;}
 String get _name{final n='${_profile?['firstName']??''} ${_profile?['lastName']??''}'.trim();final fallback=widget.session.userName.trim();return n.isEmpty?(fallback.isEmpty?'VedicVivah member':fallback):n;}
 String get _initial=>_name.trim().isEmpty?'V':_name.trim()[0].toUpperCase();
 String get _greeting{final h=DateTime.now().hour;return h<12?'GOOD MORNING':h<17?'GOOD AFTERNOON':'GOOD EVENING';}
 // Mirrors toLocaleDateString('en-IN', { month: 'short', year: 'numeric' }), e.g. "Dec 2026".
 static const _months=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
 String _shortMonthYear(DateTime d)=>'${_months[d.month-1]} ${d.year}';
 String _ago(dynamic raw){final d=DateTime.tryParse(raw?.toString()??'');if(d==null)return '';final m=DateTime.now().difference(d.toLocal()).inMinutes;if(m<1)return 'Just now';if(m<60)return '$m m ago';final h=(m/60).round();if(h<24)return '$h h ago';return '${(h/24).round()}d ago';}
 @override
 Widget build(BuildContext context) {
   final p=_profile;
   final done=_done;
   // Was hardcoded as done*10 (assuming a 10-item total that predates
   // hobbies & habits being added as its own requirement) - that silently
   // drifted from whatever _done's real denominator is. Deriving it from the
   // actual 9-item total keeps this percent and the "$done of 9" text below
   // in agreement with each other and with My Bio Data's own percent.
   final percent=(done/9*100).round();
   if(_loading)return Scaffold(backgroundColor:AppPalette.background,appBar:_appBar(),body:_skeleton());
   return Scaffold(
     backgroundColor:AppPalette.background,
     appBar:_appBar(),
     body:RefreshIndicator(
       color:AppPalette.maroon,
       onRefresh:_load,
       child:ListView(
         padding:const EdgeInsets.fromLTRB(18,18,18,36),
         children:[
           if(_error!=null)_errorCard(),
           if(_myStory!=null)_myStoryBanner(_myStory!),
           if(_stories.isNotEmpty)_successStories(),
           _hero(p),
           const SizedBox(height:14),
           _strength(percent,done),
           const SizedBox(height:22),
           const UserSectionHeader(title:'Your activity',subtitle:'A quick view of your VedicVivah journey'),
           LayoutBuilder(builder:(context,constraints){
             final columns=constraints.maxWidth<350?1:2;
             final gap=10.0;
             final width=(constraints.maxWidth-gap*(columns-1))/columns;
             final stats=[
               _stat('MATCHES FOR YOU',_matchCount,AppIcons.search,()=>widget.onNavigate(10),AppPalette.maroon),
               _stat('SHORTLISTED',_shortlist.length,AppIcons.successStories,()=>widget.onNavigate(2),const Color(0xFF9B5368)),
               _stat('UNREAD UPDATES',_unreadCount,Icons.notifications_none_rounded,()=>widget.onNavigate(1),AppPalette.gold),
               _stat('PHOTOS UPLOADED',_photos.length,Icons.photo_camera_outlined,()=>widget.onNavigate(12),const Color(0xFF547A78)),
             ];
             return Wrap(spacing:gap,runSpacing:gap,children:stats.map((item)=>SizedBox(width:width,child:item)).toList());
           }),
           const SizedBox(height:22),
           const UserSectionHeader(title:'Your next steps',subtitle:'Continue building a complete introduction'),
           _quickActions(),
           const SizedBox(height:24),
           UserSectionHeader(title:'Latest updates',subtitle:'Recent activity on your account',trailing:_sectionLink('See all',()=>widget.onNavigate(1))),
           _notificationsCard(),
           const SizedBox(height:22),
           UserSectionHeader(title:'Your shortlist',subtitle:'Profiles you have saved for later',trailing:_sectionLink('Open',()=>widget.onNavigate(2))),
           _shortlistCard(),
         ],
       ),
     ),
   );
 }
 // Mirrors DashboardPage.tsx's "See all"/"Open" panel-head links.
 Widget _sectionLink(String label,VoidCallback onTap)=>TextButton(onPressed:onTap,child:Row(mainAxisSize:MainAxisSize.min,children:[Text(label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600)),const SizedBox(width:3),const Icon(Icons.arrow_forward_rounded,size:13)]));
 PreferredSizeWidget _appBar()=>BrandAppBar(
   title:'Dashboard',
   icon:Icons.space_dashboard_rounded,
   leading:IconButton(tooltip:'Open navigation menu',onPressed:widget.onOpenMenu,icon:const Icon(Icons.menu_rounded,color:AppPalette.surface)),
   actions:[
     IconButton(tooltip:'Refresh dashboard',onPressed:_load,icon:const Icon(AppIcons.refresh,color:AppPalette.champagne)),
     IconButton(tooltip:'Sign out',onPressed:widget.onSignOut,icon:const Icon(AppIcons.signOut,color:AppPalette.champagne)),
   ],
 );
 Widget _skeleton()=>ListView(padding:const EdgeInsets.fromLTRB(18,18,18,34),children:const [
   AdminShimmer(height:24,width:150,borderRadius:5),SizedBox(height:12),
   AdminShimmer(height:126,borderRadius:15),SizedBox(height:14),
   AdminShimmer(height:82,borderRadius:14),SizedBox(height:20),
   AdminShimmer(height:100,borderRadius:14),SizedBox(height:20),
   AdminShimmer(height:120,borderRadius:14),
 ]);
 Widget _hero(Map<String,dynamic>? p){
   final complete=p?['isProfileComplete']==true;
   final status=p?['approvalStatus']?.toString()??'Pending';
   final age=p?['dateOfBirth']==null?null:_age(p?['dateOfBirth']);
   final sub=[if(age!=null&&age>0)'$age yrs',p?['profession']?.toString(),p?['cityName']?.toString()].where((x)=>x!=null&&x.isNotEmpty).join(' · ');
   final label=p==null||!complete?'BIODATA INCOMPLETE':status=='Approved'?'PROFILE LIVE':status=='Rejected'?'CHANGES REQUESTED':'UNDER REVIEW';
   final statusColor=status=='Approved'?const Color(0xFF9CC9A7):status=='Rejected'?const Color(0xFFFFB4A8):AppPalette.champagne;
   return Container(
     padding:const EdgeInsets.all(17),
     decoration:BoxDecoration(color:AppPalette.darkMaroon,borderRadius:BorderRadius.circular(16),border:Border.all(color:AppPalette.gold.withValues(alpha:.65))),
     child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Container(width:58,height:68,decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(8),border:Border.all(color:AppPalette.gold,width:1.2)),clipBehavior:Clip.antiAlias,child:_primaryPhotoBytes!=null?Image.memory(_primaryPhotoBytes!,fit:BoxFit.cover):Center(child:Text(_initial,style:const TextStyle(color:AppPalette.darkMaroon,fontSize:25,fontWeight:FontWeight.w600)))),
         const SizedBox(width:14),
         Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
           // Mirrors DashboardPage.tsx's hero greeting eyebrow - kept only
           // here (not duplicated above the hero) so the name isn't shown twice.
           Text(_greeting,style:const TextStyle(color:AppPalette.champagne,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.4,fontFamily:'sans-serif')),
           const SizedBox(height:3),
           Text(_name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w600)),
           if(sub.isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(sub,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppPalette.champagne,fontSize:11,height:1.4,fontFamily:'sans-serif'))),
           const SizedBox(height:10),
           UserStatusPill(label:label,color:statusColor),
           if(status=='Rejected'&&(p?['rejectionReason']?.toString().isNotEmpty??false))Padding(padding:const EdgeInsets.only(top:8),child:Text('Reason: ${p?['rejectionReason']}',style:const TextStyle(color:Colors.white70,fontSize:11))),
         ])),
         if(_photos.isEmpty)IconButton(tooltip:'Add profile photo',visualDensity:VisualDensity.compact,onPressed:()=>widget.onNavigate(12),icon:const Icon(Icons.add_a_photo_outlined,color:AppPalette.champagne,size:19)),
       ]),
       // Mirrors DashboardPage.tsx's hero action buttons (Find matches / View my biodata).
       const SizedBox(height:14),
       Wrap(spacing:10,runSpacing:10,children:[
         ElevatedButton(onPressed:()=>widget.onNavigate(10),style:ElevatedButton.styleFrom(backgroundColor:AppPalette.gold,foregroundColor:AppPalette.darkMaroon),child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('Find matches'),SizedBox(width:6),Icon(Icons.arrow_forward_rounded,size:16)])),
         OutlinedButton(onPressed:()=>widget.onNavigate(11),style:OutlinedButton.styleFrom(foregroundColor:Colors.white,side:const BorderSide(color:Colors.white54)),child:const Text('View my biodata')),
       ]),
     ]),
   );
 }
 Widget _myStoryBanner(Map<String,dynamic> story){
   final date=DateTime.tryParse(story['marriedOn']?.toString()??'');
   return UserSurfaceCard(margin:const EdgeInsets.only(bottom:14),borderColor:AppPalette.gold,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('A VEDICVIVAH CELEBRATION',style:TextStyle(color:AppPalette.gold,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.4)),
     const SizedBox(height:7),
     Text('Congratulations ${story['husbandName']??''} & ${story['wifeName']??''}!',style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700,fontSize:16)),
     if((story['message']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:5),child:Text(story['message'].toString(),style:const TextStyle(color:AppPalette.secondary,fontSize:12,height:1.45))),
     // Mirrors toLocaleDateString('en-IN', { month: 'short', year: 'numeric' }), e.g. "Dec 2026".
     if(date!=null)Padding(padding:const EdgeInsets.only(top:6),child:Text(_shortMonthYear(date),style:const TextStyle(color:AppPalette.gold,fontSize:11,fontWeight:FontWeight.w600))),
   ]));
 }
 Widget _successStories()=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const UserSectionHeader(title:'VedicVivah celebrations',subtitle:'Stories of meaningful connections'),
   ..._stories.take(3).map((raw){
     final story=raw is Map?raw:<String,dynamic>{};
     final date=DateTime.tryParse(story['marriedOn']?.toString()??'');
     return UserSurfaceCard(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text('Congratulations to ${story['husbandName']??'Our members'} & ${story['wifeName']??''}!',style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700,fontSize:14)),
       if((story['message']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(story['message'].toString(),style:const TextStyle(color:AppPalette.secondary,fontSize:12))),
       if(date!=null)Padding(padding:const EdgeInsets.only(top:5),child:Text('${date.month.toString().padLeft(2,'0')}/${date.year}',style:const TextStyle(color:AppPalette.gold,fontSize:11))),
     ]));
   }),
   const SizedBox(height:6),
 ]);
 // 'Profile photo' and 'Three relative contacts' live on their own tabs, not
 // in the biodata wizard, so they still route through the generic
 // onNavigate(workspace-tab) scheme; every other missing item opens My
 // Profile / Biodata straight to its matching wizard card.
 void _openMissing(String label){
   if(label=='Profile photo'){widget.onNavigate(12);return;}
   if(label=='Three relative contacts'){widget.onNavigate(16);return;}
   final section=_bioDataSectionFor[label];
   if(section!=null&&widget.onOpenBiodataSection!=null){widget.onOpenBiodataSection!(section);}
   else{widget.onNavigate(11);}
 }
 Widget _strength(int percent,int done){
   final missing=_missingSections;final complete=missing.isEmpty;
   return UserSurfaceCard(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[const Expanded(child:Text('BIODATA STRENGTH',style:TextStyle(color:AppPalette.gold,fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.3,fontFamily:'sans-serif'))),Text('$percent%',style:const TextStyle(color:AppPalette.darkMaroon,fontSize:22,fontWeight:FontWeight.w700))]),
     const SizedBox(height:10),
     ClipRRect(borderRadius:BorderRadius.circular(5),child:TweenAnimationBuilder<double>(tween:Tween(begin:0,end:percent/100),duration:const Duration(milliseconds:600),curve:Curves.easeOutCubic,builder:(_,value,__)=>LinearProgressIndicator(value:value,minHeight:6,backgroundColor:AppPalette.champagne,color:AppPalette.maroon))),
     const SizedBox(height:8),
     // Mirrors DashboardPage.tsx's 100%-complete state: heading/subtext switch
     // to "Complete & ready" with a check confirmation instead of the chip list.
     Text(complete?'Complete & ready':'$done of ${_sections.length+3} sections complete',style:const TextStyle(color:AppPalette.ink,fontSize:13,fontWeight:FontWeight.w600,fontFamily:'sans-serif')),
     const SizedBox(height:3),
     Text(complete?'Families can see a full picture of you.':'Complete profiles receive more genuine interest.',style:const TextStyle(color:AppPalette.secondary,fontSize:11,fontFamily:'sans-serif')),
     if(complete)Padding(padding:const EdgeInsets.only(top:11),child:Row(children:const[Icon(Icons.check_circle_rounded,size:16,color:Color(0xFF356B4A)),SizedBox(width:6),Text('All sections complete',style:TextStyle(color:Color(0xFF356B4A),fontSize:12,fontWeight:FontWeight.w600))]))
     else Padding(padding:const EdgeInsets.only(top:11),child:Wrap(spacing:7,runSpacing:7,children:[
       ...missing.take(4).map((name)=>ActionChip(onPressed:()=>_openMissing(name),backgroundColor:AppPalette.background,side:const BorderSide(color:AppPalette.border),label:Text(name,style:const TextStyle(fontSize:10,color:AppPalette.darkMaroon,fontWeight:FontWeight.w600)),labelPadding:const EdgeInsets.symmetric(horizontal:2))),
       if(missing.length>4)Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Text('+ ${missing.length-4} more',style:const TextStyle(color:AppPalette.secondary,fontSize:10))),
     ])),
   ]));
 }
 Widget _stat(String title,int value,IconData icon,VoidCallback onTap,Color accent)=>Material(color:Colors.transparent,child:InkWell(
   onTap:onTap,borderRadius:BorderRadius.circular(13),
   child:Ink(decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(13),border:Border.all(color:AppPalette.border)),child:Padding(
     padding:const EdgeInsets.symmetric(horizontal:13,vertical:12),
     child:Row(children:[
       Icon(icon,size:21,color:accent),const SizedBox(width:12),
       Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
         AnimatedSwitcher(duration:const Duration(milliseconds:220),child:Text(value.toString(),key:ValueKey(value),style:const TextStyle(color:AppPalette.darkMaroon,fontSize:23,fontWeight:FontWeight.w700,height:1.05))),
         const SizedBox(height:4),Text(title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppPalette.secondary,fontSize:9,fontWeight:FontWeight.w700,letterSpacing:.45,height:1.2,fontFamily:'sans-serif')),
       ])),const Icon(Icons.arrow_forward_ios_rounded,size:12,color:AppPalette.secondary),
     ]),
   ))));
 Widget _quickActions()=>LayoutBuilder(builder:(context,constraints){
   final columns=constraints.maxWidth<350?1:2;final gap=9.0;final width=(constraints.maxWidth-gap*(columns-1))/columns;
   final actions=<({String title,IconData icon,Color color,int target})>[
     (title:'Find matches',icon:AppIcons.search,color:AppPalette.maroon,target:10),
     (title:'Edit biodata',icon:AppIcons.myProfile,color:AppPalette.gold,target:11),
     (title:'Interests',icon:AppIcons.successStories,color:const Color(0xFF9B5368),target:5),
     (title:'Messages',icon:Icons.chat_bubble_outline_rounded,color:const Color(0xFF547A78),target:13),
   ];
   return Wrap(spacing:gap,runSpacing:gap,children:actions.map((action)=>SizedBox(width:width,child:Material(color:AppPalette.surface,borderRadius:BorderRadius.circular(12),child:InkWell(
     onTap:()=>widget.onNavigate(action.target),borderRadius:BorderRadius.circular(12),
     child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:13),decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),border:Border.all(color:AppPalette.border)),child:Row(children:[
       Icon(action.icon,size:19,color:action.color),const SizedBox(width:9),Expanded(child:Text(action.title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppPalette.darkMaroon,fontSize:12,fontWeight:FontWeight.w600))),const Icon(Icons.arrow_forward_ios_rounded,size:11,color:AppPalette.secondary),
     ])),
   )))).toList());
 });
 Widget _notificationsCard(){
   // Mirrors DashboardPage.tsx: a failed fetch shows a distinct message instead
   // of silently rendering the same copy as a genuine empty result.
   if(_notificationsFailed)return _empty('Updates are unavailable right now.');
   if(_notifications.isEmpty)return _empty("You're all caught up. Review decisions and other updates appear here.");
   return UserSurfaceCard(padding:const EdgeInsets.symmetric(horizontal:14,vertical:4),child:Column(children:
     _notifications.take(4).toList().asMap().entries.map((entry){
       final x=entry.value as Map<String,dynamic>;
       return Column(children:[
         Padding(padding:const EdgeInsets.symmetric(vertical:11),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
           Icon(x['isRead']==true?Icons.notifications_none_rounded:Icons.notifications_active_outlined,size:18,color:x['isRead']==true?AppPalette.secondary:AppPalette.gold),
           const SizedBox(width:11),
           Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
             Text(x['title']?.toString()??'Update',style:const TextStyle(fontSize:13,color:AppPalette.ink,fontWeight:FontWeight.w600)),
             if((x['message']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:3),child:Text(x['message'].toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,height:1.4,color:AppPalette.secondary))),
             Padding(padding:const EdgeInsets.only(top:4),child:Text(_ago(x['createdAtUtc']),style:const TextStyle(fontSize:10,color:AppPalette.gold,fontFamily:'sans-serif'))),
           ])),
         ])),
         if(entry.key<_notifications.take(4).length-1)const Divider(height:1,color:AppPalette.border),
       ]);
     }).toList(),
   ));
 }
 Widget _shortlistCard(){
   if(_shortlistFailed)return _empty('Your shortlist is unavailable right now.');
   if(_shortlist.isEmpty)return _empty('Tap the heart on any profile to save it here for later.');
   return UserSurfaceCard(padding:const EdgeInsets.symmetric(horizontal:14,vertical:4),child:Column(children:
     _shortlist.take(4).toList().asMap().entries.map((entry){
       final x=entry.value as Map<String,dynamic>;
       final name='${x['firstName']??''} ${x['lastName']??''}'.trim();
       // Mirrors DashboardPage.tsx's list item: age suffix, and a
       // "VedicVivah member" fallback when profession/city are both empty.
       final age=x['dateOfBirth']==null?null:_age(x['dateOfBirth']);
       final nameWithAge=name.isEmpty?'VedicVivah member':(age!=null&&age>0?'$name, $age':name);
       final detail=[x['profession'],x['cityName']].where((v)=>v!=null&&v.toString().isNotEmpty).join(' · ');
       return Column(children:[
         InkWell(onTap:()=>widget.onNavigate(2),child:Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Row(children:[
           Container(width:36,height:40,alignment:Alignment.center,decoration:BoxDecoration(color:AppPalette.background,border:Border.all(color:AppPalette.border),borderRadius:BorderRadius.circular(7)),child:Text(name.isEmpty?'V':name[0].toUpperCase(),style:const TextStyle(color:AppPalette.maroon,fontWeight:FontWeight.w700))),
           const SizedBox(width:11),
           Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
             Text(nameWithAge,style:const TextStyle(fontSize:13,color:AppPalette.ink,fontWeight:FontWeight.w600)),
             Text(detail.isEmpty?'VedicVivah member':detail,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,color:AppPalette.secondary)),
           ])),const Icon(Icons.favorite_border_rounded,color:AppPalette.maroon,size:17),
         ]))),
         if(entry.key<_shortlist.take(4).length-1)const Divider(height:1,color:AppPalette.border),
       ]);
     }).toList(),
   ));
 }
 Widget _empty(String message)=>UserSurfaceCard(child:Row(children:[const Icon(Icons.auto_awesome_outlined,color:AppPalette.gold,size:19),const SizedBox(width:10),Expanded(child:Text(message,style:const TextStyle(color:AppPalette.secondary,fontSize:12,height:1.45,fontFamily:'sans-serif')))]));
 Widget _errorCard()=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.07),borderRadius:BorderRadius.circular(13),border:Border.all(color:AppPalette.error.withValues(alpha:.25))),child:Row(children:[const Icon(Icons.error_outline,color:AppPalette.error),const SizedBox(width:8),Expanded(child:Text(_error!,style:const TextStyle(color:AppPalette.error,fontSize:12))),TextButton(onPressed:_load,child:const Text('Retry'))]));
}
