import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';

enum UserToolKind { notifications, shortlist, blocked, reports }

class UserToolsScreen extends StatefulWidget {
  const UserToolsScreen({super.key, required this.apiClient, required this.kind, required this.onOpenMenu, this.onFindMatches});
  final ApiClient apiClient;
  final UserToolKind kind;
  final VoidCallback onOpenMenu;
  final VoidCallback? onFindMatches;

  @override
  State<UserToolsScreen> createState() => _UserToolsScreenState();
}

class _UserToolsScreenState extends State<UserToolsScreen> {
  bool _loading = true;
  bool _working = false;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  int? _total;
  bool _loadingMore = false;
  final Map<String, Uint8List> _avatars = {};

  // Only shortlist/blocked got real backend pagination - notifications stays capped at
  // take=100 and reports is unbounded-but-small, neither changed by this.
  bool get _paginated => widget.kind == UserToolKind.shortlist || widget.kind == UserToolKind.blocked;
  int get _pageSize => widget.kind == UserToolKind.shortlist ? 500 : 200;

  String get _title => switch (widget.kind) {
    UserToolKind.notifications => 'Notifications',
    UserToolKind.shortlist => 'Shortlisted Profiles',
    UserToolKind.blocked => 'Blocked Users',
    UserToolKind.reports => 'My Reports',
  };

