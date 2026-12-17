import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/session_store.dart';
import '../../../auth/data/models/auth_models.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';
import 'user_profile_visibility_screen.dart';

class UserAccountPrivacyScreen extends StatefulWidget {
  const UserAccountPrivacyScreen({super.key,required this.apiClient,required this.onSignOut, required this.onOpenMenu});
  final ApiClient apiClient;
  final Future<void> Function() onSignOut;
  final VoidCallback onOpenMenu;
  @override State<UserAccountPrivacyScreen> createState()=>_UserAccountPrivacyScreenState();
}
class _UserAccountPrivacyScreenState extends State<UserAccountPrivacyScreen> with SingleTickerProviderStateMixin{
  late final TabController tabs;
  @override void initState(){super.initState();tabs=TabController(length:2,vsync:this);}
  @override void dispose(){tabs.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:AppPalette.background,
    appBar:BrandAppBar(
      title:'Account & Privacy',
      icon:Icons.privacy_tip_outlined,
      leading:IconButton(tooltip:'Open navigation menu',onPressed:widget.onOpenMenu,icon:const Icon(Icons.menu_rounded,color:AppPalette.surface)),
      bottom:TabBar(controller:tabs,labelColor:AppPalette.surface,unselectedLabelColor:AppPalette.champagne,indicatorColor:AppPalette.gold,tabs:const [Tab(text:'Account settings'),Tab(text:'Privacy policies')]),
    ),
    body:TabBarView(controller:tabs,children:[_AccountSettingsTab(api:widget.apiClient,onSignOut:widget.onSignOut),_PrivacyPoliciesTab(api:widget.apiClient)]),
  );
}

