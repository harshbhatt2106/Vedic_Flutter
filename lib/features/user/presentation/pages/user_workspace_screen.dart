import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/widgets/premium_select_field.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import 'user_photos_screen.dart';
import '../../../../core/storage/session_store.dart';
import 'user_contacts_mentor_screen.dart';
import 'user_profile_editor_screen.dart';
import 'payment_checkout_screen.dart';
import '../../domain/marital_status.dart';
import '../../data/chat_realtime_service.dart';

class UserWorkspaceScreen extends StatefulWidget {
  const UserWorkspaceScreen({super.key, required this.apiClient, this.initialTab = 0, this.subscriptionExpired = false, this.approvalRestricted = false, this.onSubscriptionCheck, required this.onOpenMenu, this.onWorkspaceTabChanged});
  final ApiClient apiClient;
  final int initialTab;
  final VoidCallback onOpenMenu;
  final ValueChanged<int>? onWorkspaceTabChanged;
  final bool subscriptionExpired,approvalRestricted;
  final VoidCallback? onSubscriptionCheck;
  @override
  State<UserWorkspaceScreen> createState() => _UserWorkspaceScreenState();
}
class _UserWorkspaceScreenState extends State<UserWorkspaceScreen> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  @override void initState(){super.initState();final initial=widget.approvalRestricted?1:widget.initialTab.clamp(0,8).toInt();tabs=TabController(length:9,initialIndex:initial,vsync:this)..addListener(_handleTabChange);}
  void _handleTabChange(){if(tabs.indexIsChanging)return;if(mounted)setState((){});widget.onWorkspaceTabChanged?.call(tabs.index);if(tabs.index==6)widget.onSubscriptionCheck?.call();}
  @override void didUpdateWidget(covariant UserWorkspaceScreen oldWidget){super.didUpdateWidget(oldWidget);if(widget.approvalRestricted&&tabs.index!=1){tabs.animateTo(1);}else if(oldWidget.initialTab!=widget.initialTab&&!widget.approvalRestricted){tabs.animateTo(widget.initialTab.clamp(0,8).toInt());}}
  @override void dispose(){tabs.removeListener(_handleTabChange);tabs.dispose();super.dispose();}
  Widget _tab(String kind,Widget child){
    final blocked=(widget.subscriptionExpired&&const {'discover','preferences','messages','mentor'}.contains(kind))||
      (widget.approvalRestricted&&const {'discover','preferences','messages','plans','mentor'}.contains(kind));
    if(!blocked)return child;
    final expired=widget.subscriptionExpired;
    return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Icon(Icons.lock_outline,size:42,color:AppPalette.maroon),
      const SizedBox(height:12),
      Text(expired?'Your subscription has expired.':'Your profile is awaiting approval.',textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
      const SizedBox(height:8),
      Text(expired?'Renew your plan to continue discovering profiles and messaging.':'This section becomes available after your profile is approved.',textAlign:TextAlign.center),
      if(expired)TextButton(onPressed:()=>tabs.animateTo(6),child:const Text('View plans')),
    ])));
  }
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:AppPalette.background,
    appBar:BrandAppBar(
      title:const ['Find Matches','My Profile','Photos','Partner Preferences','Messages','Support','Membership','Reference Contacts','Mentor'][tabs.index],
      leading:IconButton(tooltip:'Open navigation menu',onPressed:widget.onOpenMenu,icon:const Icon(Icons.menu_rounded,color:AppPalette.darkMaroon)),
      bottom:tabs.index==7?null:TabBar(controller:tabs,isScrollable:true,labelColor:widget.approvalRestricted?AppPalette.champagne:AppPalette.surface,unselectedLabelColor:widget.approvalRestricted?AppPalette.secondary:AppPalette.champagne,indicatorColor:AppPalette.gold,
        onTap:widget.approvalRestricted?(index){if(index!=1){tabs.animateTo(1);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Your profile is under review. Other sections unlock after approval.')));}}:null,
        tabs:const [Tab(text:'Find matches'),Tab(text:'Profile'),Tab(text:'Photos'),Tab(text:'Preferences'),Tab(text:'Messages'),Tab(text:'Support'),Tab(text:'Plans'),Tab(text:'References'),Tab(text:'Mentor')]),
    ),
    body:TabBarView(controller:tabs,physics:widget.approvalRestricted?const NeverScrollableScrollPhysics():null,children:[
      _tab('discover',_WorkspaceTab(api:widget.apiClient,kind:'discover',onOpenMenu:widget.onOpenMenu)),
      UserProfileEditorScreen(apiClient:widget.apiClient),
      UserPhotosScreen(apiClient:widget.apiClient),
      _tab('preferences',_WorkspaceTab(api:widget.apiClient,kind:'preferences',onOpenMenu:widget.onOpenMenu)),
      _tab('messages',_WorkspaceTab(api:widget.apiClient,kind:'messages',onOpenMenu:widget.onOpenMenu)),
      _WorkspaceTab(api:widget.apiClient,kind:'support',onOpenMenu:widget.onOpenMenu),
      _tab('plans',_WorkspaceTab(api:widget.apiClient,kind:'plans',onOpenMenu:widget.onOpenMenu,onGoToSupport:()=>tabs.animateTo(5))),
      UserReferencesScreen(apiClient:widget.apiClient),
      _tab('mentor',UserMentorScreen(apiClient:widget.apiClient)),
    ]),
  );
}