  String get _endpoint => switch (widget.kind) {
    UserToolKind.notifications => '/notifications?take=100',
    UserToolKind.shortlist => '/shortlists',
    UserToolKind.blocked => '/blocks',
    UserToolKind.reports => '/reports/my',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final response = await widget.apiClient.get(_endpoint, authenticated: true);
      final raw = response['data'];
      if (!mounted) return;
      setState(() {
        _items = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
        _total = (response['totalCount'] as num?)?.toInt() ?? _items.length;
      });
      if (widget.kind == UserToolKind.shortlist) _loadAvatars();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Mirrors ShortlistPage.tsx's avatar fetch: one primary-photo lookup per
  // shortlisted profile, rendered as a thumbnail instead of a bare icon.
  void _loadAvatars() {
    for (final item in _items) {
      final userId = _read(item, ['shortlistedUserId']);
      if (userId.isEmpty || _avatars.containsKey(userId)) continue;
      widget.apiClient.getBytes('/user-profile/$userId/primary-photo', authenticated: true).then((bytes) {
        if (mounted) setState(() => _avatars[userId] = bytes);
      }).catchError((_) {});
    }
  }

  Future<void> _loadMore() async {
    if (!_paginated || !mounted) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = (_items.length / _pageSize).floor() + 1;
      final response = await widget.apiClient.get('$_endpoint?page=$nextPage&pageSize=$_pageSize', authenticated: true);
      final raw = response['data'];
      if (!mounted) return;
      final more = raw is List ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      setState(() {
        _items = [..._items, ...more];
        _total = (response['totalCount'] as num?)?.toInt() ?? _total;
      });
      if (widget.kind == UserToolKind.shortlist) _loadAvatars();
    } catch (_) {
      /* keep the already-shown list; a transient failure here isn't worth an error screen */
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  String _read(Map<String, dynamic> item, List<String> keys) {
    for (final key in keys) {
      final value = item[key];
      if (value != null && value.toString().trim().isNotEmpty) return value.toString();
    }
    return '';
  }

  String _itemId(Map<String, dynamic> item) => switch (widget.kind) {
    UserToolKind.notifications => _read(item, ['notificationId', 'id']),
    UserToolKind.shortlist => _read(item, ['shortlistedUserId']),
    UserToolKind.blocked => _read(item, ['blockedUserId']),
    UserToolKind.reports => _read(item, ['id']),
  };

  Future<void> _viewShortlistedProfile(Map<String,dynamic> item) async {
    final userId=_read(item,['shortlistedUserId']);if(userId.isEmpty)return;
    try{
      final response=await widget.apiClient.get('/user-profile/$userId',authenticated:true);
      final p=response['data'] is Map?Map<String,dynamic>.from(response['data']):<String,dynamic>{};
      Uint8List? avatar;try{avatar=await widget.apiClient.getBytes('/user-profile/$userId/primary-photo',authenticated:true);}catch(_){}
      if(!mounted)return;
      final dob=DateTime.tryParse(p['dateOfBirth']?.toString()??'');String age='';
      if(dob!=null){final now=DateTime.now();var years=now.year-dob.year;if(now.month<dob.month||(now.month==dob.month&&now.day<dob.day))years--;age='$years yrs';}
      final sections=<String,Map<String,dynamic>>{
        'Personal information':{'Date of birth':age,'Gender':p['gender'],'Time of birth':p['timeOfBirth'],'Birth place':p['birthPlace'],'Disability':p['disabilityStatus']==true?'Yes':'No','Disability details':p['disabilityDetails']},
        // The API only returns a non-null contactNumber once the interest between
        // the two of you has been accepted (either direction) - mirrors
        // ShortlistPage.tsx's "Contact" section.
        'Contact':{'Contact number':(p['contactNumber']?.toString().isNotEmpty??false)?p['contactNumber']:'Visible after interest is accepted'},
        'Religion & community':{'Religion':p['religionName'],'Caste':p['casteName'],'Sub-caste':p['subCasteName'],'Mother tongue':p['motherTongue']},
        'Education & career':{'Education':p['education'],'Course':p['course'],'Qualification':p['qualification'],'Occupation':p['occupation'],'Profession':p['profession'],'Work type':p['workType'],'Yearly income':p['yearlyIncome']},
        'Physical':{'Height':p['heightFeet']==null?'':'${p['heightFeet']} ft ${p['heightInches']??0} in','Weight':p['weight']},
        'Family':{'Marital status':p['maritalStatus'],'Father':p['fatherName'],'Mother':p['motherName'],'Brother':p['brother'],'Sister':p['sister'],'Married brothers':p['marriedBrotherCount'],'Married sisters':p['marriedSisterCount'],'Nanaji':p['nanajiName'],'Mosal surname':p['mosalSurname']},
        'Location & residence':{'Country':p['countryName'],'State':p['stateName'],'City':p['cityName'],'Pin code':p['pinCode'],'Native place':p['nativePlace'],'Area':p['area'],'Residence':p['residenceType'],'Area (sq.ft.)':p['areaInSqFt'],'Rooms':p['roomCount']},
        'About':{'About me':p['aboutMe']},
      };
      await showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.all(18),child:SizedBox(height:MediaQuery.of(ctx).size.height*.84,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[CircleAvatar(radius:30,backgroundColor:AppPalette.champagne,backgroundImage:avatar==null?null:MemoryImage(avatar),child:avatar==null?const Icon(Icons.person,color:AppPalette.maroon):null),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${p['firstName']??'VedicVivah'} ${p['lastName']??'member'}',style:const TextStyle(fontSize:21,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),Text([age,p['gender']?.toString()].where((x)=>x!=null&&x.toString().isNotEmpty).join(' · '),style:const TextStyle(color:AppPalette.secondary))]))]),
        const SizedBox(height:12),
        Expanded(child:ListView(children:sections.entries.map((section)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Card(color:AppPalette.surface,elevation:0,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(section.key,style:const TextStyle(fontWeight:FontWeight.w700,color:AppPalette.maroon)),
          const SizedBox(height:6),
          ...section.value.entries.where((e)=>e.value!=null&&e.value.toString().trim().isNotEmpty).map((e)=>Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Text('${e.key}: ${e.value}'))),
        ]))))).toList())),
        SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))),
      ])))));
    }catch(e){if(mounted)setState(()=>_error=friendlyErrorMessage(e));}
  }

  // Mirrors ShortlistPage.tsx's remove() and BlockedUsersPage's unblock: both
  // act on a single click of the icon, with no confirmation dialog.
  Future<void> _action(Map<String, dynamic> item) async {
    final id = _itemId(item);
    if (id.isEmpty) return;
    setState(() => _working = true);
    try {
      if (widget.kind == UserToolKind.notifications) {
        await widget.apiClient.put('/notifications/' + id + '/read', body: {}, authenticated: true);
      } else if (widget.kind == UserToolKind.shortlist) {
        await widget.apiClient.delete('/shortlists/' + id, authenticated: true);
      } else if (widget.kind == UserToolKind.blocked) {
        await widget.apiClient.delete('/blocks/' + id, authenticated: true);
      }
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _markAllRead() async {
    setState(() => _working = true);
    try {
      await widget.apiClient.put('/notifications/read-all', body: {}, authenticated: true);
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _date(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return '';
    return date.day.toString().padLeft(2, '0') + '/' + date.month.toString().padLeft(2, '0') + '/' + date.year.toString();
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((e) => e['isRead'] != true).length;
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: BrandAppBar(
        title: _title,
        icon: _emptyIcon,
        leading: IconButton(tooltip: 'Open navigation menu', onPressed: widget.onOpenMenu, icon: const Icon(Icons.menu_rounded,color:AppPalette.surface)),
        actions: [
          if (widget.kind == UserToolKind.notifications && unread > 0)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: _working ? null : _markAllRead,
                style: TextButton.styleFrom(foregroundColor: AppPalette.surface),
                icon: const Icon(AppIcons.taskDone, size: 16,color:Color(0xFF287A55)),
                label: const Text('Mark all read'),
              ),
            ),
          IconButton(tooltip: 'Refresh', onPressed: _loading || _working ? null : _load, icon: const Icon(AppIcons.refresh,color:Color(0xFFB68A55))),
        ],
      ),
      body: _loading
        ? const _ToolsSkeleton()
        : _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.error_outline, color: AppPalette.error, size: 40),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ])))
          : _items.isEmpty
            // Copy mirrors Web's ShortlistPage/BlockedUsersPage/MyReportsPage
            // empty states exactly.
            ? UserEmptyState(
                icon:_emptyIcon,
                title:switch(widget.kind){
                  UserToolKind.notifications=>'You are all caught up',
                  UserToolKind.shortlist=>'No profiles shortlisted yet',
                  UserToolKind.blocked=>'No blocked users',
                  UserToolKind.reports=>'No reports submitted',
                },
                message:switch(widget.kind){
                  UserToolKind.notifications=>'New updates will appear here.',
                  UserToolKind.shortlist=>'Go to Partner Preferences and tap the heart on a profile you want to save.',
                  UserToolKind.blocked=>'Users you block will appear here.',
                  UserToolKind.reports=>'Profiles you report will appear here.',
                },
                action:widget.kind==UserToolKind.shortlist?FilledButton(onPressed:widget.onFindMatches,child:const Text('Find matches')):null,
              )
            : RefreshIndicator(
                color: AppPalette.maroon,
                onRefresh: _load,
                child: Builder(builder: (context) {
                  final hasMore = _paginated && _total != null && _items.length < _total!;
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18,18,18,30),
                    itemCount: _items.length + (hasMore ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index >= _items.length) {
                        return Center(
                          child: TextButton(
                            onPressed: _loadingMore ? null : _loadMore,
                            child: Text(_loadingMore ? 'Loading…' : 'Load more'),
                          ),
                        );
                      }
                      return AdminFadeIn(key:ValueKey(_itemId(_items[index])),delay:Duration(milliseconds:25*index),child:_card(_items[index]));
                    },
                  );
                }),
              ),
    );
  }
  IconData get _emptyIcon => switch (widget.kind) {
    UserToolKind.notifications => Icons.notifications_none_rounded,
    UserToolKind.shortlist => Icons.favorite_border_rounded,
    UserToolKind.blocked => Icons.block,
    UserToolKind.reports => Icons.flag_outlined,
  };

  Widget _card(Map<String, dynamic> item) {
    final title = switch (widget.kind) {
      UserToolKind.notifications => _read(item, ['title']).isEmpty ? 'Notification' : _read(item, ['title']),
      UserToolKind.shortlist || UserToolKind.blocked => (_read(item, ['firstName']) + ' ' + _read(item, ['lastName'])).trim(),
      UserToolKind.reports => _read(item, ['reportedUserName']),
    };
    final detail = switch (widget.kind) {
      UserToolKind.notifications => _read(item, ['message']),
      UserToolKind.shortlist => [_read(item, ['profession']), _read(item, ['cityName']), _read(item, ['religionName']), _read(item, ['casteName'])].where((e) => e.isNotEmpty).join(' · '),
      UserToolKind.blocked => [_read(item, ['gender']), _read(item, ['cityName']), _read(item, ['reason'])].where((e) => e.isNotEmpty).join(' · '),
      UserToolKind.reports => 'Reason: ' + _read(item, ['reason']),
    };
    final date = _date(item['createdAtUtc']);
    final aboutMe = widget.kind == UserToolKind.shortlist ? _read(item, ['aboutMe']) : '';
    final avatar = widget.kind == UserToolKind.shortlist ? _avatars[_read(item, ['shortlistedUserId'])] : null;
    final canAct = widget.kind != UserToolKind.reports && (widget.kind != UserToolKind.notifications || item['isRead'] != true);
    final unreadNotif = widget.kind == UserToolKind.notifications && item['isRead'] != true;
    final icon = switch (widget.kind) {
      UserToolKind.notifications => unreadNotif ? Icons.notifications_active_outlined : Icons.notifications_none_rounded,
      UserToolKind.shortlist => Icons.favorite_rounded,
      UserToolKind.blocked => Icons.block,
      UserToolKind.reports => Icons.flag_outlined,
    };
    final tone = switch (widget.kind) {
      UserToolKind.notifications => unreadNotif ? AppPalette.maroon : AppPalette.secondary,
      UserToolKind.shortlist => AppPalette.maroon,
      UserToolKind.blocked => AppPalette.error,
      UserToolKind.reports => const Color(0xFFBF6A02),
    };
    return Material(color:Colors.transparent,child:InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: widget.kind == UserToolKind.shortlist ? () => _viewShortlistedProfile(item) : unreadNotif ? () => _action(item) : null,
      child: UserSurfaceCard(
        padding:const EdgeInsets.all(14),
        borderColor:unreadNotif?AppPalette.gold.withValues(alpha:.6):AppPalette.border,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width:42,height:42,clipBehavior:Clip.antiAlias,decoration:BoxDecoration(shape:BoxShape.circle,color:tone.withValues(alpha:.12)),child:avatar!=null?Image.memory(avatar,fit:BoxFit.cover):Icon(icon,color:tone,size:19)),
          const SizedBox(width:12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.isEmpty ? 'VedicVivah member' : title, style: const TextStyle(color: AppPalette.darkMaroon, fontWeight: FontWeight.w600)),
            if(detail.isNotEmpty)Padding(padding:const EdgeInsets.only(top:2),child:Text(detail,style:const TextStyle(color:AppPalette.secondary,fontSize:12))),
            if(aboutMe.isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(aboutMe,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppPalette.ink,fontSize:12))),
            if(date.isNotEmpty)Padding(padding:const EdgeInsets.only(top:2),child:Text(date,style:const TextStyle(color:AppPalette.secondary,fontSize:10))),
          ])),
          if(canAct)IconButton(
            tooltip:widget.kind==UserToolKind.notifications?'Mark as read':'Remove item',
            visualDensity:VisualDensity.compact,
            onPressed:_working?null:()=>_action(item),
            icon:Icon(widget.kind==UserToolKind.notifications?AppIcons.taskDone:Icons.close_rounded,size:19,color:widget.kind==UserToolKind.notifications?const Color(0xFF287A55):AppPalette.error),
          ),
        ]),
      ),
    ));
  }
}

class _ToolsSkeleton extends StatelessWidget{
  const _ToolsSkeleton();
  @override Widget build(BuildContext context)=>ListView.separated(
    padding:const EdgeInsets.all(14),itemCount:6,
    separatorBuilder:(_,__)=>const SizedBox(height:10),
    itemBuilder:(_,__)=>const AdminShimmer(height:76,borderRadius:16),
  );
}