class _AccountSettingsTab extends StatefulWidget{const _AccountSettingsTab({required this.api,required this.onSignOut});final ApiClient api;final Future<void> Function() onSignOut;@override State<_AccountSettingsTab> createState()=>_AccountSettingsTabState();}
class _AccountSettingsTabState extends State<_AccountSettingsTab>{
  bool loading=true,usernameAvailable=false;int resendCooldown=0;Timer? resendTimer;String? error,notice;String email='',pendingEmail='',mobile='',verificationId='';
  // Which single action is in flight, if any - was previously one shared
  // `busy` bool, which disabled (and visually dimmed) every button on this
  // whole tab the moment any one of them was clicked. Tracking the specific
  // action's id instead means clicking "Update name" no longer also greys
  // out the mobile/email/password/photo/delete buttons.
  String? busyId;
  String mobileStep='idle';int mobileResendCooldown=0;Timer? mobileResendTimer;String mobileVerificationId='';
  final picker=ImagePicker();final confirmPassword=TextEditingController();
  Uint8List? photoPreview,primaryPhotoBytes;String primaryPhotoId='';
  final first=TextEditingController(),last=TextEditingController(),username=TextEditingController(),newEmail=TextEditingController(),current=TextEditingController(),newPassword=TextEditingController();
  final newMobile=TextEditingController(),mobilePassword=TextEditingController(),mobileOtp=TextEditingController();
  @override void initState(){super.initState();load();}
  @override void dispose(){resendTimer?.cancel();mobileResendTimer?.cancel();for(final c in [first,last,username,newEmail,current,newPassword,confirmPassword,newMobile,mobilePassword,mobileOtp]){c.dispose();}
    super.dispose();}
  Future<void> load()async{setState(() { loading=true; error=null; });try{final r=await widget.api.get('/account',authenticated:true);final d=r['data'];if(d is Map){first.text=d['firstName']?.toString()??'';last.text=d['lastName']?.toString()??'';username.text=d['userName']?.toString()??'';email=d['email']?.toString()??'';pendingEmail=d['pendingEmail']?.toString()??'';mobile=d['mobileNumber']?.toString()??'';newEmail.text=email;}await _loadPrimaryPhoto();}catch(e){error=friendlyErrorMessage(e);}finally{if(mounted)setState(()=>loading=false);}}
  Future<void> _loadPrimaryPhoto()async{
    primaryPhotoId='';primaryPhotoBytes=null;
    try{
      final r=await widget.api.get('/user-profile/photos',authenticated:true);final list=r['data'];
      if(list is List){
        final primary=list.whereType<Map>().firstWhere((x)=>x['isPrimary']==true,orElse:()=>const {});
        final id=primary['id']?.toString()??'';
        if(id.isNotEmpty){primaryPhotoId=id;primaryPhotoBytes=await widget.api.getBytes('/user-profile/photos/$id/content',authenticated:true);}
      }
    }catch(_){}
  }
  Future<void> run(String id,Future<void> Function() fn)async{setState(() { busyId=id; error=null; notice=null; });try{await fn();}catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}finally{if(mounted)setState(()=>busyId=null);}}
  String photoPreviewName='';
  // Mirrors Web's AccountSettingsPage: picking a photo only previews it —
  // the upload happens on an explicit "Save photo", with a "Cancel" to
  // discard the pick, rather than uploading immediately on selection.
  Future<void> pickAccountPhoto() async {
    final file=await picker.pickImage(source:ImageSource.gallery,imageQuality:88);
    if(!mounted||file==null)return;
    final bytes=await file.readAsBytes();
    if(!mounted)return;
    if(bytes.length>5*1024*1024){setState(()=>error='Photo size cannot exceed 5 MB.');return;}
    final ext=file.name.split('.').last.toLowerCase();
    if(!['jpg','jpeg','png','webp'].contains(ext)){setState(()=>error='Choose JPG, PNG or WEBP.');return;}
    setState((){photoPreview=bytes;photoPreviewName=file.name;error=null;notice=null;});
  }
  void cancelAccountPhoto()=>setState((){photoPreview=null;photoPreviewName='';});
  Future<void> confirmAccountPhoto() async {
    final bytes=photoPreview;final name=photoPreviewName;
    if(bytes==null)return;
    await run('photo',()async{
      await widget.api.putMultipartFile('/account/profile-picture',bytes:bytes,filename:name,authenticated:true);
      if(mounted)setState((){notice='Profile picture updated.';photoPreview=null;photoPreviewName='';});
      await _loadPrimaryPhoto();if(mounted)setState((){});
    });
  }
  Future<void> removeAccountPhoto() async {
    if(primaryPhotoId.isEmpty)return;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Remove profile picture?'),content:const Text('This removes your current profile photo.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remove'))]));
    if(confirmed!=true)return;
    await run('photo',()async{
      await widget.api.delete('/user-profile/photos/$primaryPhotoId',authenticated:true);
      if(mounted)setState(()=>notice='Profile picture removed.');
      await _loadPrimaryPhoto();if(mounted)setState((){});
    });
  }
  void startResendCooldown(){
    resendTimer?.cancel();setState(()=>resendCooldown=60);
    resendTimer=Timer.periodic(const Duration(seconds:1),(timer){
      if(!mounted){timer.cancel();return;}
      if(resendCooldown<=1){timer.cancel();setState(()=>resendCooldown=0);}
      else{setState(()=>resendCooldown--);}
    });
  }
  void startMobileResendCooldown(){
    mobileResendTimer?.cancel();setState(()=>mobileResendCooldown=60);
    mobileResendTimer=Timer.periodic(const Duration(seconds:1),(timer){
      if(!mounted){timer.cancel();return;}
      if(mobileResendCooldown<=1){timer.cancel();setState(()=>mobileResendCooldown=0);}
      else{setState(()=>mobileResendCooldown--);}
    });
  }
  void resetMobile(){
    mobileResendTimer?.cancel();
    setState((){mobileStep='idle';mobileVerificationId='';mobileResendCooldown=0;newMobile.clear();mobilePassword.clear();mobileOtp.clear();});
  }
  // Mirrors AccountSettingsPage.tsx's 3-step flow exactly: request (password
  // + new number) -> OTP to the CURRENT number -> OTP to the NEW number.
  Future<void> requestMobileChange() async {
    await run('mobileStep',()async{
      final value=newMobile.text.trim().replaceAll(RegExp(r'\D'),'');
      if(!RegExp(r'^\d{10}$').hasMatch(value))throw Exception('Enter a valid 10-digit mobile number.');
      if(mobilePassword.text.isEmpty)throw Exception('Enter your current password to continue.');
      final r=await widget.api.post('/account/mobile-change',body:{'newMobileNumber':value,'currentPassword':mobilePassword.text},authenticated:true);
      final d=r['data'];
      mobileVerificationId=d is Map?d['verificationId']?.toString()??'':'';
      if(mobileVerificationId.isEmpty)throw Exception('The server did not return a verification ID.');
      newMobile.text=value;mobileOtp.clear();
      setState(()=>mobileStep='step2');
      startMobileResendCooldown();
    });
  }
  Future<void> verifyCurrentMobileOtp() async {
    await run('mobileStep',()async{
      final otp=mobileOtp.text.trim();
      if(otp.length!=6)throw Exception('Enter the 6-digit code sent to your current mobile number.');
      await widget.api.post('/account/mobile-change/verify-current',body:{'verificationId':mobileVerificationId,'newMobileNumber':newMobile.text.trim(),'otp':otp},authenticated:true);
      mobileOtp.clear();
      setState(()=>mobileStep='step3');
      startMobileResendCooldown();
    });
  }
  Future<void> verifyNewMobileOtp() async {
    await run('mobileStep',()async{
      final otp=mobileOtp.text.trim();
      if(otp.length!=6)throw Exception('Enter the 6-digit code sent to your new mobile number.');
      await widget.api.post('/account/mobile-change/verify-new',body:{'verificationId':mobileVerificationId,'newMobileNumber':newMobile.text.trim(),'otp':otp},authenticated:true);
      mobile=newMobile.text.trim();
      resetMobile();
      setState(()=>notice='Mobile number updated successfully.');
    });
  }
  Future<void> resendMobileOtp() async {
    if(mobileResendCooldown>0||mobileVerificationId.isEmpty)return;
    await run('mobileStep',()async{
      await widget.api.post('/account/mobile-change/resend',body:{'verificationId':mobileVerificationId,'newMobileNumber':newMobile.text.trim()},authenticated:true);
      setState(()=>notice='A new code has been sent.');
      startMobileResendCooldown();
    });
  }
  // Mirrors AccountSettingsPage.xaml.cs's delete flow: request OTP → prompt
  // for the 6-digit code (with resend) → confirm. There is no DELETE
  // /account endpoint — deletion is gated by an OTP sent to the user's own
  // mobile number via /account/delete/request + /delete/confirm + /resend.
  Future<void> deleteAccount() async {
    int step=1;bool? married;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(step==1?'Delete your account?':step==2?'One quick question…':'Final confirmation'),
      content:step==1?const Text('This will permanently delete your profile, photos, messages and all activity. This action cannot be undone.'):step==2?Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Did you find your match on VedicVivah?'),
        RadioListTile<bool>(contentPadding:EdgeInsets.zero,value:true,groupValue:married,onChanged:(v){setDialog((){married=v;});},title:const Text('Yes, I found my partner here')),
        RadioListTile<bool>(contentPadding:EdgeInsets.zero,value:false,groupValue:married,onChanged:(v){setDialog((){married=v;});},title:const Text('No')),
      ]):Text(married==true?'Congratulations on finding your partner. Your account will be marked as married and removed.':'Your account and all associated data will be permanently removed.'),
      actions:[
        if(step==1)TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        if(step>1)TextButton(onPressed:(){setDialog((){step=step-1;});},child:const Text('Back')),
        if(step<3)FilledButton(onPressed:(){if(step==1){setDialog((){step=2;});}else if(married!=null){setDialog((){step=3;});}},child:Text(step==1?'Continue':'Next')),
        if(step==3)FilledButton(style:FilledButton.styleFrom(backgroundColor:AppPalette.error),onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete my account forever')),
      ],
    )));
    if(confirmed!=true||married==null)return;
    verificationId='';
    await run('delete',()async{
      final r=await widget.api.post('/account/delete/request',body:const {},authenticated:true);
      final d=r['data'];
      final id=d is Map?d['verificationId']?.toString()??'':'';
      if(id.isEmpty)throw Exception('The server did not return a verification ID.');
      verificationId=id;
    });
    if(verificationId.isEmpty)return;
    await _promptDeleteOtp(married!);
  }

  Future<void> _promptDeleteOtp(bool married) async {
    final deleteOtp=TextEditingController();
    String? dialogError;
    while(true){
      if(!mounted)return;
      final code=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
        title:const Text('Verify it\'s you'),
        content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Enter the 6-digit code sent to your mobile number.'),
          const SizedBox(height:10),
          TextField(controller:deleteOtp,maxLength:6,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'6-digit code')),
          if(dialogError!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(dialogError!,style:const TextStyle(color:AppPalette.error))),
        ]),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          TextButton(onPressed:resendCooldown>0?null:()async{
            try{
              await widget.api.post('/account/delete/resend',body:{'verificationId':verificationId},authenticated:true);
              setDialog(()=>dialogError='A new code has been sent.');
              startResendCooldown();
            }catch(e){setDialog(()=>dialogError=friendlyErrorMessage(e));}
          },child:Text(resendCooldown>0?'Resend in ${resendCooldown}s':'Resend code')),
          FilledButton(style:FilledButton.styleFrom(backgroundColor:AppPalette.error),onPressed:()=>Navigator.pop(ctx,deleteOtp.text.trim()),child:const Text('Delete my account forever')),
        ],
      )));
      if(code==null||code.isEmpty){deleteOtp.dispose();return;}
      if(code.length!=6){dialogError='Enter the 6-digit code.';continue;}
      try{
        await widget.api.post('/account/delete/confirm',body:{'verificationId':verificationId,'otp':code,'isMarried':married},authenticated:true);
        deleteOtp.dispose();
        verificationId='';
        await widget.onSignOut();
        return;
      }catch(e){
        dialogError=friendlyErrorMessage(e);
      }
    }
  }
  Widget field(String label,TextEditingController c,{bool secret=false,ValueChanged<String>? onChanged})=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,obscureText:secret,onChanged:onChanged,decoration:InputDecoration(labelText:label,filled:true)));
  Widget panel(Widget c,{int delay=0})=>AdminFadeIn(
    delay:Duration(milliseconds:delay),
    child:UserSurfaceCard(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(15),child:c),
  );
  Widget heading(String text,IconData icon)=>Padding(
    padding:const EdgeInsets.only(bottom:12),
    child:Row(children:[
      Icon(icon,size:19,color:AppPalette.gold),
      const SizedBox(width:10),
      Expanded(child:Text(text,style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.darkMaroon,fontSize:16))),
    ]),
  );
  Widget _banner(String text,Color color,IconData icon)=>Container(margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:color.withValues(alpha:.08),borderRadius:BorderRadius.circular(12),border:Border.all(color:color.withValues(alpha:.25))),child:Row(children:[Icon(icon,color:color,size:19),const SizedBox(width:9),Expanded(child:Text(text,style:TextStyle(color:color,fontSize:12)))]));
  Widget action(String id,String label,VoidCallback fn)=>SizedBox(width:double.infinity,child:FilledButton(
    onPressed:busyId==id?null:fn,
    child:busyId==id?const SizedBox(height:18,width:18,child:CircularProgressIndicator(strokeWidth:2,color:AppPalette.champagne)):Text(label),
  ));
  @override Widget build(BuildContext context){if(loading)return const _AccountSkeleton();return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.fromLTRB(18,18,18,30),children:[
    if(error!=null)_banner(error!,AppPalette.error,Icons.error_outline),if(notice!=null)_banner(notice!,const Color(0xFF287A55),AppIcons.taskDone),
    panel(Column(children:[
      heading('Personal details',Icons.badge_outlined),
      field('First name',first),field('Last name',last),
      action('name','Update name',()=>run('name',()async{if(first.text.trim().isEmpty)throw Exception('First name is required.');await widget.api.put('/account/name',body:{'firstName':first.text.trim(),'lastName':last.text.trim().isEmpty?null:last.text.trim()},authenticated:true);setState(()=>notice='Name updated.');})),
    ])),
    panel(delay:30,Column(children:[
      heading('Username',Icons.alternate_email_rounded),
      field('Username',username,onChanged:(_)=>setState(()=>usernameAvailable=false)),
      action('checkUsername','Check availability',()=>run('checkUsername',()async{
        final value=username.text.trim();
        if(!RegExp(r'^[a-zA-Z0-9._]{3,30}$').hasMatch(value))throw Exception('Use 3–30 letters, numbers, dots or underscores.');
        final r=await widget.api.get('/account/username-availability?username='+Uri.encodeQueryComponent(value),authenticated:true);
        final d=r['data'];usernameAvailable=d is Map&&d['available']==true;
        setState(()=>notice=usernameAvailable?'Username is available.':'Username is not available.');
      })),
      action('updateUsername','Update username',()=>run('updateUsername',()async{
        final value=username.text.trim();
        if(!RegExp(r'^[a-zA-Z0-9._]{3,30}$').hasMatch(value))throw Exception('Use 3–30 letters, numbers, dots or underscores.');
        if(!usernameAvailable)throw Exception('Check that the username is available before saving.');
        final r=await widget.api.put('/account/username',body:{'username':value},authenticated:true);
        final updated=(r['data'] is Map?(r['data'] as Map)['username']?.toString():null)??value;
        final session=SessionStore.instance.current;
        if(session!=null){await SessionStore.instance.update(AuthSession(userId:session.userId,userName:updated,role:session.role,accessToken:session.accessToken,expiresAtUtc:session.expiresAtUtc,refreshToken:session.refreshToken,refreshTokenExpiresAtUtc:session.refreshTokenExpiresAtUtc));}
        setState((){username.text=updated;usernameAvailable=false;notice='Username updated.';});
      })),
    ])),
    panel(delay:60,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading('Mobile number',Icons.phone_iphone_rounded),
      if(mobileStep=='idle')...[
        Text(mobile.isEmpty?'Not added':mobile),
        const SizedBox(height:8),
        Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:()=>setState((){mobileStep='step1';newMobile.text=mobile;}),child:const Text('Edit'))),
      ],
      if(mobileStep=='step1')...[
        field('New 10-digit mobile number',newMobile,onChanged: (_){}),
        field('Current password',mobilePassword,secret:true),
        Row(children:[
          Expanded(child:action('mobileStep','Send code',requestMobileChange)),
          const SizedBox(width:8),
          TextButton(onPressed:resetMobile,child:const Text('Cancel')),
        ]),
      ],
      if(mobileStep=='step2'||mobileStep=='step3')...[
        Text(mobileStep=='step2'?'Enter the 6-digit code sent to your current mobile number, to confirm it\'s you':'Enter the 6-digit code sent to ${newMobile.text.trim()}'),
        field('6-digit code',mobileOtp),
        Row(children:[
          Expanded(child:action('mobileStep','Verify',mobileStep=='step2'?verifyCurrentMobileOtp:verifyNewMobileOtp)),
          const SizedBox(width:8),
          TextButton(onPressed:resetMobile,child:const Text('Cancel')),
        ]),
        Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:mobileResendCooldown>0?null:resendMobileOtp,child:Text(mobileResendCooldown>0?'Resend (${mobileResendCooldown}s)':'Resend code'))),
      ],
    ])),
    panel(delay:90,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading('Change email',Icons.mail_outline_rounded),
      Text('Current email: $email'),
      if(pendingEmail.isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text('Change to $pendingEmail is pending admin approval.',style:const TextStyle(color:AppPalette.gold,fontWeight:FontWeight.w600))),
      const SizedBox(height:8),
      field('New email address',newEmail),field('Current password',current,secret:true),
      // Mirrors AccountSettingsPage.xaml.cs's OnSubmitEmailChangeClicked: this
      // is a one-step request for admin review, not an OTP flow — the
      // backend's /account/email-change route has no verify/resend step.
      action('email','Submit for review',()=>run('email',()async{
        final emailValue=newEmail.text.trim();
        if(!emailValue.contains('@')||!emailValue.split('@').last.contains('.'))throw Exception('Enter a valid email address.');
        if(current.text.isEmpty)throw Exception('Enter your current password to continue.');
        await widget.api.post('/account/email-change',body:{'newEmail':emailValue,'currentPassword':current.text},authenticated:true);
        setState((){notice='Your email change request has been submitted for review.';pendingEmail=emailValue;current.clear();});
      })),
    ])),
    panel(delay:120,Column(children:[
      heading('Change password',Icons.lock_outline_rounded),
      field('Current password',current,secret:true),field('New password',newPassword,secret:true),field('Confirm new password',confirmPassword,secret:true),
      action('password','Update password',()=>run('password',()async{if(current.text.isEmpty)throw Exception('Enter your current password.');if(newPassword.text.length<8||newPassword.text.length>128)throw Exception('New password must be 8–128 characters.');if(newPassword.text==current.text)throw Exception('New password must be different from your current password.');if(newPassword.text!=confirmPassword.text)throw Exception('New password and confirmation do not match.');await widget.api.put('/account/password',body:{'currentPassword':current.text,'newPassword':newPassword.text},authenticated:true);setState(() { notice='Password changed.'; current.clear(); newPassword.clear(); confirmPassword.clear(); });})),
    ])),
    panel(delay:150,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading('Profile picture',Icons.photo_camera_outlined),
      Row(children:[
        Container(width:64,height:64,decoration:BoxDecoration(shape:BoxShape.circle,gradient:photoPreview==null&&primaryPhotoBytes==null?const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]):null),clipBehavior:Clip.antiAlias,child:photoPreview!=null?Image.memory(photoPreview!,fit:BoxFit.cover):primaryPhotoBytes!=null?Image.memory(primaryPhotoBytes!,fit:BoxFit.cover):const Icon(Icons.person,color:AppPalette.darkMaroon,size:30)),
        const SizedBox(width:14),
        if(photoPreview==null)Expanded(child:Wrap(spacing:8,runSpacing:8,children:[
          OutlinedButton.icon(onPressed:busyId=='photo'?null:pickAccountPhoto,icon:const Icon(Icons.photo_camera_outlined,size:16,color:Color(0xFF477F91)),label:const Text('Change profile picture')),
          if(primaryPhotoId.isNotEmpty)OutlinedButton.icon(onPressed:busyId=='photo'?null:removeAccountPhoto,style:OutlinedButton.styleFrom(foregroundColor:AppPalette.error,side:const BorderSide(color:AppPalette.error)),icon:const Icon(Icons.delete_outline,size:16,color:AppPalette.error),label:const Text('Remove')),
        ])),
      ]),
      if(photoPreview!=null)Padding(padding:const EdgeInsets.only(top:12),child:Row(children:[
        Expanded(child:OutlinedButton(onPressed:busyId=='photo'?null:cancelAccountPhoto,child:const Text('Cancel'))),
        const SizedBox(width:10),
        Expanded(child:FilledButton(onPressed:busyId=='photo'?null:confirmAccountPhoto,child:const Text('Save photo'))),
      ])),
    ])),
    panel(delay:170,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading('Profile visibility',Icons.visibility_outlined),
      const Text('By default, every approved member can find your profile. You can restrict it to only people you pick.',style:TextStyle(fontSize:12,color:AppPalette.secondary)),
      const SizedBox(height:10),
      SizedBox(width:double.infinity,child:OutlinedButton.icon(
        onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>UserProfileVisibilityScreen(apiClient:widget.api))),
        icon:const Icon(Icons.visibility_outlined,size:16),
        label:const Text('Choose who can see my profile'),
      )),
    ])),
    panel(delay:180,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading('Account security',Icons.shield_outlined),
      Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:AppPalette.error.withValues(alpha:.06),borderRadius:BorderRadius.circular(10),border:Border.all(color:AppPalette.error.withValues(alpha:.2))),child:const Text('Deleting your account permanently removes your profile, photos, messages and all activity. This cannot be undone.',style:TextStyle(fontSize:12,color:AppPalette.error))),
      const SizedBox(height:10),
      SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:busyId=='delete'?null:deleteAccount,style:OutlinedButton.styleFrom(foregroundColor:AppPalette.error,side:const BorderSide(color:AppPalette.error)),icon:const Icon(AppIcons.delete,size:16,color:AppPalette.error),label:const Text('Delete account permanently'))),
    ])),
  ]));}
}

