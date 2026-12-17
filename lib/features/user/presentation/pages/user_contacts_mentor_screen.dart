import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/widgets/premium_select_field.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';

class UserReferencesScreen extends StatefulWidget {
  const UserReferencesScreen({super.key,required this.apiClient});
  final ApiClient apiClient;
  @override State<UserReferencesScreen> createState()=>_UserReferencesScreenState();
}
class _UserReferencesScreenState extends State<UserReferencesScreen>{
  bool loading=true,busy=false,_statesLoading=false,_citiesLoading=false;String? error;List<Map<String,dynamic>> refs=[];List<Map<String,dynamic>> countries=[],states=[],cities=[];int? selectedCountryId,selectedStateId,selectedCityId;int _stateRequestToken=0,_cityRequestToken=0;
  final name=TextEditingController(),phone=TextEditingController(),city=TextEditingController(),relation=TextEditingController();
  String? editingId;
  @override void initState(){super.initState();load();}
  @override void dispose(){for(final c in [name,phone,city,relation]){c.dispose();}super.dispose();}
  Future<void> load()async{setState(() { loading=true; error=null; });try{final results=await Future.wait([widget.apiClient.get('/user-references',authenticated:true),widget.apiClient.get('/locations/countries',authenticated:true)]);final d=results[0]['data'],countryData=results[1]['data'];refs=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];countries=countryData is List?countryData.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];}catch(e){error=friendlyErrorMessage(e);}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> selectCountry(int? value)async{
    final token=++_stateRequestToken;
    ++_cityRequestToken;
    setState((){
      selectedCountryId=value;selectedStateId=null;selectedCityId=null;city.clear();
      states=[];cities=[];_statesLoading=value!=null;_citiesLoading=false;error=null;
    });
    if(value==null)return;
    try{
      final r=await widget.apiClient.get('/locations/states?countryId=$value',authenticated:true);
      if(!mounted||token!=_stateRequestToken)return;
      final d=r['data'];
      setState((){
        states=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];
        _statesLoading=false;
      });
    }catch(e){
      if(mounted&&token==_stateRequestToken)setState((){_statesLoading=false;error=friendlyErrorMessage(e);});
    }
  }
  Future<void> selectState(int? value)async{
    final token=++_cityRequestToken;
    setState((){
      selectedStateId=value;selectedCityId=null;city.clear();cities=[];
      _citiesLoading=value!=null;error=null;
    });
    if(value==null)return;
    try{
      final r=await widget.apiClient.get('/locations/cities?stateId=$value',authenticated:true);
      if(!mounted||token!=_cityRequestToken)return;
      final d=r['data'];
      setState((){
        cities=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];
        _citiesLoading=false;
      });
    }catch(e){
      if(mounted&&token==_cityRequestToken)setState((){_citiesLoading=false;error=friendlyErrorMessage(e);});
    }
  }
  Widget locationSelectors()=>Column(children:[
    PremiumSelectField<int>(
      label:'Country',value:selectedCountryId,
      options:countries.map((x)=>PremiumSelectOption<int>(value:(x['countryId'] as num).toInt(),label:x['countryName'].toString())).toList(),
      onChanged:busy?null:selectCountry,
      emptyText:'No countries are available.',
    ),
    const SizedBox(height:8),
    PremiumSelectField<int>(
      label:'State',value:selectedStateId,
      options:states.map((x)=>PremiumSelectOption<int>(value:(x['stateId'] as num).toInt(),label:x['stateName'].toString())).toList(),
      enabled:selectedCountryId!=null&&!busy,loading:_statesLoading,
      onChanged:selectedCountryId==null||busy?null:selectState,
      emptyText:'No states are available for this country.',
    ),
    const SizedBox(height:8),
    PremiumSelectField<int>(
      label:'City',value:selectedCityId,
      options:cities.map((x)=>PremiumSelectOption<int>(value:(x['cityId'] as num).toInt(),label:x['cityName'].toString())).toList(),
      enabled:selectedStateId!=null&&!busy,loading:_citiesLoading,
      onChanged:selectedStateId==null||busy?null:(v)=>setState((){selectedCityId=v;city.text=v?.toString()??'';}),
      emptyText:'No cities are available for this state.',
    ),
  ]);
  // Mirrors CompleteProfilePage.tsx's handleAddReference validation exactly:
  // relationship, name and a 10-digit phone number are required, then
  // country/state/city, then the 3-contact cap.
  Future<void> save()async{
    final cityId=selectedCityId??int.tryParse(city.text.trim());
    if(relation.text.trim().isEmpty){setState(()=>error='Please select the relationship.');return;}
    if(name.text.trim().isEmpty){setState(()=>error='Please enter the relative name.');return;}
    if(phone.text.trim().isEmpty){setState(()=>error='Please enter the relative contact number.');return;}
    if(!RegExp(r'^\d{10}$').hasMatch(phone.text.trim())){setState(()=>error='Phone number must be exactly 10 digits.');return;}
    if(selectedCountryId==null||selectedStateId==null||cityId==null){setState(()=>error='Please select country, state and city.');return;}
    if(editingId==null&&refs.length>=3){setState(()=>error='You can add a maximum of 3 relative contacts.');return;}
    setState(()=>busy=true);try{final body={'name':name.text.trim(),'phoneNumber':phone.text.trim(),'cityId':cityId,'relationshipWithUser':relation.text.trim()};if(editingId==null){await widget.apiClient.post('/user-references',body:body,authenticated:true);}else{await widget.apiClient.put('/user-references/$editingId',body:body,authenticated:true);}name.clear();phone.clear();city.clear();relation.clear();editingId=null;selectedCountryId=null;selectedStateId=null;selectedCityId=null;states=[];cities=[];await load();}catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}finally{if(mounted)setState((){busy=false;_statesLoading=false;_citiesLoading=false;});}}
  Future<void> edit(Map<String,dynamic> item)async{
    final cityId=(item['cityId'] as num?)?.toInt();
    ++_stateRequestToken;++_cityRequestToken;
    setState(() { editingId=item['referenceId']?.toString(); name.text=item['name']?.toString()??''; phone.text=item['phoneNumber']?.toString()??''; city.text=cityId?.toString()??''; relation.text=item['relationshipWithUser']?.toString()??'';selectedCountryId=null;selectedStateId=null;selectedCityId=null;states=[];cities=[];busy=true;_statesLoading=true;_citiesLoading=true; });
    try{
      // The reference API stores CityId only. Resolve its parent selectors
      // through the existing location endpoints without serial country × state
      // round-trips. Requests are bounded in batches to protect the API.
      if (cityId == null) {
        if (mounted) {
          setState(() {
            error = 'Could not resolve this contact city. Select country, state and city again.';
            _statesLoading = false;
            _citiesLoading = false;
          });
        }
        return;
      }

      final countryItems = countries
          .map((item) => Map<String, dynamic>.from(item))
          .where((item) => item['countryId'] is num)
          .toList();
      final stateEntries = <Map<String, dynamic>>[];

      for (var offset = 0; offset < countryItems.length; offset += 8) {
        if (!mounted) return;
        final batch = countryItems.skip(offset).take(8).toList();
        final responses = await Future.wait(batch.map((countryItem) async {
          final countryId = (countryItem['countryId'] as num).toInt();
          final response = await widget.apiClient.get(
            '/locations/states?countryId=$countryId',
            authenticated: true,
          );
          final raw = response['data'];
          final items = raw is List
              ? raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
              : <Map<String, dynamic>>[];
          return {'countryId': countryId, 'states': items};
        }));
        for (final response in responses) {
          final countryId = response['countryId'] as int;
          final items = response['states'] as List<Map<String, dynamic>>;
          for (final stateItem in items) {
            final stateId = (stateItem['stateId'] as num?)?.toInt();
            if (stateId == null) continue;
            stateEntries.add({
              'countryId': countryId,
              'stateId': stateId,
              'stateItem': stateItem,
              'states': items,
            });
          }
        }
      }

      for (var offset = 0; offset < stateEntries.length; offset += 8) {
        if (!mounted) return;
        final batch = stateEntries.skip(offset).take(8).toList();
        final responses = await Future.wait(batch.map((entry) async {
          final response = await widget.apiClient.get(
            '/locations/cities?stateId=${entry['stateId']}',
            authenticated: true,
          );
          final raw = response['data'];
          final items = raw is List
              ? raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
              : <Map<String, dynamic>>[];
          return {'entry': entry, 'cities': items};
        }));
        for (final response in responses) {
          final entry = response['entry'] as Map<String, dynamic>;
          final cityItems = response['cities'] as List<Map<String, dynamic>>;
          if (!cityItems.any((item) => (item['cityId'] as num?)?.toInt() == cityId)) continue;
          if (mounted) {
            setState(() {
              selectedCountryId = entry['countryId'] as int;
              selectedStateId = entry['stateId'] as int;
              selectedCityId = cityId;
              states = entry['states'] as List<Map<String, dynamic>>;
              cities = cityItems;
            });
          }
          return;
        }
      }

    }catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}
    finally{if(mounted)setState((){busy=false;_statesLoading=false;_citiesLoading=false;});}
  }
  void clearForm(){++_stateRequestToken;++_cityRequestToken;setState(() { editingId=null;selectedCountryId=null;selectedStateId=null;selectedCityId=null;states=[];cities=[];_statesLoading=false;_citiesLoading=false; });name.clear();phone.clear();city.clear();relation.clear();}
  Future<void> remove(String id)async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete reference?'),content:const Text('This reference contact will be removed.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));if(yes!=true||!mounted)return;try{await widget.apiClient.delete('/user-references/$id',authenticated:true);await load();}catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}}
  Widget field(String label,TextEditingController c,{TextInputType? keyboard})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,keyboardType:keyboard,decoration:InputDecoration(labelText:label,filled:true)));
  Widget phoneField()=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:phone,keyboardType:TextInputType.phone,maxLength:10,decoration:const InputDecoration(labelText:'Phone number',filled:true,counterText:''),onChanged:(value){
    final digits=value.replaceAll(RegExp(r'\D'),'');
    if(digits!=value)phone.value=TextEditingValue(text:digits.length>10?digits.substring(0,10):digits,selection:TextSelection.collapsed(offset:digits.length.clamp(0,10).toInt()));
  }));
  Widget _panel(Widget c,{int delay=0})=>AdminFadeIn(
    delay:Duration(milliseconds:delay),
    child:UserSurfaceCard(margin:const EdgeInsets.only(bottom:11),padding:const EdgeInsets.all(15),child:c),
  );
  @override Widget build(BuildContext context){
    if(loading)return ListView(padding:const EdgeInsets.all(14),children:const [AdminShimmer(height:30,width:200,borderRadius:8),SizedBox(height:16),AdminShimmer(height:280,borderRadius:16),SizedBox(height:12),AdminShimmer(height:80,borderRadius:16)]);
    return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,30),children:[
    UserSectionHeader(
      title:'Reference contacts',
      subtitle:'Add up to three people who can vouch for you.',
      trailing:UserStatusPill(label:'${refs.length} / 3',color:AppPalette.gold),
    ),
    if(error!=null)Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:AppPalette.error.withValues(alpha:.25))),child:Row(children:[const Icon(Icons.error_outline,color:AppPalette.error,size:19),const SizedBox(width:9),Expanded(child:Text(error!,style:const TextStyle(color:AppPalette.error,fontSize:12)))])),
    _panel(Column(children:[
      Row(children:[Icon(editingId==null?Icons.person_add_alt_1_outlined:Icons.edit_outlined,size:17,color:AppPalette.maroon),const SizedBox(width:8),Text(editingId==null?'Add a reference contact':'Edit reference contact',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))]),
      const SizedBox(height:10),
      field('Full name',name),phoneField(),locationSelectors(),field('Relationship with you',relation),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:busy||(editingId==null&&refs.length>=3)?null:save,child:Text(busy?'Please wait...':editingId==null?'Add reference':'Update reference'))),
      if(editingId!=null)TextButton(onPressed:busy?null:clearForm,child:const Text('Cancel editing')),
    ])),
    if(refs.isEmpty)_panel(Column(children:[const Icon(Icons.contacts_outlined,size:34,color:AppPalette.gold),const SizedBox(height:8),const Text('No reference contacts added yet.')]),delay:40),
    ...refs.asMap().entries.map((entry){final r=entry.value;final id=r['referenceId']?.toString()??'';return AdminFadeIn(key:ValueKey(id),delay:Duration(milliseconds:30*entry.key+40),child:_panel(Row(children:[
      Container(width:38,height:44,alignment:Alignment.center,decoration:BoxDecoration(color:AppPalette.background,border:Border.all(color:AppPalette.border),borderRadius:BorderRadius.circular(6)),child:Text((r['name']?.toString().isNotEmpty==true?r['name'].toString()[0]:'R').toUpperCase(),style:const TextStyle(color:AppPalette.maroon,fontWeight:FontWeight.w700))),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(r['name']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
        Text('${r['relationshipWithUser']??''} · ${r['phoneNumber']??''} · ${r['cityName']??''}',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,height:1.35,color:AppPalette.secondary)),
      ])),
      PopupMenuButton<String>(icon:const Icon(Icons.more_vert,size:18,color:AppPalette.secondary),onSelected:(v){if(v=='edit')edit(r);if(v=='delete')remove(id);},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'delete',child:Text('Delete'))]),
    ]))); }),
  ]));}
}