class _WorkspaceTab extends StatefulWidget {
  const _WorkspaceTab({required this.api,required this.kind,required this.onOpenMenu,this.onGoToSupport});
  final ApiClient api; final String kind; final VoidCallback onOpenMenu; final VoidCallback? onGoToSupport;
  @override State<_WorkspaceTab> createState()=>_WorkspaceTabState();
}
class _WorkspaceTabState extends State<_WorkspaceTab> {
  bool loading=true,working=false; String? error,notice;
  List<Map<String,dynamic>> items=[]; List<Map<String,dynamic>> connections=[]; Map<String,dynamic> data={};
  final a=TextEditingController(),b=TextEditingController(),c=TextEditingController(),d=TextEditingController(),e=TextEditingController();
  final Map<String,List<Map<String,dynamic>>> prefOptions={};
  final Set<String> _loadingPreferenceOptions={};
  final Map<String,String> _preferenceOptionErrors={};
  final Map<String,int> _preferenceOptionTokens={};
  final Map<String,TextEditingController> prefFields={for(final k in ['minHeightFeet','minHeightInches','maxHeightFeet','maxHeightInches','religionId','casteId','subCasteId','motherTongue','educationFieldId','courseId','qualificationId','occupationId','professionId','workType','minYearlyIncome','maxYearlyIncome','countryId','stateId','cityId'])k:TextEditingController()};
  bool _discoveryOptionsLoaded=false,_discoverPreferencesLoaded=false;
  final Map<String,List<Map<String,dynamic>>> discoveryOptions={};
  final Set<String> _loadingDiscoveryOptions={};
  final Map<String,String> _discoveryOptionErrors={};
  final Map<String,int> _discoveryOptionTokens={};
  final Set<String> shortlistedIds={};
  final Map<String,String> interestStatuses={};
  final Map<String,Uint8List> discoveryAvatars={};
  final Map<String,Uint8List> conversationAvatars={};
  StateSetter? _discoverModalSetState;
  String? filterValidationError;
  final Map<String,TextEditingController> filters={for(final k in ['religionId','casteId','subCasteId','preferredGender','maritalStatus','motherTongue','education','profession','minYearlyIncome','maxYearlyIncome','minHeightFeet','minHeightInches','maxHeightFeet','maxHeightInches','countryId','stateId','cityId','educationFieldId','courseId','qualificationId','occupationId','professionId','workType'])k:TextEditingController()};
  final Set<int> selectedFilterHobbyIds={},selectedFilterHabitIds={};
  final Set<int> selectedPrefHobbyIds={},selectedPrefHabitIds={};
  // Mirrors PartnerPreferencesPage.tsx: an admin-wide setting that, when on,
  // hides the Age filter entirely (age matching becomes automatic) instead
  // of letting each member pick their own age range.
  bool adminAgeGapEnabled=true;
  int discoverPage=1,totalPages=1,totalCount=0;
  String choice='',marital='';
  @override void initState(){super.initState();load();}
  @override void dispose(){for(final x in [a,b,c,d,e,...filters.values,...prefFields.values]){x.dispose();}super.dispose();}
  Future<void> load() async {
    setState(() { loading=true; error=null; });
    try {
      if(widget.kind=='discover'){
        if(!_discoverPreferencesLoaded)await _loadSavedDiscoverPreferences();
        final params=<String,String>{'pageNumber':discoverPage.toString(),'pageSize':'20'};
        for(final entry in {'search':a,'minAge':b,'maxAge':c}.entries){if(entry.value.text.trim().isNotEmpty)params[entry.key]=entry.value.text.trim();}
        for(final entry in filters.entries){
          final value=entry.value.text.trim();
          if(value.isEmpty)continue;
          // 'Any' is a UI-only sentinel meaning "no filter" (matches Web, which
          // omits the param entirely rather than sending the literal word).
          if(value=='Any')continue;
          if(entry.key=='minYearlyIncome'||entry.key=='maxYearlyIncome'){
            final lpa=num.tryParse(value);
            if(lpa!=null)params[entry.key]=(lpa*100000).round().toString();
            continue;
          }
          params[entry.key]=value;
        }
        if(selectedFilterHobbyIds.isNotEmpty)params['hobbyIds']=selectedFilterHobbyIds.join(',');
        if(selectedFilterHabitIds.isNotEmpty)params['habitIds']=selectedFilterHabitIds.join(',');
        final query=Uri(queryParameters:params).query;
        final r=await widget.api.get('/user-profile/discover?'+query,authenticated:true);
        final raw=r['data']; final list=raw is Map?raw['items']:raw;
        final next=list is List?list.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():<Map<String,dynamic>>[];
        items=next;
        totalPages=(raw is Map?(raw['totalPages'] as num?)?.toInt():null)??1;
        totalCount=(raw is Map?(raw['totalCount'] as num?)?.toInt():null)??next.length;
        if(!_discoveryOptionsLoaded){
          await _loadDiscoveryOptions();_discoveryOptionsLoaded=true;
          try{final shortlist=await widget.api.get('/shortlists',authenticated:true);final values=shortlist['data'];if(values is List){shortlistedIds.addAll(values.whereType<Map>().map((x)=>(x['shortlistedUserId']??'').toString()).where((x)=>x.isNotEmpty));}}catch(_){}
        }
        await Future.wait(next.map((profile)async{
          final userId=(profile['userId']??profile['id']??'').toString();if(userId.isEmpty)return;
          try{final status=await widget.api.get('/interests/status/$userId',authenticated:true);if(status['data']!=null)interestStatuses[userId]=status['data'].toString();}catch(_){}
          try{discoveryAvatars[userId]=await widget.api.getBytes('/user-profile/$userId/primary-photo',authenticated:true);}catch(_){}
        }));
      } else if(widget.kind=='profile'){
        final r=await widget.api.get('/user-profile',authenticated:true); final raw=r['data'];
        if(raw is Map){data=Map<String,dynamic>.from(raw);a.text=data['firstName']?.toString()??'';b.text=data['lastName']?.toString()??'';c.text=data['dateOfBirth']?.toString().split('T').first??'';d.text=data['gender']?.toString()??'';e.text=data['aboutMe']?.toString()??'';}
      } else if(widget.kind=='preferences'){
        final results=await Future.wait([
          widget.api.get('/partner-preferences',authenticated:true),
          widget.api.get('/user-profile',authenticated:true).catchError((_) => <String,dynamic>{'data':null}),
          widget.api.get('/public/discovery-settings').catchError((_) => <String,dynamic>{'data':null}),
        ]);
        final discoverySettings=results[2]['data'];
        adminAgeGapEnabled=discoverySettings is Map?discoverySettings['discoverAgeGapEnabled']!=false:true;
        final raw=results[0]['data'],profile=results[1]['data'];
        final ownGender=profile is Map?profile['gender']?.toString():'';
        final opposite=ownGender=='Male'?'Female':ownGender=='Female'?'Male':'';
        choice=raw is Map?(raw['preferredGender']?.toString()??opposite):opposite;
        if(raw is Map){data=Map<String,dynamic>.from(raw);marital=data['maritalStatus']?.toString()??'';
          final age=data['age'];if(age is Map){final min=(age['minAge'] as num?)?.toInt(),max=(age['maxAge'] as num?)?.toInt();a.text=min==21&&max==35?'':min?.toString()??'';b.text=min==21&&max==35?'':max?.toString()??'';}
          c.text=data['additionalRequirements']?.toString()??'';
          for(final group in ['height','community','career','location']){final value=data[group];if(value is Map){for(final entry in value.entries){if(prefFields.containsKey(entry.key))prefFields[entry.key]!.text=entry.value?.toString()??'';}}}final height=data['height'];if(height is Map){prefFields['minHeightFeet']!.text=height['minFeet']?.toString()??'';prefFields['minHeightInches']!.text=height['minInches']?.toString()??'';prefFields['maxHeightFeet']!.text=height['maxFeet']?.toString()??'';prefFields['maxHeightInches']!.text=height['maxInches']?.toString()??'';}
          selectedPrefHobbyIds.clear();selectedPrefHabitIds.clear();
          final lifestyle=data['lifestyle'];
          if(lifestyle is Map){
            final hobbies=lifestyle['hobbyIds'];if(hobbies is List)selectedPrefHobbyIds.addAll(hobbies.whereType<num>().map((x)=>x.toInt()));
            final habits=lifestyle['habitIds'];if(habits is List)selectedPrefHabitIds.addAll(habits.whereType<num>().map((x)=>x.toInt()));
          }
        }
        await _loadPreferenceOptions();
      } else if(widget.kind=='messages'){
        final r=await widget.api.get('/conversations',authenticated:true);final raw=r['data'];
        items=raw is List?raw.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];
        for(final c in items){
          final otherUserId=(c['otherUserId']??'').toString();if(otherUserId.isEmpty||conversationAvatars.containsKey(otherUserId))continue;
          unawaited(widget.api.getBytes('/user-profile/$otherUserId/primary-photo',authenticated:true).then((bytes){if(mounted)setState(()=>conversationAvatars[otherUserId]=bytes);}).catchError((_){}));
        }
      } else if(widget.kind=='support'){
        final r=await widget.api.get('/support/tickets',authenticated:true);final raw=r['data'];
        items=raw is List?raw.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];
      } else {
        final r=await Future.wait([widget.api.get('/subscription-plans',authenticated:true),widget.api.get('/subscription-plans/my-subscription',authenticated:true)]);
        final raw=r[0]['data'];items=raw is List?raw.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];
        final sub=r[1]['data'];data=sub is Map?Map<String,dynamic>.from(sub):{};
      }
    } catch(ex){error=ex.toString().replaceFirst('ApiException: ','');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> refresh() async { if(widget.kind=='discover'){discoverPage=1;} await load(); }
  Future<void> run(Future<void> Function() action) async {
    setState(() { working=true; error=null; notice=null; });
    try{await action();}
    catch(ex){if(mounted)setState(()=>error=ex.toString().replaceFirst('ApiException: ',''));}
    finally{if(mounted)setState(()=>working=false);}
  }
  Widget field(String label,TextEditingController controller,{int lines=1,TextInputType? keyboard})=>Padding(
    padding:const EdgeInsets.only(bottom:11),
    child:TextField(controller:controller,maxLines:lines,keyboardType:keyboard,decoration:InputDecoration(labelText:label,filled:true)));
  Widget panel(Widget child,{int delay=0})=>AdminFadeIn(delay:Duration(milliseconds:delay),child:Container(margin:const EdgeInsets.only(bottom:10),decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:AppPalette.border),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.04),blurRadius:8,offset:const Offset(0,3))]),child:Padding(padding:const EdgeInsets.all(14),child:child)));
  Widget button(String label,VoidCallback fn)=>SizedBox(width:double.infinity,child:FilledButton(onPressed:working?null:fn,child:working?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):Text(label)));
  Widget _banner(String text,Color color,IconData icon)=>Container(margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:color.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:color.withValues(alpha:.25))),child:Row(children:[Icon(icon,color:color,size:19),const SizedBox(width:9),Expanded(child:Text(text,style:TextStyle(color:color,fontSize:12)))]));
  Widget get alerts=>Column(children:[if(error!=null)_banner(error!,AppPalette.error,Icons.error_outline),if(notice!=null)_banner(notice!,const Color(0xFF287A55),AppIcons.taskDone)]);
  Widget sectionLabel(String text)=>Padding(padding:const EdgeInsets.only(top:4,bottom:6),child:Text(text,style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon,fontSize:13)));
  Widget lifestyleChips(String label,List<Map<String,dynamic>> list,Set<int> selected,{bool loading=false})=>Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600,color:AppPalette.secondary)),
    const SizedBox(height:8),
    if(loading)const AdminShimmer(height:36,borderRadius:18)
    else if(list.isEmpty)Text('No $label options are available.',style:const TextStyle(color:AppPalette.secondary,fontSize:12))
    else Wrap(spacing:8,runSpacing:8,children:list.map((x){
      final id=(x['id'] as num).toInt();final name=x['name'].toString();final isSelected=selected.contains(id);
      return FilterChip(label:Text(name),selected:isSelected,selectedColor:AppPalette.champagne,checkmarkColor:AppPalette.darkMaroon,
        onSelected:(v)=>setState((){if(v){selected.add(id);}else{selected.remove(id);}_discoverModalSetState?.call((){});}));
    }).toList()),
  ]));
  @override Widget build(BuildContext context){
    if(loading)return ListView(padding:const EdgeInsets.all(15),children: const [AdminShimmer(height:28,width:160,borderRadius:8),SizedBox(height:16),AdminShimmer(height:120,borderRadius:16),SizedBox(height:12),AdminShimmer(height:120,borderRadius:16),SizedBox(height:12),AdminShimmer(height:120,borderRadius:16)]);
    return RefreshIndicator(color:AppPalette.maroon,onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(15),children:[
      alerts,
      if(widget.kind=='discover')...discover(),
      if(widget.kind=='profile')...profile(),
      if(widget.kind=='preferences')...preferences(),
      if(widget.kind=='messages')...messages(),
      if(widget.kind=='support')...support(),
      if(widget.kind=='plans')...plans(),
    ]));
  }
  Widget filterField(String label,String key,{bool numeric=false}){
    const ids={'religionId','casteId','subCasteId','educationFieldId','courseId','qualificationId','occupationId','professionId','countryId','stateId','cityId'};
    const parentKeys=<String,String>{'casteId':'religionId','subCasteId':'casteId','courseId':'qualificationId','educationFieldId':'courseId','professionId':'occupationId','stateId':'countryId','cityId':'stateId'};
    if(ids.contains(key)){
      final list=discoveryOptions[key]??const <Map<String,dynamic>>[];
      final current=int.tryParse(filters[key]!.text);
      final value=list.any((x)=>(x['id'] as num?)?.toInt()==current)?current:null;
      final parent=parentKeys[key];
      final parentReady=parent==null||filters[parent]!.text.trim().isNotEmpty;
      return SizedBox(width:150,child:PremiumSelectField<int>(
        label:label,value:value,compact:true,enabled:parentReady,
        loading:_loadingDiscoveryOptions.contains(key),errorText:_discoveryOptionErrors[key],
        options:list.map((x)=>PremiumSelectOption<int>(value:(x['id'] as num).toInt(),label:x['name'].toString())).toList(),
        onChanged:parentReady?(v)=>_changeDiscoverFilter(key,v?.toString()):null,
        emptyText:_discoveryOptionErrors[key]??'No $label options are available.',
      ));
    }
    if(key=='motherTongue'){
      final list=discoveryOptions[key]??const <Map<String,dynamic>>[];
      final current=filters[key]!.text;
      return SizedBox(width:150,child:PremiumSelectField<String>(
        label:label,value:list.any((x)=>x['name']?.toString()==current)?current:null,compact:true,
        loading:_loadingDiscoveryOptions.contains(key),errorText:_discoveryOptionErrors[key],
        options:list.map((x)=>PremiumSelectOption<String>(value:x['name'].toString(),label:x['name'].toString())).toList(),
        onChanged:(v)=>_changeDiscoverFilter(key,v),
        emptyText:_discoveryOptionErrors[key]??'No mother tongue options are available.',
      ));
    }
    if(key=='preferredGender'||key=='maritalStatus'){
      final choices=key=='preferredGender'?['Male','Female','Any']:[...kMaritalStatusOptions,'Any'];
      final current=filters[key]!.text;
      return SizedBox(width:150,child:PremiumSelectField<String>(
        label:label,value:choices.contains(current)?current:null,compact:true,
        options:choices.map((x)=>PremiumSelectOption<String>(value:x,label:kMaritalStatusLabels[x]??x)).toList(),
        onChanged:(v)=>_changeDiscoverFilter(key,v),
      ));
    }
    return SizedBox(width:150,child:TextField(controller:filters[key],keyboardType:numeric?TextInputType.number:TextInputType.text,decoration:InputDecoration(labelText:label,filled:true,isDense:true)));
  }
  Future<void> _loadSavedDiscoverPreferences({bool force=false})async{
    if(_discoverPreferencesLoaded&&!force)return;
    if(force){for(final controller in [a,b,c,...filters.values]){controller.clear();}selectedFilterHobbyIds.clear();selectedFilterHabitIds.clear();}
    try{
      final results=await Future.wait([
        widget.api.get('/partner-preferences',authenticated:true),
        widget.api.get('/user-profile',authenticated:true).catchError((_) => <String,dynamic>{'data':null}),
      ]);
      final pref=results[0]['data'],profile=results[1]['data'];
      final ownGender=profile is Map?profile['gender']?.toString():'';
      final opposite=ownGender=='Male'?'Female':ownGender=='Female'?'Male':'';
      final values=pref is Map?Map<String,dynamic>.from(pref):<String,dynamic>{};
      filters['preferredGender']!.text=values['preferredGender']?.toString()??opposite;
      filters['maritalStatus']!.text=values['maritalStatus']?.toString()??'';
      final age=values['age'];
      if(age is Map){final min=(age['minAge'] as num?)?.toInt(),max=(age['maxAge'] as num?)?.toInt();if(!(min==21&&max==35)){b.text=min?.toString()??'';c.text=max?.toString()??'';}}
      final height=values['height'];
      if(height is Map){filters['minHeightFeet']!.text=height['minFeet']?.toString()??'';filters['minHeightInches']!.text=height['minInches']?.toString()??'';filters['maxHeightFeet']!.text=height['maxFeet']?.toString()??'';filters['maxHeightInches']!.text=height['maxInches']?.toString()??'';}
      final community=values['community'];
      if(community is Map){for(final key in ['religionId','casteId','subCasteId','motherTongue']){filters[key]!.text=community[key]?.toString()??'';}}
      final career=values['career'];
      if(career is Map){
        for(final key in ['educationFieldId','courseId','qualificationId','occupationId','professionId','workType']){filters[key]!.text=career[key]?.toString()??'';}
        // Stored/sent in rupees; displayed in LPA to match Web's "(LPA)" fields.
        for(final key in ['minYearlyIncome','maxYearlyIncome']){final rupees=(career[key] as num?);filters[key]!.text=rupees==null?'':(rupees/100000).toString();}
      }
      final location=values['location'];
      if(location is Map){for(final key in ['countryId','stateId','cityId']){filters[key]!.text=location[key]?.toString()??'';}}
      final lifestyle=values['lifestyle'];
      if(lifestyle is Map){
        final hobbies=lifestyle['hobbyIds'];if(hobbies is List){selectedFilterHobbyIds.clear();selectedFilterHobbyIds.addAll(hobbies.whereType<num>().map((x)=>x.toInt()));}
        final habits=lifestyle['habitIds'];if(habits is List){selectedFilterHabitIds.clear();selectedFilterHabitIds.addAll(habits.whereType<num>().map((x)=>x.toInt()));}
      }
    }catch(_){}
    _discoverPreferencesLoaded=true;
  }
  Future<void> _fetchDiscoverOptions(String key,String path,{bool showLoading=false})async{
    final token=(_discoveryOptionTokens[key]??0)+1;_discoveryOptionTokens[key]=token;
    if(showLoading&&mounted)setState(()=>_loadingDiscoveryOptions.add(key));
    if(showLoading)_discoveryOptionErrors.remove(key);
    try{
      final r=await widget.api.get(path,authenticated:true);
      if(_discoveryOptionTokens[key]!=token)return;
      final d=r['data'];
      discoveryOptions[key]=d is List?d.whereType<Map>().map((raw){final x=Map<String,dynamic>.from(raw);if(path.contains('/locations/countries'))return {'id':x['countryId'],'name':x['countryName']};if(path.contains('/locations/states'))return {'id':x['stateId'],'name':x['stateName']};if(path.contains('/locations/cities'))return {'id':x['cityId'],'name':x['cityName']};return x;}).toList():[];
      _discoveryOptionErrors.remove(key);
    }catch(error){
      if(_discoveryOptionTokens[key]==token){discoveryOptions[key]=[];_discoveryOptionErrors[key]=error.toString().replaceFirst('ApiException: ','');}
    }finally{
      if(_discoveryOptionTokens[key]==token&&mounted){
        _loadingDiscoveryOptions.remove(key);
        if(showLoading){setState((){});_discoverModalSetState?.call((){});}
      }
    }
  }
  Future<void> _loadDiscoveryOptions()async{
    for(final e in {'religionId':'/reference-data/religions','motherTongue':'/reference-data/mother-tongues','qualificationId':'/reference-data/qualifications','occupationId':'/reference-data/occupations','countryId':'/locations/countries','hobbyIds':'/reference-data/hobbies','habitIds':'/reference-data/habits'}.entries){await _fetchDiscoverOptions(e.key,e.value);}
    final religion=int.tryParse(filters['religionId']!.text),caste=int.tryParse(filters['casteId']!.text),qualification=int.tryParse(filters['qualificationId']!.text),course=int.tryParse(filters['courseId']!.text),occupation=int.tryParse(filters['occupationId']!.text),country=int.tryParse(filters['countryId']!.text),state=int.tryParse(filters['stateId']!.text);
    if(religion!=null)await _fetchDiscoverOptions('casteId','/reference-data/castes?religionId=$religion');
    if(caste!=null)await _fetchDiscoverOptions('subCasteId','/reference-data/sub-castes?casteId=$caste');
    if(qualification!=null)await _fetchDiscoverOptions('courseId','/reference-data/courses?qualificationId=$qualification');
    if(course!=null)await _fetchDiscoverOptions('educationFieldId','/reference-data/education-fields?courseId=$course');
    if(occupation!=null)await _fetchDiscoverOptions('professionId','/reference-data/professions?occupationId=$occupation');
    if(country!=null)await _fetchDiscoverOptions('stateId','/locations/states?countryId=$country');
    if(state!=null)await _fetchDiscoverOptions('cityId','/locations/cities?stateId=$state');
  }
  Future<void> _changeDiscoverFilter(String key,String? value)async{
    const clear={'religionId':['casteId','subCasteId'],'casteId':['subCasteId'],'qualificationId':['courseId','educationFieldId'],'courseId':['educationFieldId'],'occupationId':['professionId'],'countryId':['stateId','cityId'],'stateId':['cityId']};
    const next=<String,String>{'religionId':'casteId','casteId':'subCasteId','qualificationId':'courseId','courseId':'educationFieldId','occupationId':'professionId','countryId':'stateId','stateId':'cityId'};
    final child=next[key];
    setState((){
      filters[key]!.text=value??'';
      for(final dependent in clear[key]??const <String>[]){
        filters[dependent]!.clear();discoveryOptions[dependent]=[];_discoveryOptionErrors.remove(dependent);
        _loadingDiscoveryOptions.remove(dependent);
        _discoveryOptionTokens[dependent]=(_discoveryOptionTokens[dependent]??0)+1;
      }
      if(value!=null&&child!=null)_loadingDiscoveryOptions.add(child);
    });
    _discoverModalSetState?.call((){});
    final id=int.tryParse(value??'');
    if(child!=null&&id!=null){
      final route=switch(key){'religionId'=>'/reference-data/castes?religionId=$id','casteId'=>'/reference-data/sub-castes?casteId=$id','qualificationId'=>'/reference-data/courses?qualificationId=$id','courseId'=>'/reference-data/education-fields?courseId=$id','occupationId'=>'/reference-data/professions?occupationId=$id','countryId'=>'/locations/states?countryId=$id',_=>'/locations/cities?stateId=$id'};
      await _fetchDiscoverOptions(child,route,showLoading:true);
    }
  }
  String? validateDiscoverFilters(){
    final minAge=b.text.trim().isEmpty?null:int.tryParse(b.text.trim());
    final maxAge=c.text.trim().isEmpty?null:int.tryParse(c.text.trim());
    if(b.text.trim().isNotEmpty&&minAge==null||c.text.trim().isNotEmpty&&maxAge==null)return 'Enter valid minimum and maximum ages.';
    if((minAge!=null&&minAge<18)||(maxAge!=null&&maxAge<18))return 'Age must be 18 or above.';
    if(minAge!=null&&maxAge!=null&&minAge>maxAge)return 'Minimum age cannot exceed maximum age.';
    final minIncome=filters['minYearlyIncome']!.text.trim().isEmpty?null:num.tryParse(filters['minYearlyIncome']!.text.trim());
    final maxIncome=filters['maxYearlyIncome']!.text.trim().isEmpty?null:num.tryParse(filters['maxYearlyIncome']!.text.trim());
    if(filters['minYearlyIncome']!.text.trim().isNotEmpty&&minIncome==null||filters['maxYearlyIncome']!.text.trim().isNotEmpty&&maxIncome==null)return 'Enter valid yearly income values.';
    if(minIncome!=null&&maxIncome!=null&&minIncome>maxIncome)return 'Minimum income cannot exceed maximum income.';
    int? feet(String key)=>filters[key]!.text.trim().isEmpty?null:int.tryParse(filters[key]!.text.trim());
    int? inches(String key)=>filters[key]!.text.trim().isEmpty?null:int.tryParse(filters[key]!.text.trim());
    for(final key in ['minHeightFeet','maxHeightFeet']){final value=feet(key);if(filters[key]!.text.trim().isNotEmpty&&(value==null||value<4||value>7))return 'Height in feet must be between 4 and 7.';}
    for(final key in ['minHeightInches','maxHeightInches']){final value=inches(key);if(filters[key]!.text.trim().isNotEmpty&&(value==null||value<0||value>11))return 'Height inches must be between 0 and 11.';}
    final minTotal=feet('minHeightFeet')==null?null:feet('minHeightFeet')!*12+(inches('minHeightInches')??0);
    final maxTotal=feet('maxHeightFeet')==null?null:feet('maxHeightFeet')!*12+(inches('maxHeightInches')??0);
    if(minTotal!=null&&maxTotal!=null&&minTotal>maxTotal)return 'Minimum height cannot exceed maximum height.';
    return null;
  }
  Future<void> clearDiscoverFilters()async{
    for(final controller in [a,b,c,...filters.values]){controller.clear();}
    selectedFilterHobbyIds.clear();selectedFilterHabitIds.clear();
    filterValidationError=null;discoverPage=1;items=[];await load();
  }
  int get activeDiscoverFilterCount=>[a,b,c,...filters.values].where((x)=>x.text.trim().isNotEmpty).length+(selectedFilterHobbyIds.isNotEmpty?1:0)+(selectedFilterHabitIds.isNotEmpty?1:0);
  Future<void> openDiscoverFilters()async{
    filterValidationError=null;
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,useSafeArea:true,backgroundColor:AppPalette.background,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState){
      _discoverModalSetState=setModalState;
      return Padding(padding:EdgeInsets.fromLTRB(16,16,16,MediaQuery.of(ctx).viewInsets.bottom+16),child:SizedBox(height:MediaQuery.of(ctx).size.height*.82,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Expanded(child:Text('Filter matches',style:TextStyle(fontSize:20,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))),IconButton(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close,color:AppPalette.darkMaroon))]),
        Expanded(child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          field('Name or keyword',a),
          Row(children:[Expanded(child:field('Minimum age',b,keyboard:TextInputType.number)),const SizedBox(width:8),Expanded(child:field('Maximum age',c,keyboard:TextInputType.number))]),
          const Text('Religion & community',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon)),
          Wrap(spacing:8,runSpacing:8,children:[filterField('Religion','religionId'),filterField('Caste','casteId'),filterField('Sub-caste','subCasteId'),filterField('Mother tongue','motherTongue')]),
          const SizedBox(height:10),const Text('Personal preferences',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon)),
          Wrap(spacing:8,runSpacing:8,children:[filterField('Preferred gender','preferredGender'),filterField('Marital status','maritalStatus'),filterField('Min height feet','minHeightFeet',numeric:true),filterField('Min height inches','minHeightInches',numeric:true),filterField('Max height feet','maxHeightFeet',numeric:true),filterField('Max height inches','maxHeightInches',numeric:true)]),
          const SizedBox(height:10),const Text('Education & career',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon)),
          Wrap(spacing:8,runSpacing:8,children:[filterField('Education field','educationFieldId'),filterField('Course','courseId'),filterField('Qualification','qualificationId'),filterField('Work type','occupationId'),filterField('Occupation','professionId'),filterField('Education','education'),filterField('Profession text','profession'),filterField('Work type text','workType'),filterField('Min yearly income (LPA)','minYearlyIncome',numeric:true),filterField('Max yearly income (LPA)','maxYearlyIncome',numeric:true)]),
          TextButton.icon(onPressed:()async{await _loadSavedDiscoverPreferences(force:true);setModalState((){});},icon:const Icon(Icons.refresh,color:Color(0xFFB68A55)),label:const Text('Use saved preferences')),
          const SizedBox(height:10),const Text('Location',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon)),
          Wrap(spacing:8,runSpacing:8,children:[filterField('Country','countryId'),filterField('State','stateId'),filterField('City','cityId')]),
          const SizedBox(height:10),const Text('Hobbies & habits',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon)),
          lifestyleChips('Hobbies',discoveryOptions['hobbyIds']??const [],selectedFilterHobbyIds,loading:_loadingDiscoveryOptions.contains('hobbyIds')),
          lifestyleChips('Habits',discoveryOptions['habitIds']??const [],selectedFilterHabitIds,loading:_loadingDiscoveryOptions.contains('habitIds')),
        ]))),
        if(filterValidationError!=null)Padding(padding:const EdgeInsets.only(bottom:8),child:Text(filterValidationError!,style:const TextStyle(color:AppPalette.error))),
        Row(children:[
          Expanded(child:OutlinedButton(onPressed:(){Navigator.pop(ctx);clearDiscoverFilters();},child:const Text('Clear all'))),
          const SizedBox(width:10),
          Expanded(child:FilledButton(onPressed:(){final issue=validateDiscoverFilters();if(issue!=null){setModalState(()=>filterValidationError=issue);return;}Navigator.pop(ctx);discoverPage=1;load();},child:const Text('Apply filters'))),
        ]),
      ])));
    }));
    _discoverModalSetState=null;
  }
  List<Widget> discover()=>[
    panel(Row(children:[
      const Icon(AppIcons.search,size:18,color:AppPalette.gold),const SizedBox(width:8),
      const Expanded(child:Text('Find profiles that match your preferences.',style:TextStyle(color:AppPalette.secondary,fontSize:12))),
      OutlinedButton.icon(onPressed:working?null:openDiscoverFilters,icon:const Icon(Icons.tune,size:16,color:Color(0xFF8B6A9A)),label:Text(activeDiscoverFilterCount==0?'Filters':'Filters ($activeDiscoverFilterCount)')),
    ])),
    if(items.isEmpty)panel(Column(children:[const Icon(Icons.search_off_rounded,size:36,color:AppPalette.gold),const SizedBox(height:8),const Text('No profiles found. Complete your profile and try again.',textAlign:TextAlign.center)])),
    // Matches PartnerPreferencesPage.tsx's results heading exactly ("X profiles"),
    // the live /preferences page — not the unused DiscoverPage.tsx, whose
    // "X verified profiles found" copy doesn't actually ship.
    if(items.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:8),child:Text('$totalCount ${totalCount==1?'profile':'profiles'} · verified by VedicVivah',style:const TextStyle(color:AppPalette.secondary,fontSize:12))),
    if(totalPages>1)Padding(padding:const EdgeInsets.only(bottom:10),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      OutlinedButton(onPressed:working||discoverPage<=1?null:(){discoverPage--;load();},child:const Text('Previous')),
      Text('Page $discoverPage of $totalPages',style:const TextStyle(color:AppPalette.secondary)),
      FilledButton(onPressed:working||discoverPage>=totalPages?null:(){discoverPage++;load();},child:const Text('Next')),
    ])),
    ...items.asMap().entries.map((entry){
       final p=entry.value;
       final id=(p['userId']??p['id']??'').toString();
       final name=(''+(p['firstName']??'').toString()+' '+(p['lastName']??'').toString()).trim();
       final details=[p['profession'],p['education'],p['cityName'],p['religionName'],p['casteName']].where((x)=>x!=null&&x.toString().isNotEmpty).join(' · ');
       final status=interestStatuses[id]??'';final avatar=discoveryAvatars[id];
       final shortlisted=shortlistedIds.contains(id);
       return AdminFadeIn(delay:Duration(milliseconds:25*entry.key),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Row(children:[
           Stack(clipBehavior:Clip.none,children:[
             Container(width:50,height:50,decoration:BoxDecoration(shape:BoxShape.circle,gradient:avatar==null?const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]):null),clipBehavior:Clip.antiAlias,child:avatar==null?Center(child:Text(name.isEmpty?'V':name[0].toUpperCase(),style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700,fontSize:18))):Image.memory(avatar,fit:BoxFit.cover)),
             // Every Discover result is an approved, visible profile, so Web
             // shows this badge unconditionally on every card (DiscoverPage.tsx).
             Positioned(right:-2,bottom:-2,child:Container(padding:const EdgeInsets.all(2),decoration:const BoxDecoration(shape:BoxShape.circle,color:AppPalette.surface),child:const Icon(Icons.check_circle,size:15,color:Color(0xFF287A55)))),
           ]),
           const SizedBox(width:10),
           Expanded(child:Text(name.isEmpty?'VedicVivah member':name,style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon,fontSize:16))),
           if(status.isNotEmpty)Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:(status=='Accepted'?const Color(0xFF287A55):AppPalette.gold).withValues(alpha:.12),borderRadius:BorderRadius.circular(20)),child:Text(status,style:TextStyle(fontSize:10,fontWeight:FontWeight.w700,color:status=='Accepted'?const Color(0xFF287A55):AppPalette.gold))),
         ]),
         if(details.isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(details,style:const TextStyle(color:AppPalette.secondary,fontSize:12))),
         if((p['aboutMe']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(p['aboutMe'].toString(),maxLines:2,overflow:TextOverflow.ellipsis)),
         const SizedBox(height:6),
         TextButton.icon(onPressed:working||id.isEmpty?null:()=>_viewProfile(id),icon:const Icon(Icons.person_search,size:16,color:Color(0xFF477F91)),label:const Text('View full profile')),
         Row(children:[
           Expanded(child:OutlinedButton.icon(onPressed:working||id.isEmpty?null:()=>_toggleShortlist(id),icon:Icon(shortlisted?Icons.favorite_rounded:Icons.favorite_border_rounded,size:15,color:AppPalette.maroon),label:Text(shortlisted?'Remove shortlist':'Shortlist'))),
           const SizedBox(width:8),
           Expanded(child:FilledButton.icon(onPressed:working||id.isEmpty||status=='Pending'||status=='Accepted'?null:()=>_sendInterest(id,name),icon:const Icon(Icons.favorite,size:15,color:Color(0xFFAD5B79)),label:Text(status=='Accepted'?'Connected':status=='Pending'?'Interest sent':'Send interest'))),
         ]),
         Wrap(spacing:4,children:[
           TextButton.icon(onPressed:working||id.isEmpty?null:()=>_report(id),icon:const Icon(Icons.flag_outlined,size:14,color:AppPalette.secondary),label:const Text('Report',style:TextStyle(color:AppPalette.secondary))),
           TextButton.icon(onPressed:working||id.isEmpty?null:()=>_block(id),icon:const Icon(Icons.block,size:14,color:AppPalette.error),label:const Text('Block',style:TextStyle(color:AppPalette.error))),
         ]),
       ])));
     }),
  ];
  Future<void> _viewProfile(String userId) async {
    try{
      setState(()=>working=true);
      final response=await widget.api.get('/user-profile/$userId',authenticated:true);
      final p=response['data'] is Map?Map<String,dynamic>.from(response['data']):<String,dynamic>{};
      var accepted=false;
      try{final status=await widget.api.get('/interests/status/$userId',authenticated:true);accepted=status['data']?.toString()=='Accepted';}catch(_){}
      final photoBytes=<Uint8List>[];
      if(accepted){
        try{
          final photoResponse=await widget.api.get('/user-profile/$userId/photos',authenticated:true);
          final list=photoResponse['data'];
          if(list is List){
            for(final item in list.whereType<Map>()){
              final photoId=item['id']?.toString()??'';
              if(photoId.isEmpty)continue;
              try{photoBytes.add(await widget.api.getBytes('/user-profile/$userId/photos/$photoId/content',authenticated:true));}catch(_){}
            }
          }
        }catch(_){}
      }
      if(!mounted)return;
      final dob=DateTime.tryParse(p['dateOfBirth']?.toString()??'');
      String age='';if(dob!=null){final now=DateTime.now();var years=now.year-dob.year;if(now.month<dob.month||(now.month==dob.month&&now.day<dob.day))years--;age='$years years';}
      await showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.all(18),child:SizedBox(height:MediaQuery.of(ctx).size.height*.82,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          IconButton(tooltip:'Open navigation menu',onPressed:(){Navigator.pop(ctx);WidgetsBinding.instance.addPostFrameCallback((_)=>widget.onOpenMenu());},icon:const Icon(Icons.menu_rounded,color:AppPalette.maroon)),
          Expanded(child:Text('${p['firstName']??'VedicVivah'} ${p['lastName']??'member'}',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))),
          IconButton(tooltip:'Close profile details',onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close,color:AppPalette.darkMaroon)),
        ]),
        const SizedBox(height:10),
        Expanded(child:ListView(children:[
          if(photoBytes.isNotEmpty)SizedBox(height:190,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:photoBytes.length,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(context,index)=>ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.memory(photoBytes[index],width:150,height:180,fit:BoxFit.cover)))),
          if(accepted&&photoBytes.isEmpty)const Text('No profile photos available.'),
          if(!accepted)const Text('Profile photos become available after the interest is accepted.',style:TextStyle(color:AppPalette.secondary)),
          ...<String,String>{'Age':age,'Gender':p['gender']?.toString()??'','Time of birth':p['timeOfBirth']?.toString()??'','Birth place':p['birthPlace']?.toString()??'','Disability':p['disabilityStatus']==true?'Yes':'No','Disability details':p['disabilityDetails']?.toString()??'','Religion':p['religionName']?.toString()??'','Caste':p['casteName']?.toString()??'','Sub-caste':p['subCasteName']?.toString()??'','Mother tongue':p['motherTongue']?.toString()??'','Education':p['education']?.toString()??'','Course':p['course']?.toString()??'','Qualification':p['qualification']?.toString()??'','Occupation':p['occupation']?.toString()??'','Profession':p['profession']?.toString()??'','Work type':p['workType']?.toString()??'','Yearly income':p['yearlyIncome']?.toString()??'','Height':p['heightFeet']==null?'':'${p['heightFeet']} ft ${p['heightInches']??0} in','Weight':p['weight']?.toString()??'','Marital status':p['maritalStatus']?.toString()??'','Father':p['fatherName']?.toString()??'','Mother':p['motherName']?.toString()??'','Brother':p['brother']?.toString()??'','Sister':p['sister']?.toString()??'','Married brothers':p['marriedBrotherCount']?.toString()??'','Married sisters':p['marriedSisterCount']?.toString()??'','Nanaji':p['nanajiName']?.toString()??'','Mosal surname':p['mosalSurname']?.toString()??'','Country':p['countryName']?.toString()??'','State':p['stateName']?.toString()??'','Location':p['cityName']?.toString()??'','Pin code':p['pinCode']?.toString()??'','Native place':p['nativePlace']?.toString()??'','Area':p['area']?.toString()??'','Residence type':p['residenceType']?.toString()??'','Area (sq.ft.)':p['areaInSqFt']?.toString()??'','Rooms':p['roomCount']?.toString()??'','About':p['aboutMe']?.toString()??''}.entries.where((e)=>e.value.isNotEmpty).map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Text('${e.key}: ${e.value}'))),
        ])),
        SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))),
      ])))));
    }catch(e){if(mounted)setState(()=>error=e.toString().replaceFirst('ApiException: ',''));}
    finally{if(mounted)setState(()=>working=false);}
  }
  Future<void> _toggleShortlist(String userId)async{
    await run(()async{
      if(shortlistedIds.contains(userId)){await widget.api.delete('/shortlists/$userId',authenticated:true);shortlistedIds.remove(userId);setState(()=>notice='Profile removed from shortlist.');}
      else{await widget.api.post('/shortlists/$userId',body:{},authenticated:true);shortlistedIds.add(userId);setState(()=>notice='Profile added to shortlist.');}
    });
  }
  Future<void> _sendInterest(String userId,String displayName)async{
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Send interest?'),content:Text('Send an interest to $displayName?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Send interest'))]));
    if(confirmed!=true)return;
    await run(()async{await widget.api.post('/interests/$userId',body:{},authenticated:true);interestStatuses[userId]='Pending';setState(()=>notice='Interest sent successfully.');});
  }
  Future<void> _report(String userId) async {
    final reason=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Report profile'),content:TextField(controller:reason,maxLength:2000,maxLines:4,decoration:const InputDecoration(hintText:'Describe the issue in detail (at least 10 characters).')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Submit report'))]));
    if(ok==true){
      await run(()async{final value=reason.text.trim();if(value.length<10)throw Exception('Please provide at least 10 characters of detail.');await widget.api.post('/reports/'+userId,body:{'reason':value},authenticated:true);setState(()=>notice='Report submitted.');});
    }
    reason.dispose();
  }
  Future<void> _block(String userId) async {
    const reasons=['Not interested','Inappropriate content','Harassment or abusive behavior','Fake or suspicious profile','Other'];
    String selected=reasons.first;
    final reason=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Block profile'),content:Column(mainAxisSize:MainAxisSize.min,children:[const Text('You will no longer see this profile in your matches.'),const SizedBox(height:12),PremiumSelectField<String>(label:'Reason',value:selected,options:reasons.map((x)=>PremiumSelectOption<String>(value:x,label:x)).toList(),onChanged:(v)=>setDialog(()=>selected=v??selected))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,selected),child:const Text('Block'))])));
    if(reason==null)return;
    await run(()async{await widget.api.post('/blocks/'+userId,body:{'reason':reason},authenticated:true);setState(()=>notice='Profile blocked.');await load();});
  }
  List<Widget> profile()=>[
    panel(Column(children:[
      field('First name',a),field('Last name',b),field('Date of birth (YYYY-MM-DD)',c),field('Gender',d),field('About me',e,lines:4),
      button('Save personal information',()=>run(()async{
        final r=await widget.api.patch('/user-profile/personal',body:{'personal':{'firstName':a.text.trim(),'lastName':b.text.trim().isEmpty?null:b.text.trim(),'dateOfBirth':c.text.trim(),'gender':d.text.trim(),'timeOfBirth':data['timeOfBirth'],'birthPlace':data['birthPlace'],'birthCountryId':data['birthCountryId'],'birthStateId':data['birthStateId'],'birthCityId':data['birthCityId'],'disabilityStatus':data['disabilityStatus']??false,'disabilityDetails':data['disabilityDetails']},'physical':null,'rowVersion':data['rowVersion']},authenticated:true);
        if(r['success']==false)throw Exception(r['message']??'Unable to save.');
        setState(()=>notice='Personal information saved.');await load();
      })),
      const SizedBox(height:8),
      button('Save About Me',()=>run(()async{await widget.api.patch('/user-profile/about',body:{'aboutMe':e.text.trim(),'rowVersion':data['rowVersion']},authenticated:true);setState(()=>notice='About Me saved.');await load();})),
      const SizedBox(height:8),
      Text('Profile status: '+(data['approvalStatus']??'Unknown').toString()),
      // Visibility is admin-only (the backend's /user-profile/visibility
      // endpoint is disabled) — shown read-only, with no user-facing toggle.
      Text('Visibility: '+(data['visibilityStatus']??'Unknown').toString()),
      button('Submit for review',()=>run(()async{await widget.api.post('/user-profile/submit-for-review',body:{},authenticated:true);setState(()=>notice='Profile submitted for review.');await load();})),
    ])),
  ];
  Widget prefField(String label,String key){
    if(key=='motherTongue'){
      final list=prefOptions[key]??const <Map<String,dynamic>>[];final current=prefFields[key]!.text;
      return Padding(padding:const EdgeInsets.only(bottom:8),child:PremiumSelectField<String>(
        label:label,value:list.any((x)=>x['name']?.toString()==current)?current:null,
        loading:_loadingPreferenceOptions.contains(key),errorText:_preferenceOptionErrors[key],
        options:list.map((x)=>PremiumSelectOption<String>(value:x['name'].toString(),label:x['name'].toString())).toList(),
        onChanged:(v)=>setState(()=>prefFields[key]!.text=v??''),
        emptyText:_preferenceOptionErrors[key]??'No mother tongue options are available.',
      ));
    }
    const ids={'religionId','casteId','subCasteId','educationFieldId','courseId','qualificationId','occupationId','professionId','countryId','stateId','cityId'};
    if(!ids.contains(key))return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:prefFields[key],keyboardType:key.contains('Income')?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,decoration:InputDecoration(labelText:label,filled:true)));
    const parentKeys=<String,String>{'casteId':'religionId','subCasteId':'casteId','courseId':'qualificationId','educationFieldId':'courseId','professionId':'occupationId','stateId':'countryId','cityId':'stateId'};
    final parent=parentKeys[key];
    final parentReady=parent==null||prefFields[parent]!.text.trim().isNotEmpty;
    final list=prefOptions[key]??const <Map<String,dynamic>>[];final current=int.tryParse(prefFields[key]!.text);final value=list.any((x)=>(x['id'] as num?)?.toInt()==current)?current:null;
    return Padding(padding:const EdgeInsets.only(bottom:8),child:PremiumSelectField<int>(
      label:label,value:value,enabled:parentReady,loading:_loadingPreferenceOptions.contains(key),errorText:_preferenceOptionErrors[key],
      options:list.map((x)=>PremiumSelectOption<int>(value:(x['id'] as num).toInt(),label:x['name'].toString())).toList(),
      onChanged:parentReady?(v)=>_changePreferenceOption(key,v):null,
      emptyText:_preferenceOptionErrors[key]??'No $label options are available.',
    ));
  }
  Future<void> _fetchPrefOptions(String key,String path,{bool showLoading=false})async{
    final token=(_preferenceOptionTokens[key]??0)+1;_preferenceOptionTokens[key]=token;
    if(showLoading&&mounted)setState(()=>_loadingPreferenceOptions.add(key));
    if(showLoading)_preferenceOptionErrors.remove(key);
    try{
      final r=await widget.api.get(path,authenticated:true);
      if(_preferenceOptionTokens[key]!=token)return;
      final d=r['data'];
      prefOptions[key]=d is List?d.whereType<Map>().map((raw){final x=Map<String,dynamic>.from(raw);if(path.contains('/locations/countries'))return {'id':x['countryId'],'name':x['countryName']};if(path.contains('/locations/states'))return {'id':x['stateId'],'name':x['stateName']};if(path.contains('/locations/cities'))return {'id':x['cityId'],'name':x['cityName']};return x;}).toList():[];
      _preferenceOptionErrors.remove(key);
    }catch(error){
      if(_preferenceOptionTokens[key]==token){prefOptions[key]=[];_preferenceOptionErrors[key]=error.toString().replaceFirst('ApiException: ','');}
    }finally{
      if(_preferenceOptionTokens[key]==token&&mounted){
        _loadingPreferenceOptions.remove(key);
        if(showLoading)setState((){});
      }
    }
  }
  Future<void> _loadPreferenceOptions()async{
    final base=<String,String>{'religionId':'/reference-data/religions','motherTongue':'/reference-data/mother-tongues','qualificationId':'/reference-data/qualifications','occupationId':'/reference-data/occupations','countryId':'/locations/countries','hobbyIds':'/reference-data/hobbies','habitIds':'/reference-data/habits'};
    for(final e in base.entries){await _fetchPrefOptions(e.key,e.value);}
    final religion=int.tryParse(prefFields['religionId']!.text),caste=int.tryParse(prefFields['casteId']!.text),qualification=int.tryParse(prefFields['qualificationId']!.text),course=int.tryParse(prefFields['courseId']!.text),occupation=int.tryParse(prefFields['occupationId']!.text),country=int.tryParse(prefFields['countryId']!.text),state=int.tryParse(prefFields['stateId']!.text);
    if(religion!=null)await _fetchPrefOptions('casteId','/reference-data/castes?religionId=$religion');
    if(caste!=null)await _fetchPrefOptions('subCasteId','/reference-data/sub-castes?casteId=$caste');
    if(qualification!=null)await _fetchPrefOptions('courseId','/reference-data/courses?qualificationId=$qualification');
    if(course!=null)await _fetchPrefOptions('educationFieldId','/reference-data/education-fields?courseId=$course');
    if(occupation!=null)await _fetchPrefOptions('professionId','/reference-data/professions?occupationId=$occupation');
    if(country!=null)await _fetchPrefOptions('stateId','/locations/states?countryId=$country');
    if(state!=null)await _fetchPrefOptions('cityId','/locations/cities?stateId=$state');
  }
  Future<void> _changePreferenceOption(String key,int? value)async{
    const clear={'religionId':['casteId','subCasteId'],'casteId':['subCasteId'],'qualificationId':['courseId','educationFieldId'],'courseId':['educationFieldId'],'occupationId':['professionId'],'countryId':['stateId','cityId'],'stateId':['cityId']};
    const next=<String,String>{'religionId':'casteId','casteId':'subCasteId','qualificationId':'courseId','courseId':'educationFieldId','occupationId':'professionId','countryId':'stateId','stateId':'cityId'};
    final child=next[key];
    setState((){
      prefFields[key]!.text=value?.toString()??'';
      for(final dependent in clear[key]??const <String>[]){
        prefFields[dependent]!.clear();prefOptions[dependent]=[];_preferenceOptionErrors.remove(dependent);
        _loadingPreferenceOptions.remove(dependent);
        _preferenceOptionTokens[dependent]=(_preferenceOptionTokens[dependent]??0)+1;
      }
      if(value!=null&&child!=null)_loadingPreferenceOptions.add(child);
    });
    if(value==null)return;
    if(child!=null){
      final route=switch(key){'religionId'=>'/reference-data/castes?religionId=$value','casteId'=>'/reference-data/sub-castes?casteId=$value','qualificationId'=>'/reference-data/courses?qualificationId=$value','courseId'=>'/reference-data/education-fields?courseId=$value','occupationId'=>'/reference-data/professions?occupationId=$value','countryId'=>'/locations/states?countryId=$value',_=>'/locations/cities?stateId=$value'};
      await _fetchPrefOptions(child,route,showLoading:true);
    }
  }
  List<(String,void Function())> get activePreferenceChips{
    final chips=<(String,void Function())>[];
    if(marital.isNotEmpty)chips.add(('Marital: ${kMaritalStatusLabels[marital]??marital}',()=>marital=''));
    if(!adminAgeGapEnabled&&(a.text.trim().isNotEmpty||b.text.trim().isNotEmpty))chips.add(('Age: ${a.text.trim()}-${b.text.trim()}',(){a.clear();b.clear();}));
    if(c.text.trim().isNotEmpty)chips.add(('Additional requirements',()=>c.clear()));
    const labels={'religionId':'Religion','casteId':'Caste','subCasteId':'Sub-caste','motherTongue':'Mother tongue','educationFieldId':'Education','courseId':'Course','qualificationId':'Qualification','occupationId':'Work type','professionId':'Occupation','workType':'Work type','minYearlyIncome':'Min income','maxYearlyIncome':'Max income','countryId':'Country','stateId':'State','cityId':'City','minHeightFeet':'Min height ft','minHeightInches':'Min height in','maxHeightFeet':'Max height ft','maxHeightInches':'Max height in'};
    for(final entry in labels.entries){if(prefFields[entry.key]!.text.trim().isNotEmpty)chips.add((entry.value,()=>prefFields[entry.key]!.clear()));}
    if(selectedPrefHobbyIds.isNotEmpty)chips.add(('Hobbies (${selectedPrefHobbyIds.length})',()=>selectedPrefHobbyIds.clear()));
    if(selectedPrefHabitIds.isNotEmpty)chips.add(('Habits (${selectedPrefHabitIds.length})',()=>selectedPrefHabitIds.clear()));
    return chips;
  }
  Future<void> _savePartnerPreferences()async{
    final lo=int.tryParse(a.text),hi=int.tryParse(b.text);
    if(!adminAgeGapEnabled){
      if(lo!=null&&hi!=null&&lo>hi)throw Exception('Minimum partner age cannot exceed maximum age.');
      if((lo!=null&&lo<18)||(hi!=null&&hi<18))throw Exception('Minimum partner age is 18.');
    }
    final minIncomeLpa=num.tryParse(prefFields['minYearlyIncome']!.text),maxIncomeLpa=num.tryParse(prefFields['maxYearlyIncome']!.text);
    if(minIncomeLpa!=null&&maxIncomeLpa!=null&&minIncomeLpa>maxIncomeLpa)throw Exception('Minimum income cannot exceed maximum income.');
    final minIncome=minIncomeLpa==null?null:(minIncomeLpa*100000).round();
    final maxIncome=maxIncomeLpa==null?null:(maxIncomeLpa*100000).round();
    for(final key in ['minHeightFeet','maxHeightFeet']){final value=int.tryParse(prefFields[key]!.text);if(value!=null&&(value<4||value>7))throw Exception('Height in feet must be between 4 and 7.');}
    for(final key in ['minHeightInches','maxHeightInches']){final value=int.tryParse(prefFields[key]!.text);if(value!=null&&(value<0||value>11))throw Exception('Height inches must be between 0 and 11.');}
    try{
      await widget.api.put('/partner-preferences',body:{
        'preferredGender':choice.isEmpty?null:choice,'maritalStatus':marital.isEmpty?null:marital,'additionalRequirements':c.text.trim().isEmpty?null:c.text.trim(),'rowVersion':data['rowVersion'],
        'age':adminAgeGapEnabled?null:{'minAge':lo,'maxAge':hi},
        'height':{'minFeet':int.tryParse(prefFields['minHeightFeet']!.text),'minInches':int.tryParse(prefFields['minHeightInches']!.text),'maxFeet':int.tryParse(prefFields['maxHeightFeet']!.text),'maxInches':int.tryParse(prefFields['maxHeightInches']!.text)},
        'community':{'religionId':int.tryParse(prefFields['religionId']!.text),'casteId':int.tryParse(prefFields['casteId']!.text),'subCasteId':int.tryParse(prefFields['subCasteId']!.text),'motherTongue':prefFields['motherTongue']!.text.trim().isEmpty?null:prefFields['motherTongue']!.text.trim()},
        'career':{'educationFieldId':int.tryParse(prefFields['educationFieldId']!.text),'courseId':int.tryParse(prefFields['courseId']!.text),'qualificationId':int.tryParse(prefFields['qualificationId']!.text),'occupationId':int.tryParse(prefFields['occupationId']!.text),'professionId':int.tryParse(prefFields['professionId']!.text),'workType':prefFields['workType']!.text.trim().isEmpty?null:prefFields['workType']!.text.trim(),'minYearlyIncome':minIncome,'maxYearlyIncome':maxIncome},
        'location':{'countryId':int.tryParse(prefFields['countryId']!.text),'stateId':int.tryParse(prefFields['stateId']!.text),'cityId':int.tryParse(prefFields['cityId']!.text)},
        'lifestyle':{'hobbyIds':selectedPrefHobbyIds.toList(),'habitIds':selectedPrefHabitIds.toList()},
      },authenticated:true);
      setState(()=>notice='Partner preferences saved.');await load();
    }on ApiException catch(e){
      if(e.statusCode==409){
        await load();
        if(mounted)setState(()=>notice='Your filters were updated on another device. The latest saved filters have been loaded; your conflicting changes were not saved.');
        return;
      }
      rethrow;
    }
  }
  Future<void> _resetPartnerPreferences()async{
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Reset preferences?'),content:const Text('This clears every saved partner preference.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Reset'))]));
    if(confirmed!=true)return;
    await run(()async{
      a.clear();b.clear();c.clear();marital='';
      for(final c2 in prefFields.values){c2.clear();}
      selectedPrefHobbyIds.clear();selectedPrefHabitIds.clear();
      try{
        await widget.api.put('/partner-preferences',body:{
          'preferredGender':choice.isEmpty?null:choice,'maritalStatus':null,'additionalRequirements':null,'rowVersion':data['rowVersion'],
          'age':null,'height':null,'community':null,'career':null,'location':null,'lifestyle':null,
        },authenticated:true);
        setState(()=>notice='Partner preferences reset.');await load();
      }on ApiException catch(e){
        if(e.statusCode==409){
          await load();
          if(mounted)setState(()=>notice='Your filters changed on another device. The latest saved filters have been restored; reset was not applied.');
          return;
        }
        rethrow;
      }
    });
  }
  List<Widget> preferences()=>[
    panel(Column(children:[
Align(alignment:Alignment.centerLeft,child:Text('Match gender: ${choice.isEmpty?'All members':'${choice} profiles'}',style:const TextStyle(color:AppPalette.secondary))),
      const SizedBox(height:10),
      PremiumSelectField<String>(
        label:'Preferred marital status',value:marital,
        options:[
          const PremiumSelectOption(value:'',label:'Any status'),
          ...kMaritalStatusOptions.map((v)=>PremiumSelectOption(value:v,label:kMaritalStatusLabels[v]??v)),
        ],
        onChanged:(x)=>setState(()=>marital=x??''),
      ),
      const SizedBox(height:10),
      if(adminAgeGapEnabled)Padding(padding:const EdgeInsets.only(bottom:11),child:Text('Age is matched automatically for all members; there is no age filter to set here.',style:TextStyle(color:AppPalette.secondary,fontSize:12,fontStyle:FontStyle.italic)))
      else Row(children:[Expanded(child:field('Minimum age',a,keyboard:TextInputType.number)),const SizedBox(width:8),Expanded(child:field('Maximum age',b,keyboard:TextInputType.number))]),
      field('Additional requirements',c,lines:3),
      if(activePreferenceChips.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:8),child:Wrap(spacing:8,runSpacing:8,children:activePreferenceChips.map((chip)=>Chip(label:Text(chip.$1,style:const TextStyle(fontSize:11)),onDeleted:()=>setState(chip.$2),deleteIconColor:AppPalette.secondary,backgroundColor:AppPalette.champagne.withValues(alpha:.35))).toList())),
      const Divider(),sectionLabel('Height range'),
      prefField('Minimum height (feet)','minHeightFeet'),prefField('Minimum height (inches)','minHeightInches'),prefField('Maximum height (feet)','maxHeightFeet'),prefField('Maximum height (inches)','maxHeightInches'),
      const Divider(),sectionLabel('Community preferences'),
      prefField('Religion','religionId'),prefField('Caste','casteId'),prefField('Sub-caste','subCasteId'),prefField('Mother tongue','motherTongue'),
      const Divider(),sectionLabel('Education & career preferences'),
      // Web labels professionId "Occupation" and occupationId "Work Type" —
      // field keys below are unchanged, only the on-screen labels match Web.
      prefField('Education Level','educationFieldId'),prefField('Course / Degree','courseId'),prefField('Qualification','qualificationId'),prefField('Work Type','occupationId'),prefField('Occupation','professionId'),prefField('Work type text','workType'),prefField('Minimum yearly income (LPA)','minYearlyIncome'),prefField('Maximum yearly income (LPA)','maxYearlyIncome'),
      const Divider(),sectionLabel('Location preferences'),
      prefField('Country','countryId'),prefField('State','stateId'),prefField('City','cityId'),
      const Divider(),sectionLabel('Hobbies & habits preferences'),
      lifestyleChips('Hobbies',prefOptions['hobbyIds']??const [],selectedPrefHobbyIds,loading:_loadingPreferenceOptions.contains('hobbyIds')),
      lifestyleChips('Habits',prefOptions['habitIds']??const [],selectedPrefHabitIds,loading:_loadingPreferenceOptions.contains('habitIds')),
      button('Save preferences',()=>run(_savePartnerPreferences)),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:working?null:_resetPartnerPreferences,icon:const Icon(Icons.restart_alt_rounded,size:16,color:Color(0xFFB68A55)),label:const Text('Reset'))),
    ])),
    panel(const Text('Existing advanced community, career, height and location preference values are retained when saving this form.',style:TextStyle(color:AppPalette.secondary,fontSize:12))),
  ];
  Future<void> searchConnections()async{
    if(!mounted)return;
    if(b.text.trim().isEmpty){setState(()=>connections=[]);return;}
    try{
      final r=await widget.api.get('/interests/connections/search?q='+Uri.encodeQueryComponent(b.text.trim()),authenticated:true);
      if(!mounted)return;
      final d=r['data'];
      setState(()=>connections=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[]);
    }catch(e){
      if(mounted)setState(()=>error=e.toString());
    }
  }
  Future<void> startChat(Map<String,dynamic> user)async{final userId=(user['userId']??'').toString();if(userId.isEmpty)return;await run(()async{await widget.api.post('/conversations/$userId',body:{},authenticated:true);await load();});}
  List<Widget> messages()=>[
    field('Search conversations',a),
    panel(Column(children:[field('Search accepted connections',b),button('Find connections',searchConnections)])),
    ...connections.map((u)=>panel(ListTile(contentPadding:EdgeInsets.zero,leading:const CircleAvatar(backgroundColor:AppPalette.champagne,child:Icon(Icons.person,color:AppPalette.maroon)),title:Text('${u['firstName']??''} ${u['lastName']??''}'),subtitle:Text([u['profession'],u['cityName']].where((x)=>x!=null&&x.toString().isNotEmpty).join(' · ')),trailing:TextButton.icon(onPressed:working?null:()=>startChat(u),icon:const Icon(Icons.chat_bubble_outline_rounded,size:15,color:Color(0xFF477F91)),label:const Text('Message'))))),
    if(items.where((c)=>(c['otherUserName']??'').toString().toLowerCase().contains(a.text.toLowerCase())).isEmpty)panel(Column(children:[const Icon(Icons.chat_bubble_outline_rounded,size:34,color:AppPalette.gold),const SizedBox(height:8),const Text('No conversations found.')])),
    ...items.where((c)=>(c['otherUserName']??'').toString().toLowerCase().contains(a.text.toLowerCase())).toList().asMap().entries.map((entry){
      final c=entry.value;final unread=((c['unreadCount'] as num?)?.toInt()??0)>0;
      final avatar=conversationAvatars[(c['otherUserId']??'').toString()];
      return AdminFadeIn(delay:Duration(milliseconds:20*entry.key),child:panel(InkWell(onTap:()=>openConversation(c),borderRadius:BorderRadius.circular(12),child:Row(children:[
        Container(width:44,height:44,decoration:BoxDecoration(shape:BoxShape.circle,gradient:avatar==null?const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]):null),clipBehavior:Clip.antiAlias,child:avatar==null?const Icon(Icons.person,color:AppPalette.darkMaroon):Image.memory(avatar,fit:BoxFit.cover)),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(c['otherUserName']?.toString()??'Member',style: TextStyle(fontWeight:unread?FontWeight.w700:FontWeight.w600,color:AppPalette.darkMaroon)),
          Text(c['lastMessage']?.toString()??'',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppPalette.secondary,fontSize:12)),
        ])),
        if(unread)Container(margin:const EdgeInsets.only(left:6),padding:const EdgeInsets.symmetric(horizontal:7,vertical:3),decoration:BoxDecoration(color:AppPalette.maroon,borderRadius:BorderRadius.circular(20)),child:Text((c['unreadCount'] as num).toInt().toString(),style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700))),
        PopupMenuButton<String>(icon:const Icon(Icons.more_vert,size:18,color:AppPalette.secondary),onSelected:(v)=>deleteConversation(c['id'].toString()),itemBuilder:(_)=>const [PopupMenuItem(value:'delete',child:Text('Delete conversation'))]),
      ]))));
    }),
  ];
  Future<void> deleteConversation(String id)async{
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete conversation?'),content:const Text('This removes the conversation from your inbox.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(yes!=true)return;
    await run(()async{await widget.api.delete('/conversations/$id',authenticated:true);await load();});
  }
  Future<void> openConversation(Map<String,dynamic> c)async{
    final avatar=conversationAvatars[(c['otherUserId']??'').toString()];
    await showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>_ConversationSheet(api:widget.api,conversation:c,onOpenMenu:widget.onOpenMenu,avatar:avatar));
    if(mounted)await load();
  }
  List<Widget> support()=>[
    panel(Column(children:[
      field('Describe your question or issue',a,lines:4),
      button('Send query',()=>run(()async{if(a.text.trim().isEmpty)throw Exception('Please enter your query.');await widget.api.post('/support/tickets',body:{'message':a.text.trim()},authenticated:true);a.clear();setState(()=>notice='Your query has been sent.');await load();})),
    ])),
    sectionLabel('My queries'),
    if(items.isEmpty)panel(Column(children:[const Icon(Icons.support_agent_outlined,size:34,color:AppPalette.gold),const SizedBox(height:8),const Text('No queries yet.')])),
    ...items.asMap().entries.map((entry){
      final t=entry.value;final open=(t['status']?.toString()??'Open')!='Closed'&&(t['status']?.toString()??'')!='Resolved';
      final statusColor=open?AppPalette.gold:const Color(0xFF287A55);
      return AdminFadeIn(delay:Duration(milliseconds:25*entry.key),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          Icon(open?Icons.hourglass_top_rounded:AppIcons.taskDone,size:15,color:statusColor),const SizedBox(width:6),
          Text(t['status']?.toString()??'Open',style:TextStyle(color:statusColor,fontWeight:FontWeight.w700,fontSize:12)),
        ]),
        const SizedBox(height:6),
        Text(t['message']?.toString()??''),
        if(t['adminReply']!=null)Container(margin:const EdgeInsets.only(top:8),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:AppPalette.champagne.withValues(alpha:.3),borderRadius:BorderRadius.circular(10)),child:Text('Admin reply: '+t['adminReply'].toString(),style:const TextStyle(fontSize:12))),
      ])));
    }),
  ];
  String _dateLabel(dynamic raw){final date=DateTime.tryParse(raw?.toString()??'');if(date==null)return 'Not available';return '${date.day.toString().padLeft(2,'0')}/${date.month.toString().padLeft(2,'0')}/${date.year}';}
  List<Widget> plans()=>[
    panel(Row(children:[
      Container(padding:const EdgeInsets.all(9),decoration:const BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[AppPalette.gold,AppPalette.champagne])),child:const Icon(Icons.workspace_premium_outlined,size:18,color:AppPalette.darkMaroon)),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(data.isEmpty?'No current subscription.':'Current plan: ${data['planName']??'Free'} · ${data['isExpired']==true?'Expired':'Active'}',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
        if(data['expiresAtUtc']!=null)Text('Expires: ${_dateLabel(data['expiresAtUtc'])}',style:const TextStyle(fontSize:12,color:AppPalette.secondary)),
        if(data['expiresAtUtc']!=null&&data['isExpired']!=true)Text('${DateTime.tryParse(data['expiresAtUtc'].toString())?.difference(DateTime.now()).inDays.clamp(0,9999)??0} days remaining',style:const TextStyle(fontSize:12,color:AppPalette.secondary)),
      ])),
    ])),
    if(items.isEmpty)panel(const Text('No active plans are currently available.')),
    ...items.asMap().entries.map((entry){
      final p=entry.value;
      final isCurrent=(data['planName']?.toString()??'')==(p['name']?.toString()??'')&&data['isExpired']!=true&&(data['planName']??'').toString().isNotEmpty;
      return AdminFadeIn(delay:Duration(milliseconds:30*entry.key),child:Container(
        margin:const EdgeInsets.only(bottom:10),
        decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(18),border:Border.all(color:isCurrent?AppPalette.gold:AppPalette.border,width:isCurrent?2:1),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.05),blurRadius:10,offset:const Offset(0,4))]),
        child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Expanded(child:Text(p['name']?.toString()??'Plan',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))),
            if(isCurrent)Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:4),decoration:BoxDecoration(color:AppPalette.gold.withValues(alpha:.15),borderRadius:BorderRadius.circular(20)),child:const Text('Current plan',style:TextStyle(fontSize:10,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))),
          ]),
          const SizedBox(height:4),
          Text('₹'+(p['price']??'').toString()+' / '+(p['durationMonths']??'').toString()+' months',style:const TextStyle(color:AppPalette.gold,fontWeight:FontWeight.w700,fontSize:15)),
          const SizedBox(height:6),
          if((p['shortDescription']??'').toString().isNotEmpty)Text(p['shortDescription'].toString(),style:const TextStyle(color:AppPalette.secondary,fontSize:12)),
          if((p['description']??'').toString().trim().isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(p['description'].toString())),
          if(p['features'] is List)Padding(padding:const EdgeInsets.only(top:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:(p['features'] as List).map((f)=>Padding(padding:const EdgeInsets.symmetric(vertical:2),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(AppIcons.taskDone,size:14,color:Color(0xFF287A55)),const SizedBox(width:6),Expanded(child:Text(f.toString(),style:const TextStyle(fontSize:12.5)))]))).toList())),
          const SizedBox(height:12),
          button(isCurrent?'Renew this plan':'Choose this plan',()=>_purchasePlan(p)),
        ])),
      ));
    }),
    panel(Column(children:[
      const Icon(Icons.phone_outlined,size:24,color:AppPalette.gold),
      const SizedBox(height:8),
      const Text('Having trouble with payment? Contact us and our team will help activate your plan.',textAlign:TextAlign.center,style:TextStyle(color:AppPalette.secondary,fontSize:12)),
      const SizedBox(height:10),
      OutlinedButton(onPressed:widget.onGoToSupport,child:const Text('Contact us')),
    ])),
  ];
  Future<void> _purchasePlan(Map<String,dynamic> plan) async {
    final planId=(plan['id']??'').toString();
    if(planId.isEmpty)return;
    final activated=await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder:(_)=>PaymentCheckoutScreen(api:widget.api,planId:planId,planName:plan['name']?.toString()??'Plan'),
    ));
    if(activated==true)await refresh();
  }
}