class _AccountSkeleton extends StatelessWidget{
  const _AccountSkeleton();
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(15),children:const [
    AdminShimmer(height:120,borderRadius:16),SizedBox(height:14),
    AdminShimmer(height:140,borderRadius:16),SizedBox(height:14),
    AdminShimmer(height:100,borderRadius:16),SizedBox(height:14),
    AdminShimmer(height:140,borderRadius:16),
  ]);
}

class _PrivacyPoliciesTab extends StatefulWidget{const _PrivacyPoliciesTab({required this.api});final ApiClient api;@override State<_PrivacyPoliciesTab> createState()=>_PrivacyPoliciesTabState();}
class _PrivacyPoliciesTabState extends State<_PrivacyPoliciesTab>{
  bool loading=true,bottom=false,confirmed=false,busy=false;String? error,notice;List<Map<String,dynamic>> policies=[];
  final ScrollController controller=ScrollController();
  @override void initState(){super.initState();load();}
  @override void dispose(){controller.dispose();super.dispose();}
  void checkBottom(){if(!controller.hasClients)return;final end=controller.position.maxScrollExtent<=1||controller.position.pixels>=controller.position.maxScrollExtent-2;if(end&&!bottom&&mounted)setState(()=>bottom=true);}
  Future<void> load()async{setState(() { loading=true; error=null; bottom=false; confirmed=false; });try{final r=await widget.api.get('/privacy-policy/pending-acceptance',authenticated:true);if(r['success']==false)throw Exception(r['message']??'Unable to load required policies.');final d=r['data'];policies=d is List?d.whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList():[];}catch(e){error=friendlyErrorMessage(e);}finally{if(mounted){setState(()=>loading=false);WidgetsBinding.instance.addPostFrameCallback((_)=>checkBottom());}}}
  Future<void> accept()async{setState(()=>busy=true);try{final accepted=await widget.api.post('/privacy-policy/accept-all',body:{},authenticated:true);if(accepted['success']!=true)throw Exception(accepted['message']??'Policy acceptance failed.');final pending=await widget.api.get('/privacy-policy/pending-acceptance',authenticated:true);if(pending['success']!=true)throw Exception(pending['message']??'Unable to verify policy acceptance.');final d=pending['data'];if(d is List&&d.isNotEmpty)throw Exception('Some required policies are still pending.');if(mounted)setState(()=>policies=[]);}catch(e){if(mounted)setState(()=>error=friendlyErrorMessage(e));}finally{if(mounted)setState(()=>busy=false);}}
  @override Widget build(BuildContext context){
    if(loading)return ListView(padding:const EdgeInsets.all(15),children:const [AdminShimmer(height:160,borderRadius:16),SizedBox(height:14),AdminShimmer(height:220,borderRadius:16)]);
    if(error!=null)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.error_outline,color:AppPalette.error,size:34),const SizedBox(height:8),Text(error!),TextButton(onPressed:load,child:const Text('Retry'))]));
    if(policies.isEmpty)return Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(AppIcons.taskDone,color:Color(0xFF287A55),size:40),const SizedBox(height:10),const Text('You have accepted all current privacy policies and terms.',textAlign:TextAlign.center,style:TextStyle(color:AppPalette.secondary))])));
    return Column(children:[
      AdminFadeIn(child:Padding(padding:const EdgeInsets.fromLTRB(14,14,14,0),child:Row(children:[const Icon(Icons.info_outline,size:16,color:AppPalette.gold),const SizedBox(width:8),const Expanded(child:Text('Read all required policies to the end before accepting.',style:TextStyle(color:AppPalette.secondary,fontSize:12)))]))),
      Expanded(child:NotificationListener<ScrollNotification>(onNotification:(n){checkBottom();return false;},child:ListView(controller:controller,padding:const EdgeInsets.fromLTRB(18,18,18,24),children:policies.asMap().entries.map((entry)=>AdminFadeIn(delay:Duration(milliseconds:25*entry.key),child:UserSurfaceCard(margin:const EdgeInsets.only(bottom:11),padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(entry.value['title']?.toString()??'Policy',style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
        const SizedBox(height:8),
        Text(entry.value['details']?.toString()??'',style:const TextStyle(fontSize:12,height:1.5,color:AppPalette.secondary)),
      ])))).toList()))),
      CheckboxListTile(value:confirmed,onChanged:bottom? (v)=>setState(()=>confirmed=v??false):null,title:const Text('I have read and agree to all required policies.'),activeColor:AppPalette.maroon),
      Padding(padding:const EdgeInsets.all(14),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy||!bottom||!confirmed?null:accept,icon:const Icon(AppIcons.taskDone,size:17,color:Color(0xFF287A55)),label:Text(busy?'Submitting...':'Accept all policies')))),
    ]);
  }
}