class UserMentorScreen extends StatefulWidget{
  const UserMentorScreen({super.key,required this.apiClient});final ApiClient apiClient;
  @override State<UserMentorScreen> createState()=>_UserMentorScreenState();
}
class _UserMentorScreenState extends State<UserMentorScreen>{
  bool loading=true;String? error;Map<String,dynamic>? current;
  @override void initState(){super.initState();load();}
  Future<void> load()async{if(mounted)setState(() { loading=true; error=null; });try{final r=await widget.apiClient.get('/user/mentor',authenticated:true);final data=r['data'];current=data is Map?Map<String,dynamic>.from(data):null;}catch(e){error=friendlyErrorMessage(e);}finally{if(mounted)setState(()=>loading=false);}}
  Widget _mentorTile(Map<String,dynamic>? m,{bool highlight=false,Widget? trailing,String subtitle=''})=>UserSurfaceCard(
    borderColor:highlight?AppPalette.gold:AppPalette.border,
    padding:const EdgeInsets.all(15),
    child:Row(children:[
      Icon(Icons.support_agent_outlined,size:22,color:highlight?AppPalette.maroon:AppPalette.gold),
      const SizedBox(width:13),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(m==null?'No mentor selected':'${m['firstName']??''} ${m['lastName']??''}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
        if(subtitle.isNotEmpty)Padding(padding:const EdgeInsets.only(top:3),child:Text(subtitle,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,color:AppPalette.secondary))),
      ])),
      if(trailing!=null)trailing,
    ]),
  );
  @override Widget build(BuildContext context){
    if(loading)return ListView(padding:const EdgeInsets.all(14),children:const [AdminShimmer(height:30,width:160,borderRadius:8),SizedBox(height:16),AdminShimmer(height:72,borderRadius:16)]);
    return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,30),children:[
      const UserSectionHeader(title:'Your mentor',subtitle:'Your assigned mentor for personal guidance throughout your matrimony journey.'),
      if(error!=null)Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:AppPalette.error.withValues(alpha:.25))),child:Row(children:[const Icon(Icons.error_outline,color:AppPalette.error,size:19),const SizedBox(width:9),Expanded(child:Text(error!,style:const TextStyle(color:AppPalette.error,fontSize:12)))])),
      AdminFadeIn(child:Padding(padding:const EdgeInsets.only(bottom:16),child:_mentorTile(current,highlight:true,subtitle:current==null?'No mentor has been assigned to your account yet.':'Currently assigned to you'))),
      Container(
        padding:const EdgeInsets.all(14),
        decoration:BoxDecoration(color:AppPalette.champagne.withValues(alpha:.35),borderRadius:BorderRadius.circular(14),border:Border.all(color:AppPalette.gold.withValues(alpha:.45))),
        child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Icon(Icons.info_outline_rounded,color:AppPalette.maroon,size:19),
          const SizedBox(width:10),
          const Expanded(child:Text('For more mentor contacts, please contact the admin.',style:TextStyle(color:AppPalette.darkMaroon,fontSize:13,fontWeight:FontWeight.w600,height:1.4))),
        ]),
      ),
    ]));}
}
