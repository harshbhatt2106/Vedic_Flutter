import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../domain/marital_status.dart';
import '../../../../core/widgets/premium_select_field.dart';
import '../../../../core/widgets/top_toast.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';

class UserProfileEditorScreen extends StatefulWidget{
  const UserProfileEditorScreen({super.key,required this.apiClient,this.initialSection,this.onOpenReferences,this.onOpenPhotos});
  final ApiClient apiClient;
  final VoidCallback? onOpenReferences;
  final VoidCallback? onOpenPhotos;
  // One of _UserProfileEditorScreenState._sectionIds, e.g. from the
  // dashboard's "what's missing" chips, so tapping one opens straight to
  // that wizard card instead of wherever the user last left off.
  final String? initialSection;
  @override State<UserProfileEditorScreen> createState()=>UserProfileEditorScreenState();
}
class UserProfileEditorScreenState extends State<UserProfileEditorScreen>{
  bool loading=true,busy=false;String? error;Map<String,dynamic> profile={};
  // Which wizard card is currently shown. Only one card is visible
  // at a time now - the user must complete it before the next one unlocks -
  // per the explicit request to gate progress section-by-section rather than
  // show every section open at once.
  int activeStep=0;
  final List<GlobalKey> _stepItemKeys=List.generate(9,(_)=>GlobalKey());
  int photoCount=0,referenceCount=0;
  final Set<int> selectedHobbyIds={},selectedHabitIds={};
  final Map<String,List<Map<String,dynamic>>> options={};
  final Set<String> _loadingOptions={};
  final Map<String,String> _optionErrors={};
  final Map<String,int> _optionRequestTokens={};
  final Map<String,TextEditingController> fields={};
  static const keys=[
    'firstName','lastName','dateOfBirth','gender','timeOfBirth','birthPlace','birthCountryId','birthStateId','birthCityId','disabilityStatus','disabilityDetails','heightFeet','heightInches','weight',
    'religionId','casteId','subCasteId','community','motherTongue','motherTongueId',
    'education','qualification','course','occupation','profession','qualificationId','educationFieldId','courseId','occupationId','professionId','workType','yearlyIncome',
    'fatherName','motherName','brother','sister','marriedBrotherCount','marriedSisterCount','nanajiName','mosalSurname','maritalStatus','familyYearlyIncome','isYearlyIncomePrivate',
    'countryId','stateId','cityId','pinCode','nativePlace','area','residenceType','areaInSqFt','roomCount','aboutMe'
  ];
  // Same order as the cards _wizardSections() builds, so a requested id maps
  // 1:1 onto activeStep.
  static const _sectionIds=['personal','community','education','family','location','about','hobbies-habits','references'];
  void _jumpToSection(String? sectionId){
    if(sectionId==null||!mounted)return;
    final idx=_sectionIds.indexOf(sectionId);
    // Can view an already-unlocked section, never jump ahead of the lock.
    if(idx>=0)setState(()=>activeStep=idx.clamp(0,_unlockedUpTo));
  }
  @override void initState(){super.initState();for(final k in keys){fields[k]=TextEditingController();}load().then((_)=>_jumpToSection(widget.initialSection));}
  @override void didUpdateWidget(covariant UserProfileEditorScreen oldWidget){
    super.didUpdateWidget(oldWidget);
    if(widget.initialSection!=null&&widget.initialSection!=oldWidget.initialSection)_jumpToSection(widget.initialSection);
  }
  @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
  String val(String key)=>fields[key]!.text.trim();
  String? str(String key)=>val(key).isEmpty?null:val(key);
  int? integer(String key)=>int.tryParse(val(key));
  num? number(String key)=>num.tryParse(val(key));
  bool _sectionComplete(List<String> keys)=>keys.every((k)=>val(k).isNotEmpty);
  // Every field in each wizard card is now mandatory (not just the subset Web
  // treats as "required") before the user can move on to the next card - a
  // deliberate product decision for the mobile app, not a Web-parity mirror.
  // The 8 entries line up 1:1 with the 8 cards rendered in the wizard below.
  List<bool> get _wizardSectionsComplete=>[
    _sectionComplete(['firstName','lastName','dateOfBirth','gender','timeOfBirth','birthCountryId','birthStateId','birthCityId','disabilityStatus','heightFeet','heightInches','weight'])&&(val('disabilityStatus').toLowerCase()!='true'||str('disabilityDetails')!=null),
    _sectionComplete(['religionId','casteId','subCasteId','community','motherTongueId']),
    _sectionComplete(['qualificationId','courseId','educationFieldId','occupationId','professionId','yearlyIncome']),
    _sectionComplete(['fatherName','motherName','brother','sister','marriedBrotherCount','marriedSisterCount','nanajiName','mosalSurname','maritalStatus'])&&(val('isYearlyIncomePrivate').toLowerCase()=='true'||str('familyYearlyIncome')!=null),
    _sectionComplete(['countryId','stateId','cityId','pinCode','nativePlace','area','residenceType','areaInSqFt','roomCount']),
    _sectionComplete(['aboutMe']),
    selectedHobbyIds.isNotEmpty&&selectedHabitIds.isNotEmpty,
    referenceCount>=3,
  ];
  // The furthest section the user has unlocked: every card before it is
  // complete, so it (and everything before it) can be freely revisited, but
  // nothing after it can be jumped to until it is completed too.
  int get _unlockedUpTo{final complete=_wizardSectionsComplete;final i=complete.indexWhere((x)=>!x);return i==-1?complete.length-1:i;}
  // The eight wizard cards include Reference Contacts. Photos remain an
  // independent ninth completion requirement on their existing workspace tab.
  List<bool> get _overallComplete=>[..._wizardSectionsComplete, photoCount>0];
  int get _totalSections=>_overallComplete.length;
  int get _completionDone=>_overallComplete.where((x)=>x).length;
  int get _completionPercent=>(_completionDone/_totalSections*100).round();
  static const _sectionTitles=['Personal information','Religion & community','Education & career','Family information','Location & residence','About me','Hobbies & habits','Reference Contacts','Photo'];
  List<String> _missingFieldsForStep(int index){
    final fieldLabels=<String,String>{
      'firstName':'First name','lastName':'Last name','dateOfBirth':'Date of birth','gender':'Gender','timeOfBirth':'Time of birth',
      'birthCountryId':'Birth country','birthStateId':'Birth state','birthCityId':'Birth city','disabilityStatus':'Disability status','disabilityDetails':'Disability details',
      'heightFeet':'Height feet','heightInches':'Height inches','weight':'Weight (kg)',
      'religionId':'Religion','casteId':'Caste','subCasteId':'Sub-caste','community':'Community','motherTongueId':'Mother tongue',
      'qualificationId':'Education level','courseId':'Course / degree','educationFieldId':'Specialization','professionId':'Occupation','occupationId':'Work type','yearlyIncome':'Yearly income',
      'fatherName':'Father name','motherName':'Mother name','brother':'Brothers','sister':'Sisters','marriedBrotherCount':'Married brothers count','marriedSisterCount':'Married sisters count','nanajiName':'Nanaji name','mosalSurname':'Mosal surname','maritalStatus':'Marital status','familyYearlyIncome':'Family annual income',
      'countryId':'Country','stateId':'State','cityId':'City','pinCode':'PIN code','nativePlace':'Native place','area':'Area / locality','residenceType':'Residence type','areaInSqFt':'Area (sq ft)','roomCount':'Room count',
      'aboutMe':'About me'
    };
    final requiredKeys=<List<String>>[
      ['firstName','lastName','dateOfBirth','gender','timeOfBirth','birthCountryId','birthStateId','birthCityId','disabilityStatus','heightFeet','heightInches','weight'],
      ['religionId','casteId','subCasteId','community','motherTongueId'],
      ['qualificationId','courseId','educationFieldId','professionId','occupationId','yearlyIncome'],
      ['fatherName','motherName','brother','sister','marriedBrotherCount','marriedSisterCount','nanajiName','mosalSurname','maritalStatus'],
      ['countryId','stateId','cityId','pinCode','nativePlace','area','residenceType','areaInSqFt','roomCount'],
      ['aboutMe'],
    ];
    if(index>=0&&index<requiredKeys.length){
      final missing=requiredKeys[index].where((key)=>val(key).isEmpty).map((key)=>fieldLabels[key]!).toList();
      if(index==0&&val('disabilityStatus').toLowerCase()=='true'&&val('disabilityDetails').isEmpty)missing.add('Disability details');
      if(index==3&&val('isYearlyIncomePrivate').toLowerCase()!='true'&&val('familyYearlyIncome').isEmpty)missing.add('Family annual income');
      return missing;
    }
    if(index==6)return [if(selectedHobbyIds.isEmpty)'Hobbies',if(selectedHabitIds.isEmpty)'Habits'];
    if(index==7)return referenceCount>=3?[]:['Reference contacts (add ${3-referenceCount} more)'];
    if(index==8)return photoCount>0?[]:['At least one profile photo'];
    return [];
  }
  List<String> get _incompleteSectionDetails=>List.generate(_totalSections,(i)=>i).where((i)=>!_overallComplete[i]).map((i)=>'${_sectionTitles[i]} — missing: ${_missingFieldsForStep(i).join(', ')}').toList();
  Future<void> refreshReferenceCount()async{
    try{final r=await widget.apiClient.get('/user-references',authenticated:true);final d=r['data'];if(mounted)setState(()=>referenceCount=d is List?d.length:0);}catch(_){}
  }
  bool get _canSubmitForReview=>photoCount>0&&referenceCount>=3&&_wizardSectionsComplete.every((x)=>x);
  bool get _isPendingReview=>profile['approvalStatus']?.toString()=='SubmittedForReview';
  Widget _completionHeader(){final done=_completionDone;final percent=_completionPercent;
    return Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:AppPalette.border)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Text('$done of $_totalSections sections complete',style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600,color:AppPalette.ink))),Text('$percent%',style:const TextStyle(color:AppPalette.maroon,fontWeight:FontWeight.w700))]),
      const SizedBox(height:8),
      ClipRRect(borderRadius:BorderRadius.circular(20),child:LinearProgressIndicator(value:percent/100,minHeight:7,backgroundColor:AppPalette.champagne,color:AppPalette.maroon)),
      const SizedBox(height:10),
      Stack(
        alignment:Alignment.centerRight,
        children:[
          SingleChildScrollView(
            scrollDirection:Axis.horizontal,
            physics:const BouncingScrollPhysics(),
            child:Row(children:List.generate(_overallComplete.length,(i){
              final isWizardStep=i<_wizardSectionsComplete.length;
              final unlocked=isWizardStep&&i<=_unlockedUpTo;
              final complete=_overallComplete[i];
              final isActive=isWizardStep&&i==activeStep;
              final color=complete?const Color(0xFF287A55):isActive?AppPalette.maroon:AppPalette.secondary;
              final labels=const ['Personal','Religion','Education','Family','Location','About me','Hobbies','References','Photo'];
              return SizedBox(key:_stepItemKeys[i],width:70,child:GestureDetector(
                onTap:isWizardStep
                  ?(unlocked?(){
                    setState(()=>activeStep=i);
                    WidgetsBinding.instance.addPostFrameCallback((_){
                      final itemContext=_stepItemKeys[i].currentContext;
                      if(itemContext!=null)Scrollable.ensureVisible(itemContext,duration:const Duration(milliseconds:280),curve:Curves.easeOutCubic,alignment:.5);
                    });
                  }:null)
                  : (i==8?widget.onOpenPhotos:null),
                child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:Column(children:[
                  Container(width:27,height:27,alignment:Alignment.center,decoration:BoxDecoration(shape:BoxShape.circle,color:complete?color.withValues(alpha:.15):isActive?color:AppPalette.champagne.withValues(alpha:.4),border:isActive?Border.all(color:AppPalette.darkMaroon,width:2):null),
                    child:complete?Icon(Icons.check,size:15,color:color):isWizardStep?(unlocked?Text('${i+1}',style:TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:Colors.white)):const Icon(Icons.lock_outline,size:12,color:AppPalette.secondary)):const Icon(Icons.photo_outlined,size:13,color:AppPalette.secondary),
                  ),
                  const SizedBox(height:5),
                  Text(labels[i],maxLines:2,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:9,height:1.15,fontWeight:isActive?FontWeight.w700:FontWeight.w500,color:isActive?AppPalette.darkMaroon:AppPalette.secondary)),
                ])),
              ));
            })),
          ),
          IgnorePointer(child:Container(
            width:34,height:48,
            decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.centerLeft,end:Alignment.centerRight,colors:[AppPalette.surface.withValues(alpha:0),AppPalette.surface])),
            alignment:Alignment.centerRight,
            child:Icon(Icons.chevron_right_rounded,size:21,color:AppPalette.maroon.withValues(alpha:.85)),
          )),
        ],
      ),
      const SizedBox(height:4),
      Row(mainAxisAlignment:MainAxisAlignment.end,children:[
        Icon(Icons.swipe_rounded,size:12,color:AppPalette.secondary.withValues(alpha:.8)),
        const SizedBox(width:4),
        Text('Swipe to see all 9 sections',style:TextStyle(fontSize:10,color:AppPalette.secondary.withValues(alpha:.9))),
      ]),
      if(_incompleteSectionDetails.isNotEmpty)Padding(
        padding:const EdgeInsets.only(top:10),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Still to complete',style:TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
          const SizedBox(height:5),
          ..._incompleteSectionDetails.map((detail)=>Padding(padding:const EdgeInsets.only(bottom:3),child:Text('• $detail',style:const TextStyle(fontSize:10.5,height:1.35,color:AppPalette.secondary)))),
        ]),
      ),
    ]));
  }
  List<Widget> _wizardSections()=>[
    section('Personal information',Icons.badge_outlined,_wizardSectionsComplete[0],0,[
      field('First name','firstName'),field('Last name','lastName'),field('Date of birth','dateOfBirth'),field('Gender','gender'),field('Time of birth','timeOfBirth'),
      field('Birth country','birthCountryId',numeric:true),field('Birth state','birthStateId',numeric:true),field('Birth city','birthCityId',numeric:true),
      field('Disability status','disabilityStatus'),if(val('disabilityStatus').toLowerCase()=='true')field('Disability details','disabilityDetails'),
      field('Height feet','heightFeet',numeric:true),field('Height inches','heightInches',numeric:true),field('Weight (kg)','weight',numeric:true),
    ],()=>savePersonal()),
    section('Religion & community',Icons.diversity_3_outlined,_wizardSectionsComplete[1],1,[
      field('Religion','religionId'),field('Caste','casteId'),field('Sub-caste','subCasteId'),field('Community','community'),field('Mother tongue','motherTongueId'),
    ],()=>saveCommunity()),
    section('Education & career',Icons.school_outlined,_wizardSectionsComplete[2],2,[
      // Mirrors CompleteProfilePage.tsx's education section exactly: 5 select
      // fields only (Education Level, Course/Degree, Specialization,
      // Occupation, Work Type). The plain-text education/qualification/
      // course/occupation/profession/workType strings are write-only copies
      // Web derives from these same selections (see nameFields below) and
      // never shows as separate inputs — rendering them here too was
      // duplicating every one of these fields on screen.
      field('Education level','qualificationId'),field('Course / degree','courseId'),field('Specialization','educationFieldId'),field('Occupation','professionId'),field('Work type','occupationId'),field('Yearly income','yearlyIncome',numeric:true),
    ],()=>saveCareer()),
    section('Family information',Icons.family_restroom_outlined,_wizardSectionsComplete[3],3,[
      field('Father name','fatherName'),field('Mother name','motherName'),field('Brothers','brother'),field('Sisters','sister'),field('Married brothers count','marriedBrotherCount',numeric:true),field('Married sisters count','marriedSisterCount',numeric:true),field('Nanaji name','nanajiName'),field('Mosal surname','mosalSurname'),field('Marital status','maritalStatus'),
      familyIncomeField(),
    ],()=>saveFamily()),
    section('Location & residence',Icons.location_on_outlined,_wizardSectionsComplete[4],4,[
      field('Country','countryId'),field('State','stateId'),field('City','cityId'),field('PIN code','pinCode'),field('Native place','nativePlace'),field('Area / locality','area'),field('Residence type','residenceType'),field('Area (sq ft)','areaInSqFt',numeric:true),field('Room count','roomCount',numeric:true),
    ],()=>saveLocation()),
    section('About me',Icons.info_outline,_wizardSectionsComplete[5],5,[field('About me','aboutMe',lines:4)],()=>saveAbout()),
    section('Hobbies & habits',Icons.favorite_border_rounded,_wizardSectionsComplete[6],6,[
      chipGroup('Hobbies','hobbyIds',selectedHobbyIds),
      const SizedBox(height:10),
      chipGroup('Habits','habitIds',selectedHabitIds),
    ],()=>saveHobbiesHabits()),
    UserSurfaceCard(
      margin:const EdgeInsets.only(bottom:12),
      padding:const EdgeInsets.all(15),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const Icon(Icons.contacts_outlined,size:19,color:AppPalette.gold),
          const SizedBox(width:10),
          const Expanded(child:Text('Reference Contacts',style:TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))),
          UserStatusPill(label:referenceCount>=3?'COMPLETE':'INCOMPLETE',color:referenceCount>=3?const Color(0xFF287A55):AppPalette.secondary),
        ]),
        const SizedBox(height:10),
        Text('$referenceCount of 3 reference contacts added',style:const TextStyle(fontSize:13,color:AppPalette.ink,fontWeight:FontWeight.w600)),
        const SizedBox(height:5),
        if(referenceCount<3)Text('Missing: ${_missingFieldsForStep(7).join(', ')}',style:const TextStyle(fontSize:11,color:AppPalette.secondary)),
        const SizedBox(height:5),
        const Text('Add up to three people who can verify your details. You can add, edit or remove contacts on the Reference Contacts screen.',style:TextStyle(fontSize:12,height:1.4,color:AppPalette.secondary)),
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:widget.onOpenReferences,
          icon:const Icon(Icons.open_in_new_rounded,size:16),
          label:Text(referenceCount>=3?'Manage reference contacts':'Add reference contacts'),
        )),
      ]),
    ),
  ];
  @override Widget build(BuildContext context){
    if(loading)return Scaffold(backgroundColor:AppPalette.background,body:_skeleton());
    final sections=_wizardSections();
    final step=activeStep.clamp(0,sections.length-1);
    return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(14),children:[
    const Text('A complete, accurate biodata helps families and matches understand you better. Complete each section fully to unlock the next.',style:TextStyle(fontSize:12,color:AppPalette.secondary,fontFamily:'sans-serif')),
    const SizedBox(height:12),_completionHeader(),
    const SizedBox(height:14),
    if(error!=null)_banner(error!,AppPalette.error,Icons.error_outline),
    sections[step],
    AdminFadeIn(delay:const Duration(milliseconds:400),child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:AppPalette.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:AppPalette.border),boxShadow:[BoxShadow(color:AppPalette.darkMaroon.withValues(alpha:.04),blurRadius:10,offset:const Offset(0,3))]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Icon(AppIcons.shield,size:18,color:AppPalette.maroon),const SizedBox(width:8),const Text('Review & visibility',style:TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))]),
      const SizedBox(height:10),
      _statusRow('Review status',profile['approvalStatus']?.toString()??'Unknown'),
      _statusRow('Profile visibility',profile['visibilityStatus']?.toString()??'Unknown'),
      if(profile['rejectionReason']!=null)Padding(padding:const EdgeInsets.only(top:6),child:Text('Review note: ${profile['rejectionReason']}',style:const TextStyle(color:AppPalette.error,fontSize:12))),
      // Visibility is admin-only (backend's /user-profile/visibility endpoint
      // is disabled; only AdminController.SetUserVisibility can change it) —
      // shown above as a read-only status, with no user-facing toggle here.
      const SizedBox(height:10),
      if(profile['approvalStatus']?.toString()=='Approved')
        Row(children:const[Icon(Icons.check_circle_rounded,size:17,color:Color(0xFF287A55)),SizedBox(width:7),Text('Your profile is approved and live.',style:TextStyle(color:Color(0xFF287A55),fontSize:12,fontWeight:FontWeight.w600))])
      else if(_isPendingReview)
        Row(children:const[Icon(Icons.hourglass_top_rounded,size:17,color:AppPalette.secondary),SizedBox(width:7),Expanded(child:Text('Submitted - waiting for admin review.',style:TextStyle(color:AppPalette.secondary,fontSize:12,fontWeight:FontWeight.w600)))])
      else ...[
        if(!_canSubmitForReview)Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Submission is locked. Complete these items first:',style:TextStyle(color:AppPalette.secondary,fontSize:12,fontWeight:FontWeight.w600)),
          const SizedBox(height:5),
          ..._incompleteSectionDetails.map((detail)=>Padding(padding:const EdgeInsets.only(bottom:3),child:Text('• $detail',style:const TextStyle(color:AppPalette.secondary,fontSize:11,height:1.35)))),
        ])),
        SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy||!_canSubmitForReview?null:()=>run(() async { await widget.apiClient.post('/user-profile/submit-for-review',body:{},authenticated:true); }),icon:const Icon(AppIcons.taskDone,size:17,color:Color(0xFF287A55)),label:const Text('Submit profile for review'))),
      ],
    ]))),
  ]));}
  Widget _skeleton()=>ListView(padding:const EdgeInsets.all(14),children:const [
    AdminShimmer(height:36,borderRadius:8),SizedBox(height:16),
    AdminShimmer(height:220,borderRadius:16),SizedBox(height:14),
    AdminShimmer(height:140,borderRadius:16),SizedBox(height:14),
    AdminShimmer(height:180,borderRadius:16),SizedBox(height:14),
    AdminShimmer(height:160,borderRadius:16),
  ]);
  Widget _banner(String text,Color color,IconData icon)=>Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:color.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:color.withValues(alpha:.25))),child:Row(children:[Icon(icon,color:color,size:19),const SizedBox(width:9),Expanded(child:Text(text,style:TextStyle(color:color,fontSize:12)))]));
  Widget _statusRow(String label,String value)=>Padding(padding:const EdgeInsets.symmetric(vertical:2),child:Row(children:[Text('$label: ',style:const TextStyle(color:AppPalette.secondary,fontSize:12)),Text(value,style:const TextStyle(color:AppPalette.ink,fontSize:12,fontWeight:FontWeight.w600))]));
  Widget field(String label,String key,{bool numeric=false,int lines=1}) {
    if(key=='dateOfBirth')return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:fields[key],readOnly:true,decoration:const InputDecoration(labelText:'Date of birth',filled:true,suffixIcon:Icon(Icons.calendar_month,color:Color(0xFF477F91))),onTap:()async{
      final now=DateTime.now();final maxDate=DateTime(now.year-18,now.month,now.day);final existing=DateTime.tryParse(val(key));final initial=existing!=null&&existing.isBefore(maxDate)?existing:maxDate;
      final picked=await showDatePicker(context:context,initialDate:initial,firstDate:DateTime(1900),lastDate:maxDate);
      if(picked!=null)setState(()=>fields[key]!.text='${picked.year.toString().padLeft(4,'0')}-${picked.month.toString().padLeft(2,'0')}-${picked.day.toString().padLeft(2,'0')}');
    }));
    if(key=='timeOfBirth')return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:fields[key],readOnly:true,decoration:const InputDecoration(labelText:'Time of birth',filled:true,suffixIcon:Icon(Icons.access_time,color:Color(0xFF8B6A9A))),onTap:()async{final picked=await showTimePicker(context:context,initialTime:TimeOfDay.now());if(picked!=null)setState(()=>fields[key]!.text='${picked.hour.toString().padLeft(2,'0')}:${picked.minute.toString().padLeft(2,'0')}');}));
    const choices=<String,List<String>>{'gender':['Male','Female','Other'],'disabilityStatus':['false','true'],'maritalStatus':kMaritalStatusOptions,'residenceType':['Owned','Rented','Family','Other']};
    if(choices.containsKey(key)){final values=choices[key]!;final current=val(key);return Padding(padding:const EdgeInsets.only(bottom:8),child:PremiumSelectField<String>(label:label,value:values.contains(current)?current:null,options:values.map((v)=>PremiumSelectOption<String>(value:v,label:key=='disabilityStatus'?(v=='true'?'Yes':'No'):kMaritalStatusLabels[v]??v)).toList(),onChanged:(v)=>setState(()=>fields[key]!.text=v??''),emptyText:'No options available.'));}
    const ids={'religionId','casteId','subCasteId','motherTongueId','qualificationId','educationFieldId','courseId','occupationId','professionId','countryId','stateId','cityId','birthCountryId','birthStateId','birthCityId'};
    if(ids.contains(key))return selectField(label,key);
    const readOnlyNames={'motherTongue','education','qualification','course','occupation','profession','workType'};
    return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:fields[key],readOnly:readOnlyNames.contains(key),keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,maxLines:lines,decoration:InputDecoration(labelText:label,filled:true)));
  }
  // Mirrors CompleteProfilePage.tsx's "Family annual income" + "Don't want to
  // disclose family income" checkbox: checking it confirms and disables the
  // field, but keeps whatever was typed so it isn't lost if unchecked later.
  Widget familyIncomeField(){
    final private=val('isYearlyIncomePrivate').toLowerCase()=='true';
    return Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      TextField(controller:fields['familyYearlyIncome'],enabled:!private,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Family annual income',filled:true)),
      CheckboxListTile(
        contentPadding:EdgeInsets.zero,dense:true,controlAffinity:ListTileControlAffinity.leading,
        value:private,
        title:const Text("Don't want to disclose family income",style:TextStyle(fontSize:13)),
        onChanged:(v)async{
          if(v==true){
            final confirm=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(
              title:const Text('Hide family income?'),
              content:const Text('Your family income will no longer be visible to other members. You can change this setting later. Continue?'),
              actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Continue'))],
            ));
            if(confirm!=true)return;
            // Keep whatever the user already typed - only hide/disable the field.
            // The actual submit still sends null for yearlyIncome while private.
            setState(()=>fields['isYearlyIncomePrivate']!.text='true');
          }else{
            setState(()=>fields['isYearlyIncomePrivate']!.text='false');
          }
        },
      ),
    ]));
  }
  Widget chipGroup(String label,String optionsKey,Set<int> selected){
    final list=options[optionsKey]??const <Map<String,dynamic>>[];
    return Padding(padding:const EdgeInsets.only(bottom:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600,color:AppPalette.secondary)),
      const SizedBox(height:8),
      if(_loadingOptions.contains(optionsKey))const AdminShimmer(height:36,borderRadius:18)
      else if(list.isEmpty)Text(_optionErrors[optionsKey]??'No $label options are available.',style:const TextStyle(color:AppPalette.secondary,fontSize:12))
      else Wrap(spacing:8,runSpacing:8,children:list.map((x){
        final id=(x['id'] as num).toInt();final name=x['name'].toString();final isSelected=selected.contains(id);
        return FilterChip(
          label:Text(name),selected:isSelected,
          selectedColor:AppPalette.champagne,checkmarkColor:AppPalette.darkMaroon,
          onSelected:(v)=>setState((){if(v){selected.add(id);}else{selected.remove(id);}}),
        );
      }).toList()),
    ]));
  }
  Widget selectField(String label,String key){
    final current=integer(key);final list=options[key]??const <Map<String,dynamic>>[];
    final value=list.any((x)=>(x['id'] as num?)?.toInt()==current)?current:null;
    // occupationId ("Work Type") and professionId ("Occupation") are
    // independent flat lists on Web (CompleteProfilePage.tsx fetches both
    // unconditionally with no filter) - professionId is NOT a child of
    // occupationId.
    const parentKeys=<String,String>{'casteId':'religionId','subCasteId':'casteId','courseId':'qualificationId','educationFieldId':'courseId','stateId':'countryId','cityId':'stateId','birthStateId':'birthCountryId','birthCityId':'birthStateId'};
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
      if(_optionRequestTokens[key]==token){options[key]=[];_optionErrors[key]=friendlyErrorMessage(error);}
    }finally{
      if(_optionRequestTokens[key]==token&&mounted){
        _loadingOptions.remove(key);
        if(showLoading)setState((){});
      }
    }
  }
  Future<void> changeOption(String key,int? value)async{
    // Mirrors CompleteProfilePage.tsx exactly: picking "Occupation"
    // (professionId) sets BOTH the occupation and profession text fields
    // (line 1052/1065); picking "Work Type" (occupationId) sets only
    // workType - it never touches "occupation".
    const nameFields=<String,String>{'motherTongueId':'motherTongue','birthCityId':'birthPlace','qualificationId':'qualification','educationFieldId':'education','courseId':'course','occupationId':'workType','professionId':'profession'};
    const dependencies=<String,Map<String,String>>{
      'religionId':{'casteId':'/reference-data/castes?religionId='},
      'casteId':{'subCasteId':'/reference-data/sub-castes?casteId='},
      // Mirrors Web's CompleteProfilePage cascade exactly: Qualification ->
      // Course -> Education field (specialization) — not the other way round.
      'qualificationId':{'courseId':'/reference-data/courses?qualificationId='},
      'courseId':{'educationFieldId':'/reference-data/education-fields?courseId='},
      'countryId':{'stateId':'/locations/states?countryId='},
      'stateId':{'cityId':'/locations/cities?stateId='},
      'birthCountryId':{'birthStateId':'/locations/states?countryId='},
      'birthStateId':{'birthCityId':'/locations/cities?stateId='},
    };
    const clearChildren=<String,List<String>>{'religionId':['casteId','subCasteId'],'casteId':['subCasteId'],'qualificationId':['courseId','educationFieldId'],'courseId':['educationFieldId'],'countryId':['stateId','cityId'],'stateId':['cityId'],'birthCountryId':['birthStateId','birthCityId'],'birthStateId':['birthCityId']};
    const pairedNames=<String,String>{'courseId':'course','birthCityId':'birthPlace'};
    setState((){
      fields[key]!.text=value?.toString()??'';
      final nameKey=nameFields[key];
      if(nameKey!=null){String? selectedName;for(final option in options[key]??[]){if((option['id'] as num?)?.toInt()==value){selectedName=option['name']?.toString();break;}}fields[nameKey]!.text=selectedName??'';if(key=='professionId')fields['occupation']!.text=selectedName??'';}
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
  Widget section(String title,IconData icon,bool complete,int index,List<Widget> children,Future<void> Function() save)=>AdminFadeIn(
    delay:Duration(milliseconds:35*index),
    child:UserSurfaceCard(
      margin:const EdgeInsets.only(bottom:12),
      padding:const EdgeInsets.fromLTRB(15,15,15,14),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          Icon(icon,size:19,color:AppPalette.gold),
          const SizedBox(width:10),
          Expanded(child:Text(title,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon))),
          UserStatusPill(label:complete?'COMPLETE':'INCOMPLETE',color:complete?const Color(0xFF287A55):AppPalette.secondary),
        ]),
        const SizedBox(height:14),
        if(!complete&&index<8)Padding(
          padding:const EdgeInsets.only(bottom:10),
          child:Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:AppPalette.maroon.withValues(alpha:.045),borderRadius:BorderRadius.circular(9),border:Border.all(color:AppPalette.border)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('Missing fields',style:TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
            const SizedBox(height:4),
            Text(_missingFieldsForStep(index).join(' • '),style:const TextStyle(fontSize:11,height:1.4,color:AppPalette.secondary)),
          ])),
        ),
        ...children,
        const SizedBox(height:5),
        SizedBox(width:double.infinity,child:OutlinedButton(onPressed:busy?null:()async{
          final frontier=index==_unlockedUpTo;
          await run(save);
          // Only auto-advance when saving the actual frontier section and it
          // is now complete - revisiting an earlier, already-unlocked section
          // to tweak something should just save in place, not jump forward.
          if(frontier&&mounted&&_wizardSectionsComplete[index]&&index+1<_wizardSectionsComplete.length){
            setState(()=>activeStep=index+1);
          }
        },child:Text(complete?'Save changes':'Save & continue'))),
      ]),
    ),
  );
  Future<void> load()async{setState(() { loading=true; error=null; });await _fetchProfile();if(mounted)setState((){loading=false;activeStep=_unlockedUpTo;});}
  // After saving a single section there is no need to show the full-page
  // skeleton again (the user is still looking at the form they just saved) -
  // this refetches the same data as load() but keeps the current screen
  // visible throughout, so only the success toast is noticeable.
  Future<void> _refreshAfterSave()async{await _fetchProfile();if(mounted)setState((){});}
  Future<void> _fetchProfile()async{try{final r=await widget.apiClient.get('/user-profile',authenticated:true);final d=r['data'];if(d is Map){profile=Map<String,dynamic>.from(d);for(final k in keys){fields[k]!.text=profile[k]?.toString()??'';}if(fields['dateOfBirth']!.text.startsWith('0001-'))fields['dateOfBirth']!.clear();
    selectedHobbyIds.clear();selectedHabitIds.clear();
    final hobbies=profile['hobbies'];if(hobbies is List)selectedHobbyIds.addAll(hobbies.whereType<Map>().map((x)=>(x['id'] as num?)?.toInt()).whereType<int>());
    final habits=profile['habits'];if(habits is List)selectedHabitIds.addAll(habits.whereType<Map>().map((x)=>(x['id'] as num?)?.toInt()).whereType<int>());
    await loadMasterData();
    try{final pr=await widget.apiClient.get('/user-profile/photos',authenticated:true);final pd=pr['data'];photoCount=pd is List?pd.length:0;}catch(_){photoCount=0;}
    try{final rr=await widget.apiClient.get('/user-references',authenticated:true);final rd=rr['data'];referenceCount=rd is List?rd.length:0;}catch(_){referenceCount=0;}
    }}catch(e){error=friendlyErrorMessage(e);}}
  Future<void> loadMasterData()async{
    final base=<String,String>{
      'religionId':'/reference-data/religions','motherTongueId':'/reference-data/mother-tongues',
      'qualificationId':'/reference-data/qualifications',
      // occupationId ("Work Type") and professionId ("Occupation") are both
      // fetched unfiltered, matching CompleteProfilePage.tsx's unconditional
      // getOccupations()/getProfessions() calls - professionId is not a
      // cascade of occupationId.
      'occupationId':'/reference-data/occupations','professionId':'/reference-data/professions','countryId':'/locations/countries','birthCountryId':'/locations/countries',
    };
    for(final e in base.entries){await fetchOptions(e.key,e.value);}
    final religion=integer('religionId'),caste=integer('casteId'),qualification=integer('qualificationId'),course=integer('courseId'),country=integer('countryId'),state=integer('stateId'),birthCountry=integer('birthCountryId'),birthState=integer('birthStateId');
    if(religion!=null)await fetchOptions('casteId','/reference-data/castes?religionId=$religion');
    if(caste!=null)await fetchOptions('subCasteId','/reference-data/sub-castes?casteId=$caste');
    if(qualification!=null)await fetchOptions('courseId','/reference-data/courses?qualificationId=$qualification');
    if(course!=null)await fetchOptions('educationFieldId','/reference-data/education-fields?courseId=$course');
    if(country!=null)await fetchOptions('stateId','/locations/states?countryId=$country');
    if(state!=null)await fetchOptions('cityId','/locations/cities?stateId=$state');
    if(birthCountry!=null)await fetchOptions('birthStateId','/locations/states?countryId=$birthCountry');
    if(birthState!=null)await fetchOptions('birthCityId','/locations/cities?stateId=$birthState');
    await fetchOptions('hobbyIds','/reference-data/hobbies');
    await fetchOptions('habitIds','/reference-data/habits');
  }
  Future<void> run(Future<void> Function() fn)async{setState(() { busy=true; error=null; });try{await fn();if(mounted)showTopToast(context,'Changes saved successfully.');await _refreshAfterSave();}catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}finally{if(mounted)setState(()=>busy=false);}}
  Future<void> savePersonal()async{
    final dob=DateTime.tryParse(val('dateOfBirth'));final now=DateTime.now();
    final minDate=DateTime(now.year-18,now.month,now.day);
    if(str('firstName')==null||str('lastName')==null||dob==null||str('gender')==null||str('timeOfBirth')==null||integer('birthCountryId')==null||integer('birthStateId')==null||integer('birthCityId')==null||str('disabilityStatus')==null||integer('heightFeet')==null||integer('heightInches')==null||number('weight')==null){
      throw Exception('Please fill in every field in this section.');
    }
    if(val('disabilityStatus').toLowerCase()=='true'&&str('disabilityDetails')==null)throw Exception('Please describe the disability, or set disability status to No.');
    if(dob.isAfter(minDate))throw Exception('You must be at least 18 years old.');
    if(!const ['Male','Female','Other'].contains(val('gender')))throw Exception('Select a valid gender.');
    await widget.apiClient.patch('/user-profile/personal',body:{
      'personal':{'firstName':val('firstName'),'lastName':str('lastName'),'dateOfBirth':val('dateOfBirth'),'gender':val('gender'),'timeOfBirth':str('timeOfBirth'),'birthPlace':str('birthPlace'),'birthCountryId':integer('birthCountryId'),'birthStateId':integer('birthStateId'),'birthCityId':integer('birthCityId'),'disabilityStatus':val('disabilityStatus').toLowerCase()=='true','disabilityDetails':str('disabilityDetails')},
      'physical':{'heightFeet':integer('heightFeet'),'heightInches':integer('heightInches'),'weight':number('weight')},'rowVersion':profile['rowVersion']
    },authenticated:true);
  }
  Future<void> saveCommunity()async{
    if(integer('religionId')==null||integer('casteId')==null||integer('subCasteId')==null||str('community')==null||integer('motherTongueId')==null){
      throw Exception('Please fill in every field in this section.');
    }
    await widget.apiClient.patch('/user-profile/community',body:{'religionId':integer('religionId'),'casteId':integer('casteId'),'subCasteId':integer('subCasteId'),'community':str('community'),'motherTongue':str('motherTongue'),'motherTongueId':integer('motherTongueId'),'rowVersion':profile['rowVersion']},authenticated:true);
  }
  Future<void> saveCareer()async{
    if(integer('qualificationId')==null||integer('courseId')==null||integer('educationFieldId')==null||integer('occupationId')==null||integer('professionId')==null||number('yearlyIncome')==null){
      throw Exception('Please fill in every field in this section.');
    }
    await widget.apiClient.patch('/user-profile/education-career',body:{'education':str('education'),'qualification':str('qualification'),'course':str('course'),'occupation':str('occupation'),'profession':str('profession'),'workType':str('workType'),'yearlyIncome':number('yearlyIncome'),'qualificationId':integer('qualificationId'),'educationFieldId':integer('educationFieldId'),'courseId':integer('courseId'),'occupationId':integer('occupationId'),'professionId':integer('professionId'),'rowVersion':profile['rowVersion']},authenticated:true);
  }
  Future<void> saveFamily()async{
    if(str('fatherName')==null||str('motherName')==null||str('brother')==null||str('sister')==null||integer('marriedBrotherCount')==null||integer('marriedSisterCount')==null||str('nanajiName')==null||str('mosalSurname')==null||str('maritalStatus')==null){
      throw Exception('Please fill in every field in this section.');
    }
    if(val('isYearlyIncomePrivate').toLowerCase()!='true'&&number('familyYearlyIncome')==null)throw Exception('Enter family annual income, or mark it as private.');
    await widget.apiClient.patch('/user-profile/family',body:{'fatherName':str('fatherName'),'motherName':str('motherName'),'brother':str('brother'),'sister':str('sister'),'marriedBrotherCount':integer('marriedBrotherCount'),'marriedSisterCount':integer('marriedSisterCount'),'nanajiName':str('nanajiName'),'mosalSurname':str('mosalSurname'),'maritalStatus':str('maritalStatus'),'yearlyIncome':val('isYearlyIncomePrivate').toLowerCase()=='true'?null:number('familyYearlyIncome'),'isYearlyIncomePrivate':val('isYearlyIncomePrivate').toLowerCase()=='true','rowVersion':profile['rowVersion']},authenticated:true);
  }
  Future<void> saveLocation()async{
    if(integer('countryId')==null||integer('stateId')==null||integer('cityId')==null||str('pinCode')==null||str('nativePlace')==null||str('area')==null||str('residenceType')==null||number('areaInSqFt')==null||integer('roomCount')==null){
      throw Exception('Please fill in every field in this section.');
    }
    await widget.apiClient.patch('/user-profile/location-residence',body:{'countryId':integer('countryId'),'stateId':integer('stateId'),'cityId':integer('cityId'),'pinCode':str('pinCode'),'nativePlace':str('nativePlace'),'area':str('area'),'residenceType':str('residenceType'),'areaInSqFt':number('areaInSqFt'),'roomCount':integer('roomCount'),'rowVersion':profile['rowVersion']},authenticated:true);
  }
  Future<void> saveAbout()async{
    if(str('aboutMe')==null)throw Exception('Please write something about yourself.');
    await widget.apiClient.patch('/user-profile/about',body:{'aboutMe':str('aboutMe'),'rowVersion':profile['rowVersion']},authenticated:true);
  }
  Future<void> saveHobbiesHabits()async{
    if(selectedHobbyIds.isEmpty||selectedHabitIds.isEmpty)throw Exception('Select at least one hobby and one habit.');
    await widget.apiClient.patch('/user-profile/hobbies-habits',body:{'hobbyIds':selectedHobbyIds.toList(),'habitIds':selectedHabitIds.toList(),'rowVersion':profile['rowVersion']},authenticated:true);
  }
}