class _ConversationSheet extends StatefulWidget {
  const _ConversationSheet({required this.api,required this.conversation,required this.onOpenMenu,this.avatar});
  final ApiClient api;final Map<String,dynamic> conversation;final VoidCallback onOpenMenu;final Uint8List? avatar;
  @override State<_ConversationSheet> createState()=>_ConversationSheetState();
}
class _ConversationSheetState extends State<_ConversationSheet>{
  bool loading=true,sending=false;List<Map<String,dynamic>> messages=[];final text=TextEditingController();String? error;late final ChatRealtimeService realtime;
  String get id=>widget.conversation['id'].toString();
  @override void initState(){
    super.initState();
    realtime=ChatRealtimeService(api:widget.api,onMessage:_onRealtimeMessage,onMessageDeleted:_onRealtimeDelete);
    load();
    _connectRealtime();
  }
  @override void dispose(){unawaited(realtime.dispose());text.dispose();super.dispose();}
  Future<void> _connectRealtime()async{
    try{
      await realtime.connect();
      await realtime.joinConversation(id);
    }catch(e){
      if(mounted)setState(()=>error='Live chat is unavailable right now. You can still send messages; reopen the conversation to reconnect.');
    }
  }
  Future<void> _markConversationRead()async{
    try{
      await widget.api.put('/conversations/$id/read',body:{},authenticated:true);
    }catch(e){
      if(mounted)setState(()=>error='Message received, but the read status could not be updated.');
    }
  }
  void _onRealtimeMessage(Map<String,dynamic> message){
    if(message['conversationId']?.toString()!=id||!mounted)return;
    setState(() {
      if(!messages.any((m)=>m['id']==message['id']))messages.add(message);
    });
    unawaited(_markConversationRead());
  }
  void _onRealtimeDelete(String messageId,String conversationId){if(conversationId!=id||!mounted)return;setState(()=>messages.removeWhere((m)=>m['id']?.toString()==messageId));}
  Future<void> load()async{try{final r=await widget.api.get('/conversations/'+id+'/messages?take=50',authenticated:true);final d=r['data'];messages=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];await widget.api.put('/conversations/'+id+'/read',body:{},authenticated:true);}catch(e){error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> loadOlder()async{
    if(messages.isEmpty)return;
    final before=messages.first['id']?.toString();if(before==null)return;
    try{final r=await widget.api.get('/conversations/$id/messages?take=50&before=$before',authenticated:true);final d=r['data'];final older=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():<Map<String,dynamic>>[];if(mounted)setState(()=>messages=[...older,...messages]);}
    catch(e){if(mounted)setState(()=>error=e.toString());}
  }
  Future<void> send()async{
    if(!mounted||text.text.trim().isEmpty)return;
    setState(()=>sending=true);
    try{
      await widget.api.post('/conversations/'+id+'/messages',body:{'content':text.text.trim()},authenticated:true);
      if(!mounted)return;
      text.clear();
      await load();
    }catch(e){
      if(mounted)setState(()=>error=e.toString());
    }finally{
      if(mounted)setState(()=>sending=false);
    }
  }
  Future<void> deleteMessage(String messageId)async{try{await widget.api.delete('/conversations/$id/messages/$messageId',authenticated:true);await load();}catch(e){if(mounted)setState(()=>error=e.toString());}}
  bool isOwnMessage(Map<String,dynamic> message)=>message['senderUserId']?.toString()==SessionStore.instance.current?.userId;
  @override Widget build(BuildContext context)=>SafeArea(child:SizedBox(height:MediaQuery.of(context).size.height*.8,child:Column(children:[
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children:[
        IconButton(tooltip:'Open navigation menu',onPressed:(){Navigator.pop(context);WidgetsBinding.instance.addPostFrameCallback((_)=>widget.onOpenMenu());},icon:const Icon(Icons.menu_rounded,color:AppPalette.maroon)),
        Container(width:32,height:32,decoration:BoxDecoration(shape:BoxShape.circle,gradient:widget.avatar==null?const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]):null),clipBehavior:Clip.antiAlias,child:widget.avatar==null?const Icon(Icons.person,color:AppPalette.darkMaroon,size:18):Image.memory(widget.avatar!,fit:BoxFit.cover)),
        const SizedBox(width:8),
        Expanded(child:Text(widget.conversation['otherUserName']?.toString()??'Conversation',style:const TextStyle(fontWeight:FontWeight.w600))),
        IconButton(tooltip:'Close conversation',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close,color:AppPalette.darkMaroon)),
      ]),
    ),
    if(error!=null)Text(error!,style:const TextStyle(color:AppPalette.error)),
    if(messages.length>=50)TextButton(onPressed:loading?null:loadOlder,child:const Text('Load older messages')),
    Expanded(child:loading?const Center(child:CircularProgressIndicator()):ListView(reverse:true,padding:const EdgeInsets.all(12),children:messages.reversed.map((m)=>GestureDetector(onLongPress:isOwnMessage(m)?()=>deleteMessage(m['id'].toString()):null,child:Card(color:AppPalette.surface,child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(m['senderUserName']?.toString()??'',style:const TextStyle(fontSize:11,color:AppPalette.gold)),Text(m['content']?.toString()??''),if(isOwnMessage(m))const Text('Long press to delete your message',style:TextStyle(fontSize:9,color:AppPalette.secondary))]))))).toList())),
    Padding(padding:const EdgeInsets.all(10),child:Row(children:[Expanded(child:TextField(controller:text,decoration:const InputDecoration(hintText:'Write a message'))),IconButton(onPressed:sending?null:send,icon:const Icon(Icons.send,color:AppPalette.maroon))])),
  ])));
}
