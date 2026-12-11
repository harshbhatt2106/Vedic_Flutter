import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/widgets/premium_select_field.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';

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
  Future<void> load()async{setState(() { loading=true; error=null; });try{final results=await Future.wait([widget.apiClient.get('/user-references',authenticated:true),widget.apiClient.get('/locations/countries',authenticated:true)]);final d=results[0]['data'],countryData=results[1]['data'];refs=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];countries=countryData is List?countryData.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];}catch(e){error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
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
      if(mounted&&token==_stateRequestToken)setState((){_statesLoading=false;error=e.toString();});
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
      if(mounted&&token==_cityRequestToken)setState((){_citiesLoading=false;error=e.toString();});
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
    setState(()=>busy=true);try{final body={'name':name.text.trim(),'phoneNumber':phone.text.trim(),'cityId':cityId,'relationshipWithUser':relation.text.trim()};if(editingId==null){await widget.apiClient.post('/user-references',body:body,authenticated:true);}else{await widget.apiClient.put('/user-references/$editingId',body:body,authenticated:true);}name.clear();phone.clear();city.clear();relation.clear();editingId=null;selectedCountryId=null;selectedStateId=null;selectedCityId=null;states=[];cities=[];await load();}catch(e){setState(()=>error=e.toString());}finally{if(mounted)setState((){busy=false;_statesLoading=false;_citiesLoading=false;});}}
  Future<void> edit(Map<String,dynamic> item)async{
    final cityId=(item['cityId'] as num?)?.toInt();
    ++_stateRequestToken;++_cityRequestToken;
    setState(() { editingId=item['referenceId']?.toString(); name.text=item['name']?.toString()??''; phone.text=item['phoneNumber']?.toString()??''; city.text=cityId?.toString()??''; relation.text=item['relationshipWithUser']?.toString()??'';selectedCountryId=null;selectedStateId=null;selectedCityId=null;states=[];cities=[];busy=true;_statesLoading=true;_citiesLoading=true; });
    try{
      // The reference API stores CityId only. Resolve its parent selectors exactly as the web editor does.
      for(final countryItem in countries){
        final countryId=(countryItem['countryId'] as num?)?.toInt();if(countryId==null)continue;
        final stateResponse=await widget.apiClient.get('/locations/states?countryId=$countryId',authenticated:true);
        final stateData=stateResponse['data'];
        final stateItems=stateData is List?stateData.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():<Map<String,dynamic>>[];
        for(final stateItem in stateItems){
          final stateId=(stateItem['stateId'] as num?)?.toInt();if(stateId==null)continue;
          final cityResponse=await widget.apiClient.get('/locations/cities?stateId=$stateId',authenticated:true);
          final cityData=cityResponse['data'];
          final cityItems=cityData is List?cityData.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():<Map<String,dynamic>>[];
          if(cityItems.any((x)=>(x['cityId'] as num?)?.toInt()==cityId)){
            if(mounted)setState((){selectedCountryId=countryId;selectedStateId=stateId;selectedCityId=cityId;states=stateItems;cities=cityItems;});
            return;
          }
        }
      }
      if(mounted)setState((){error='Could not resolve this contact city. Select country, state and city again.';_statesLoading=false;_citiesLoading=false;});
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState((){busy=false;_statesLoading=false;_citiesLoading=false;});}
  }
  void clearForm(){++_stateRequestToken;++_cityRequestToken;setState(() { editingId=null;selectedCountryId=null;selectedStateId=null;selectedCityId=null;states=[];cities=[];_statesLoading=false;_citiesLoading=false; });name.clear();phone.clear();city.clear();relation.clear();}
  Future<void> remove(String id)async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete reference?'),content:const Text('This reference contact will be removed.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));if(yes!=true)return;try{await widget.apiClient.delete('/user-references/$id',authenticated:true);await load();}catch(e){setState(()=>error=e.toString());}}
  Widget field(String label,TextEditingController c,{TextInputType? keyboard})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,keyboardType:keyboard,decoration:InputDecoration(labelText:label,filled:true)));
  Widget phoneField()=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:phone,keyboardType:TextInputType.phone,maxLength:10,decoration:const InputDecoration(labelText:'Phone number',filled:true,counterText:''),onChanged:(value){
    final digits=value.replaceAll(RegExp(r'\D'),'');
    if(digits!=value)phone.value=TextEditingValue(text:digits.length>10?digits.substring(0,10):digits,selection:TextSelection.collapsed(offset:digits.length.clamp(0,10).toInt()));
  }));
  Widget _panel(Widget c,{int delay=0})=>AdminFadeIn(delay:Duration(milliseconds:delay),child:Container(margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:AppPalette.border),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.04),blurRadius:8,offset:const Offset(0,3))]),child:Padding(padding:const EdgeInsets.all(14),child:c)));
  @override Widget build(BuildContext context){
    if(loading)return ListView(padding:const EdgeInsets.all(14),children:const [AdminShimmer(height:30,width:200,borderRadius:8),SizedBox(height:16),AdminShimmer(height:280,borderRadius:16),SizedBox(height:12),AdminShimmer(height:80,borderRadius:16)]);
    return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(14),children:[
    Align(alignment:Alignment.centerRight,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:AppPalette.champagne.withValues(alpha:.5),borderRadius:BorderRadius.circular(20)),child:Text('${refs.length}/3',style:const TextStyle(color:AppPalette.darkMaroon,fontSize:12,fontWeight:FontWeight.w700)))),
    const SizedBox(height:4),
    const Text('Add up to 3 people who can vouch for you.',style:TextStyle(color:AppPalette.secondary,fontSize:12)),
    const SizedBox(height:12),
    if(error!=null)Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:AppPalette.error.withValues(alpha:.25))),child:Row(children:[const Icon(Icons.error_outline,color:AppPalette.error,size:19),const SizedBox(width:9),Expanded(child:Text(error!,style:const TextStyle(color:AppPalette.error,fontSize:12)))])),
    _panel(Column(children:[
      Row(children:[Icon(editingId==null?Icons.person_add_alt_1_outlined:Icons.edit_outlined,size:17,color:AppPalette.maroon),const SizedBox(width:8),Text(editingId==null?'Add a reference contact':'Edit reference contact',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))]),
      const SizedBox(height:10),
      field('Full name',name),phoneField(),locationSelectors(),field('Relationship with you',relation),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:busy||(editingId==null&&refs.length>=3)?null:save,child:Text(busy?'Please wait...':editingId==null?'Add reference':'Update reference'))),
      if(editingId!=null)TextButton(onPressed:busy?null:clearForm,child:const Text('Cancel editing')),
    ])),
    if(refs.isEmpty)_panel(Column(children:[const Icon(Icons.contacts_outlined,size:34,color:AppPalette.gold),const SizedBox(height:8),const Text('No reference contacts added yet.')]),delay:40),
    ...refs.asMap().entries.map((entry){final r=entry.value;final id=r['referenceId']?.toString()??'';return AdminFadeIn(delay:Duration(milliseconds:30*entry.key+40),child:_panel(Row(children:[
      Container(width:42,height:42,decoration:const BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[AppPalette.gold,AppPalette.champagne])),child:Center(child:Text((r['name']?.toString().isNotEmpty==true?r['name'].toString()[0]:'R').toUpperCase(),style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700)))),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(r['name']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
        Text('${r['relationshipWithUser']??''} · ${r['phoneNumber']??''} · ${r['cityName']??''}',style:const TextStyle(fontSize:12,color:AppPalette.secondary)),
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
  bool loading=true,busy=false;String? error;List<Map<String,dynamic>> mentors=[];Map<String,dynamic>? current,suggestion;
  @override void initState(){super.initState();load();}
  Future<void> load()async{setState(() { loading=true; error=null; });try{final r=await Future.wait([widget.apiClient.get('/user/mentors',authenticated:true),widget.apiClient.get('/user/mentor',authenticated:true),widget.apiClient.get('/user/mentor/suggestion',authenticated:true)]);final m=r[0]['data'];mentors=m is List?m.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];current=r[1]['data'] is Map?Map<String,dynamic>.from(r[1]['data']):null;suggestion=r[2]['data'] is Map?Map<String,dynamic>.from(r[2]['data']):null;}catch(e){error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> select(String id)async{setState(()=>busy=true);try{await widget.apiClient.post('/user/mentor',body:{'mentorUserId':id},authenticated:true);await load();}catch(e){setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
  Widget _mentorTile(Map<String,dynamic>? m,{bool highlight=false,Widget? trailing,String subtitle=''})=>Container(
    decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:highlight?AppPalette.gold:AppPalette.border,width:highlight?2:1),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.04),blurRadius:8,offset:const Offset(0,3))]),
    padding:const EdgeInsets.all(14),
    child:Row(children:[
      Container(width:44,height:44,decoration:BoxDecoration(shape:BoxShape.circle,gradient:highlight?const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]):null,color:highlight?null:AppPalette.champagne),child:Icon(Icons.support_agent,color:AppPalette.maroon)),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(m==null?'No mentor selected':'${m['firstName']??''} ${m['lastName']??''}',style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
        if(subtitle.isNotEmpty)Text(subtitle,style:const TextStyle(fontSize:12,color:AppPalette.secondary)),
      ])),
      if(trailing!=null)trailing,
    ]),
  );
  @override Widget build(BuildContext context){
    if(loading)return ListView(padding:const EdgeInsets.all(14),children:const [AdminShimmer(height:30,width:160,borderRadius:8),SizedBox(height:16),AdminShimmer(height:72,borderRadius:16),SizedBox(height:12),AdminShimmer(height:72,borderRadius:16)]);
    return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(14),children:[
    const Text('Your mentor can guide you through your matrimony journey.',style:TextStyle(color:AppPalette.secondary,fontSize:12)),
    const SizedBox(height:12),
    if(error!=null)Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:AppPalette.error.withValues(alpha:.25))),child:Row(children:[const Icon(Icons.error_outline,color:AppPalette.error,size:19),const SizedBox(width:9),Expanded(child:Text(error!,style:const TextStyle(color:AppPalette.error,fontSize:12)))])),
    AdminFadeIn(child:Padding(padding:const EdgeInsets.only(bottom:12),child:_mentorTile(current,subtitle:'Currently assigned mentor'))),
    if(suggestion!=null)AdminFadeIn(delay:const Duration(milliseconds:30),child:Padding(padding:const EdgeInsets.only(bottom:16),child:_mentorTile(suggestion,highlight:true,subtitle:'Suggested mentor',trailing:FilledButton(onPressed:busy?null:()=>select(suggestion!['mentorUserId'].toString()),child:const Text('Select'))))),
    Padding(padding:const EdgeInsets.only(bottom:10),child:Row(children:[const Icon(Icons.groups_outlined,size:16,color:AppPalette.maroon),const SizedBox(width:7),const Text('Available mentors',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))])),
    if(mentors.isEmpty)Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:AppPalette.border)),child:const Text('No mentors are currently available in your location. Contact the VedicVivah team for assistance.',style:TextStyle(color:AppPalette.secondary))),
    ...mentors.asMap().entries.map((entry){final m=entry.value;final id=m['mentorUserId']?.toString()??'';return AdminFadeIn(delay:Duration(milliseconds:30*entry.key+60),child:Padding(padding:const EdgeInsets.only(bottom:10),child:_mentorTile(m,trailing:OutlinedButton(onPressed:busy||id.isEmpty?null:()=>select(id),child:const Text('Select')))));}),
  ]));}
}
