import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../domain/marital_status.dart';
import '../../../../core/widgets/premium_select_field.dart';

class UserProfileEditorScreen extends StatefulWidget{
  const UserProfileEditorScreen({super.key,required this.apiClient});final ApiClient apiClient;
  @override State<UserProfileEditorScreen> createState()=>_UserProfileEditorScreenState();
}
class _UserProfileEditorScreenState extends State<UserProfileEditorScreen>{
  bool loading=true,busy=false;String? error,notice;Map<String,dynamic> profile={};
  final Map<String,List<Map<String,dynamic>>> options={};
  final Set<String> _loadingOptions={};
  final Map<String,String> _optionErrors={};
  final Map<String,int> _optionRequestTokens={};
  final Map<String,TextEditingController> fields={};
  static const keys=[
    'firstName','lastName','dateOfBirth','gender','timeOfBirth','birthPlace','birthCountryId','birthStateId','birthCityId','disabilityStatus','disabilityDetails','heightFeet','heightInches','weight',
    'religionId','casteId','subCasteId','community','motherTongue','motherTongueId',
    'education','qualification','course','occupation','profession','qualificationId','educationFieldId','courseId','occupationId','professionId','workType','yearlyIncome',
    'fatherName','motherName','brother','sister','marriedBrotherCount','marriedSisterCount','nanajiName','mosalSurname','maritalStatus',
    'countryId','stateId','cityId','pinCode','nativePlace','area','residenceType','areaInSqFt','roomCount','aboutMe'
  ];
  @override void initState(){super.initState();for(final k in keys){fields[k]=TextEditingController();}load();}
  @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
  String val(String key)=>fields[key]!.text.trim();
  String? str(String key)=>val(key).isEmpty?null:val(key);
  int? integer(String key)=>int.tryParse(val(key));
  num? number(String key)=>num.tryParse(val(key));
  @override Widget build(BuildContext context){if(loading)return const Center(child:CircularProgressIndicator(color:AppPalette.maroon));return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(14),children:[
    const Text('Your biodata',style:TextStyle(fontSize:22,color:AppPalette.darkMaroon)),
    if(error!=null)Card(child:Padding(padding:const EdgeInsets.all(10),child:Text(error!,style:const TextStyle(color:AppPalette.error)))),
    if(notice!=null)Card(child:Padding(padding:const EdgeInsets.all(10),child:Text(notice!,style:const TextStyle(color:AppPalette.maroon)))),
    section('Personal information',[
      field('First name','firstName'),field('Last name','lastName'),field('Date of birth','dateOfBirth'),field('Gender','gender'),field('Time of birth','timeOfBirth'),
      field('Birth country','birthCountryId',numeric:true),field('Birth state','birthStateId',numeric:true),field('Birth city','birthCityId',numeric:true),
      field('Disability status','disabilityStatus'),if(val('disabilityStatus').toLowerCase()=='true')field('Disability details','disabilityDetails'),
      field('Height feet','heightFeet',numeric:true),field('Height inches','heightInches',numeric:true),field('Weight (kg)','weight',numeric:true),
    ],()=>savePersonal()),
    section('Religion & community',[
      field('Religion','religionId'),field('Caste','casteId'),field('Sub-caste','subCasteId'),field('Community','community'),field('Mother tongue','motherTongueId'),
    ],()=>saveCommunity()),
    section('Education & career',[
      field('Education','education'),field('Qualification','qualification'),field('Course','course'),field('Occupation','occupation'),field('Profession','profession'),field('Work type','workType'),
      // Web labels professionId "Occupation" and occupationId "Work Type"
      // (its own data binding, not a Flutter choice) — field keys below are
      // unchanged, only the on-screen labels are swapped to match Web.
      field('Education field','educationFieldId'),field('Qualification','qualificationId'),field('Course','courseId'),field('Work type','occupationId'),field('Occupation','professionId'),field('Yearly income','yearlyIncome',numeric:true),
    ],()=>saveCareer()),
    section('Family information',[
      field('Father name','fatherName'),field('Mother name','motherName'),field('Brothers','brother'),field('Sisters','sister'),field('Married brothers count','marriedBrotherCount',numeric:true),field('Married sisters count','marriedSisterCount',numeric:true),field('Nanaji name','nanajiName'),field('Mosal surname','mosalSurname'),field('Marital status','maritalStatus'),
    ],()=>saveFamily()),
    section('Location & residence',[
      field('Country','countryId'),field('State','stateId'),field('City','cityId'),field('PIN code','pinCode'),field('Native place','nativePlace'),field('Area / locality','area'),field('Residence type','residenceType'),field('Area (sq ft)','areaInSqFt',numeric:true),field('Room count','roomCount',numeric:true),
    ],()=>saveLocation()),
    section('About me',[field('About me','aboutMe',lines:4)],()=>saveAbout()),
    Card(color:AppPalette.surface,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Review status: ${profile['approvalStatus']??'Unknown'}'),
      Text('Profile visibility: ${profile['visibilityStatus']??'Unknown'}'),
      if(profile['rejectionReason']!=null)Text('Review note: ${profile['rejectionReason']}',style:const TextStyle(color:AppPalette.error)),
      Wrap(spacing:8,children:[
        OutlinedButton(onPressed:busy?null:()=>run(() async { await widget.apiClient.patch('/user-profile/visibility',body:{'status':'Visible'},authenticated:true); }),child:const Text('Make visible')),
        OutlinedButton(onPressed:busy?null:()=>run(() async { await widget.apiClient.patch('/user-profile/visibility',body:{'status':'Hidden'},authenticated:true); }),child:const Text('Hide profile')),
      ]),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:()=>run(() async { await widget.apiClient.post('/user-profile/submit-for-review',body:{},authenticated:true); }),child:const Text('Submit profile for review'))),
    ]))),
  ]));}
  Widget field(String label,String key,{bool numeric=false,int lines=1}) {
    if(key=='dateOfBirth')return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:fields[key],readOnly:true,decoration:const InputDecoration(labelText:'Date of birth',filled:true,suffixIcon:Icon(Icons.calendar_month)),onTap:()async{
      final now=DateTime.now();final maxDate=DateTime(now.year-18,now.month,now.day);final existing=DateTime.tryParse(val(key));final initial=existing!=null&&existing.isBefore(maxDate)?existing:maxDate;
      final picked=await showDatePicker(context:context,initialDate:initial,firstDate:DateTime(1900),lastDate:maxDate);
      if(picked!=null)setState(()=>fields[key]!.text='${picked.year.toString().padLeft(4,'0')}-${picked.month.toString().padLeft(2,'0')}-${picked.day.toString().padLeft(2,'0')}');
    }));
    if(key=='timeOfBirth')return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:fields[key],readOnly:true,decoration:const InputDecoration(labelText:'Time of birth',filled:true,suffixIcon:Icon(Icons.access_time)),onTap:()async{final picked=await showTimePicker(context:context,initialTime:TimeOfDay.now());if(picked!=null)setState(()=>fields[key]!.text='${picked.hour.toString().padLeft(2,'0')}:${picked.minute.toString().padLeft(2,'0')}');}));
    const choices=<String,List<String>>{'gender':['Male','Female','Other'],'disabilityStatus':['false','true'],'maritalStatus':kMaritalStatusOptions,'residenceType':['Owned','Rented','Family','Other']};
    if(choices.containsKey(key)){final values=choices[key]!;final current=val(key);return Padding(padding:const EdgeInsets.only(bottom:8),child:PremiumSelectField<String>(label:label,value:values.contains(current)?current:null,options:values.map((v)=>PremiumSelectOption<String>(value:v,label:key=='disabilityStatus'?(v=='true'?'Yes':'No'):kMaritalStatusLabels[v]??v)).toList(),onChanged:(v)=>setState(()=>fields[key]!.text=v??''),emptyText:'No options available.'));}
    const ids={'religionId','casteId','subCasteId','motherTongueId','qualificationId','educationFieldId','courseId','occupationId','professionId','countryId','stateId','cityId','birthCountryId','birthStateId','birthCityId'};
    if(ids.contains(key))return selectField(label,key);
    const readOnlyNames={'motherTongue','education','qualification','course','occupation','profession'};
    return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:fields[key],readOnly:readOnlyNames.contains(key),keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,maxLines:lines,decoration:InputDecoration(labelText:label,filled:true)));
  }
  Widget selectField(String label,String key){
    final current=integer(key);final list=options[key]??const <Map<String,dynamic>>[];
    final value=list.any((x)=>(x['id'] as num?)?.toInt()==current)?current:null;
    const parentKeys=<String,String>{'casteId':'religionId','subCasteId':'casteId','courseId':'educationFieldId','professionId':'occupationId','stateId':'countryId','cityId':'stateId','birthStateId':'birthCountryId','birthCityId':'birthStateId'};
    final parent=parentKeys[key];
    final parentReady=parent==null||integer(parent)!=null;
    return Padding(padding:const EdgeInsets.only(bottom:8),child:PremiumSelectField<int>(
      label:label,value:value,
      options:list.map((x)=>PremiumSelectOption<int>(value:(x['id'] as num).toInt(),label:x['name'].toString())).toList(),
      onChanged:parentReady? (v)=>changeOption(key,v):null,
      enabled:parentReady,loading:_loadingOptions.contains(key),errorText:_optionErrors[key],
      emptyText:_optionErrors[key]??'No $label options are available.',
    ));
  }
  Future<void> fetchOptions(String key,String path,{bool showLoading=false})async{
    final token=(_optionRequestTokens[key]??0)+1;_optionRequestTokens[key]=token;
    if(showLoading&&mounted)setState((){_loadingOptions.add(key);_optionErrors.remove(key);});
    try{
      final r=await widget.apiClient.get(path,authenticated:true);
      if(_optionRequestTokens[key]!=token)return;
      final d=r['data'];
      options[key]=d is List?d.whereType<Map>().map((raw){final x=Map<String,dynamic>.from(raw);if(path.contains('/locations/countries'))return {'id':x['countryId'],'name':x['countryName']};if(path.contains('/locations/states'))return {'id':x['stateId'],'name':x['stateName']};if(path.contains('/locations/cities'))return {'id':x['cityId'],'name':x['cityName']};return x;}).toList():[];
      _optionErrors.remove(key);
    }catch(error){
      if(_optionRequestTokens[key]==token){options[key]=[];_optionErrors[key]=error.toString().replaceFirst('ApiException: ','');}
    }finally{
      if(_optionRequestTokens[key]==token&&mounted){
        _loadingOptions.remove(key);
        if(showLoading)setState((){});
      }
    }
  }
  Future<void> changeOption(String key,int? value)async{
    const nameFields=<String,String>{'motherTongueId':'motherTongue','birthCityId':'birthPlace','qualificationId':'qualification','educationFieldId':'education','courseId':'course','occupationId':'occupation','professionId':'profession'};
    const dependencies=<String,Map<String,String>>{
      'religionId':{'casteId':'/reference-data/castes?religionId='},
      'casteId':{'subCasteId':'/reference-data/sub-castes?casteId='},
      'educationFieldId':{'courseId':'/reference-data/courses?educationFieldId='},
      'occupationId':{'professionId':'/reference-data/professions?occupationId='},
      'countryId':{'stateId':'/locations/states?countryId='},
      'stateId':{'cityId':'/locations/cities?stateId='},
      'birthCountryId':{'birthStateId':'/locations/states?countryId='},
      'birthStateId':{'birthCityId':'/locations/cities?stateId='},
    };
    const clearChildren=<String,List<String>>{'religionId':['casteId','subCasteId'],'casteId':['subCasteId'],'educationFieldId':['courseId'],'occupationId':['professionId'],'countryId':['stateId','cityId'],'stateId':['cityId'],'birthCountryId':['birthStateId','birthCityId'],'birthStateId':['birthCityId']};
    const pairedNames=<String,String>{'courseId':'course','professionId':'profession','birthCityId':'birthPlace'};
    setState((){
      fields[key]!.text=value?.toString()??'';
      final nameKey=nameFields[key];
      if(nameKey!=null){String? selectedName;for(final option in options[key]??[]){if((option['id'] as num?)?.toInt()==value){selectedName=option['name']?.toString();break;}}fields[nameKey]!.text=selectedName??'';}
      for(final child in clearChildren[key]??const <String>[]){
        fields[child]!.clear();
        options[child]=[];
        _optionErrors.remove(child);
        _loadingOptions.remove(child);
        _optionRequestTokens[child]=(_optionRequestTokens[child]??0)+1;
        final paired=pairedNames[child];if(paired!=null)fields[paired]!.clear();
      }
      if(value!=null){for(final child in dependencies[key]?.keys??const <String>[]){_loadingOptions.add(child);}}
    });
    if(value==null)return;
    for(final entry in dependencies[key]?.entries??const <MapEntry<String,String>>[]){
      await fetchOptions(entry.key,'${entry.value}$value',showLoading:true);
    }
  }
  Widget section(String title,List<Widget> children,Future<void> Function() save)=>Card(color:AppPalette.surface,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:const BorderSide(color:AppPalette.border)),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(title,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),const SizedBox(height:10),...children,
    SizedBox(width:double.infinity,child:OutlinedButton(onPressed:busy?null:()=>run(save),child:Text('Save $title'))),
  ])));
  Future<void> load()async{setState(() { loading=true; error=null; });try{final r=await widget.apiClient.get('/user-profile',authenticated:true);final d=r['data'];if(d is Map){profile=Map<String,dynamic>.from(d);for(final k in keys){fields[k]!.text=profile[k]?.toString()??'';}if(fields['dateOfBirth']!.text.startsWith('0001-'))fields['dateOfBirth']!.clear();await loadMasterData();}}catch(e){error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> loadMasterData()async{
    final base=<String,String>{
      'religionId':'/reference-data/religions','motherTongueId':'/reference-data/mother-tongues',
      'qualificationId':'/reference-data/qualifications','educationFieldId':'/reference-data/education-fields',
      'occupationId':'/reference-data/occupations','countryId':'/locations/countries','birthCountryId':'/locations/countries',
    };
    for(final e in base.entries){await fetchOptions(e.key,e.value);}
    final religion=integer('religionId'),caste=integer('casteId'),education=integer('educationFieldId'),occupation=integer('occupationId'),country=integer('countryId'),state=integer('stateId'),birthCountry=integer('birthCountryId'),birthState=integer('birthStateId');
    if(religion!=null)await fetchOptions('casteId','/reference-data/castes?religionId=$religion');
    if(caste!=null)await fetchOptions('subCasteId','/reference-data/sub-castes?casteId=$caste');
    if(education!=null)await fetchOptions('courseId','/reference-data/courses?educationFieldId=$education');
    if(occupation!=null)await fetchOptions('professionId','/reference-data/professions?occupationId=$occupation');
    if(country!=null)await fetchOptions('stateId','/locations/states?countryId=$country');
    if(state!=null)await fetchOptions('cityId','/locations/cities?stateId=$state');
    if(birthCountry!=null)await fetchOptions('birthStateId','/locations/states?countryId=$birthCountry');
    if(birthState!=null)await fetchOptions('birthCityId','/locations/cities?stateId=$birthState');
  }
  Future<void> run(Future<void> Function() fn)async{setState(() { busy=true; error=null; notice=null; });try{await fn();if(mounted)setState(()=>notice='Changes saved successfully.');await load();}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> savePersonal()async{
    final dob=DateTime.tryParse(val('dateOfBirth'));final now=DateTime.now();
    final minDate=DateTime(now.year-18,now.month,now.day);
    if(str('firstName')==null||dob==null||str('gender')==null)throw Exception('First name, a valid date of birth and gender are required.');
    if(dob.isAfter(minDate))throw Exception('You must be at least 18 years old.');
    if(!const ['Male','Female','Other'].contains(val('gender')))throw Exception('Select a valid gender.');
    await widget.apiClient.patch('/user-profile/personal',body:{
      'personal':{'firstName':val('firstName'),'lastName':str('lastName'),'dateOfBirth':val('dateOfBirth'),'gender':val('gender'),'timeOfBirth':str('timeOfBirth'),'birthPlace':str('birthPlace'),'birthCountryId':integer('birthCountryId'),'birthStateId':integer('birthStateId'),'birthCityId':integer('birthCityId'),'disabilityStatus':val('disabilityStatus').toLowerCase()=='true','disabilityDetails':str('disabilityDetails')},
      'physical':{'heightFeet':integer('heightFeet'),'heightInches':integer('heightInches'),'weight':number('weight')},'rowVersion':profile['rowVersion']
    },authenticated:true);
  }
  Future<void> saveCommunity()async=>widget.apiClient.patch('/user-profile/community',body:{'religionId':integer('religionId'),'casteId':integer('casteId'),'subCasteId':integer('subCasteId'),'community':str('community'),'motherTongue':str('motherTongue'),'motherTongueId':integer('motherTongueId'),'rowVersion':profile['rowVersion']},authenticated:true);
  Future<void> saveCareer()async=>widget.apiClient.patch('/user-profile/education-career',body:{'education':str('education'),'qualification':str('qualification'),'course':str('course'),'occupation':str('occupation'),'profession':str('profession'),'workType':str('workType'),'yearlyIncome':number('yearlyIncome'),'qualificationId':integer('qualificationId'),'educationFieldId':integer('educationFieldId'),'courseId':integer('courseId'),'occupationId':integer('occupationId'),'professionId':integer('professionId'),'rowVersion':profile['rowVersion']},authenticated:true);
  Future<void> saveFamily()async=>widget.apiClient.patch('/user-profile/family',body:{'fatherName':str('fatherName'),'motherName':str('motherName'),'brother':str('brother'),'sister':str('sister'),'marriedBrotherCount':integer('marriedBrotherCount'),'marriedSisterCount':integer('marriedSisterCount'),'nanajiName':str('nanajiName'),'mosalSurname':str('mosalSurname'),'maritalStatus':str('maritalStatus'),'rowVersion':profile['rowVersion']},authenticated:true);
  Future<void> saveLocation()async=>widget.apiClient.patch('/user-profile/location-residence',body:{'countryId':integer('countryId'),'stateId':integer('stateId'),'cityId':integer('cityId'),'pinCode':str('pinCode'),'nativePlace':str('nativePlace'),'area':str('area'),'residenceType':str('residenceType'),'areaInSqFt':number('areaInSqFt'),'roomCount':integer('roomCount'),'rowVersion':profile['rowVersion']},authenticated:true);
  Future<void> saveAbout()async=>widget.apiClient.patch('/user-profile/about',body:{'aboutMe':str('aboutMe'),'rowVersion':profile['rowVersion']},authenticated:true);
}
