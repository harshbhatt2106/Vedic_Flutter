import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../core/widgets/brand_app_bar.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/notifications/push_notification_router.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';
import '../widgets/user_design_system.dart';
import '../../../../core/errors/friendly_error_message.dart';

class UserInterestsScreen extends StatefulWidget {
  const UserInterestsScreen({super.key, required this.apiClient, required this.onOpenChat, required this.onOpenMenu, required this.onFindMatches});
  final ApiClient apiClient;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenMenu;
  final VoidCallback onFindMatches;

  @override
  State<UserInterestsScreen> createState() => _UserInterestsScreenState();
}

class _UserInterestsScreenState extends State<UserInterestsScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs;
  bool _loading = true;
  bool _working = false;
  bool _refreshing = false;
  String? _error;
  List<Map<String, dynamic>> _received = [];
  List<Map<String, dynamic>> _sent = [];
  int? _receivedTotal;
  int? _sentTotal;
  bool _loadingMore = false;
  static const _pageSize = 200;
  final Map<String,Uint8List> _avatars={};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(() {
      if (mounted && !_tabs.indexIsChanging) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
    PushNotificationRouter.foregroundRefresh.addListener(_onForegroundPush);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushNotificationRouter.foregroundRefresh.removeListener(_onForegroundPush);
    _tabs.dispose();
    super.dispose();
  }

  // Reloads the moment the other side's accept/reject/send push arrives
  // while this screen is open, instead of waiting for a manual refresh.
  void _onForegroundPush() {
    final type = PushNotificationRouter.foregroundRefresh.value?.toLowerCase();
    if (type == null || !type.startsWith('interest')) return;
    _load(silent: true);
  }

  // Fallback for when a push was missed entirely (app was backgrounded/killed
  // when it arrived, or delivery failed) - a fresh pull the moment the member
  // comes back to the app, without a recurring poll running the rest of the time.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    // A silent (push/resume-triggered) refresh must not race a second one,
    // and must not blank the list with the loading skeleton while it runs.
    if (silent && _refreshing) return;
    if (silent) {
      _refreshing = true;
    } else {
      setState(() { _loading = true; _error = null; });
    }
    try {
      final results = await Future.wait([
        widget.apiClient.get('/interests/received', authenticated: true),
        widget.apiClient.get('/interests/sent', authenticated: true),
      ]);
      if (!mounted) return;
      List<Map<String, dynamic>> parse(dynamic raw) => raw is List
          ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _received = parse(results[0]['data']);
        _sent = parse(results[1]['data']);
        _receivedTotal = (results[0]['totalCount'] as num?)?.toInt() ?? _received.length;
        _sentTotal = (results[1]['totalCount'] as num?)?.toInt() ?? _sent.length;
      });
      for(final item in [..._received,..._sent]){
        final userId=_read(item,['userId']);if(userId.isEmpty||_avatars.containsKey(userId))continue;
        unawaited(widget.apiClient.getBytes('/user-profile/$userId/primary-photo',authenticated:true).then((bytes){if(mounted)setState(()=>_avatars[userId]=bytes);}).catchError((_){}));
      }
    } catch (error) {
      // A silent refresh failing (e.g. a dropped connection on resume) must
      // leave the already-shown list alone rather than replacing it with an
      // error screen - the data on screen is still the last good fetch.
      if (!silent && mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (silent) {
        _refreshing = false;
      } else if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMore(bool receivedTab) async {
    if (!mounted) return;
    setState(() => _loadingMore = true);
    try {
      final items = receivedTab ? _received : _sent;
      final nextPage = (items.length / _pageSize).floor() + 1;
      final path = receivedTab ? '/interests/received' : '/interests/sent';
      final result = await widget.apiClient.get('$path?page=$nextPage&pageSize=$_pageSize', authenticated: true);
      if (!mounted) return;
      final more = (result['data'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? <Map<String, dynamic>>[];
      final total = (result['totalCount'] as num?)?.toInt();
      setState(() {
        if (receivedTab) {
          _received = [..._received, ...more];
          _receivedTotal = total ?? _receivedTotal;
        } else {
          _sent = [..._sent, ...more];
          _sentTotal = total ?? _sentTotal;
        }
      });
      for (final item in more) {
        final userId = _read(item, ['userId']);
        if (userId.isEmpty || _avatars.containsKey(userId)) continue;
        unawaited(widget.apiClient.getBytes('/user-profile/$userId/primary-photo', authenticated: true).then((bytes) { if (mounted) setState(() => _avatars[userId] = bytes); }).catchError((_) {}));
      }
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

  Future<void> _openChat(Map<String,dynamic> item) async { final userId=_read(item,['userId']);if(userId.isEmpty)return;setState(()=>_working=true);try{await widget.apiClient.post('/conversations/$userId',body:{},authenticated:true);widget.onOpenChat();}catch(e){if(mounted)setState(()=>_error=friendlyErrorMessage(e));}finally{if(mounted)setState(()=>_working=false);} }

  Future<void> _act(Map<String, dynamic> item, String action) async {
    final id = _read(item, ['id']);
    if (id.isEmpty) return;
    final labels = {
      'accept': 'Accept this interest?',
      'reject': 'Reject this interest?',
      'resubmit': 'Send this rejected interest again?',
      'withdraw': 'Withdraw this interest?',
    };
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Confirm action'),
      content: Text(labels[action] ?? 'Continue?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
      ],
    ));
    if (confirm != true) return;
    setState(() => _working = true);
    try {
      if (action == 'accept' || action == 'reject' || action == 'resubmit') {
        await widget.apiClient.put('/interests/' + id + '/' + action, body: {}, authenticated: true);
      } else if (action == 'withdraw') {
        await widget.apiClient.delete('/interests/' + id, authenticated: true);
      }
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final receivedTab = _tabs.index == 0;
    final items = receivedTab ? _received : _sent;
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: BrandAppBar(
        title: 'Interests',
        icon: Icons.favorite_outline_rounded,
        leading: IconButton(tooltip: 'Open navigation menu', onPressed: widget.onOpenMenu, icon: const Icon(Icons.menu_rounded,color:AppPalette.surface)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppPalette.surface,
          unselectedLabelColor: AppPalette.champagne,
          indicatorColor: AppPalette.gold,
          tabs: [Tab(text: _received.isEmpty?'Received':'Received (${_received.where((e)=>_read(e,['status'])=='Pending').length} new)'), Tab(text: 'Sent (${_sent.length})')],
        ),
        actions: [IconButton(tooltip: 'Refresh', onPressed: _loading || _working ? null : _load, icon: const Icon(AppIcons.refresh,color:Color(0xFFB68A55)))],
      ),
      body: _loading
        ? const _InterestsSkeleton()
        : _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.error_outline,color:AppPalette.error,size:34),
              const SizedBox(height:10),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height:6),
              TextButton(onPressed: _load, child: const Text('Retry')),
            ])))
          : items.isEmpty
            ? UserEmptyState(
                icon:receivedTab?Icons.inbox_outlined:Icons.outbox_outlined,
                title:receivedTab?'No interests received yet':'Your sent interests will appear here',
                message:receivedTab?'When someone expresses interest in your profile, you will see it here.':'Explore compatible profiles and send an introduction when you find someone suitable.',
                action:FilledButton.icon(onPressed:widget.onFindMatches,icon:const Icon(Icons.search_rounded,size:16),label:const Text('Find matches')),
              )
            : RefreshIndicator(
                color: AppPalette.maroon,
                onRefresh: _load,
                child: Builder(builder: (context) {
                  final total = receivedTab ? _receivedTotal : _sentTotal;
                  final hasMore = total != null && items.length < total;
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18,18,18,30),
                    itemCount: items.length + (hasMore ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index >= items.length) {
                        return Center(
                          child: TextButton(
                            onPressed: _loadingMore ? null : () => _loadMore(receivedTab),
                            child: Text(_loadingMore ? 'Loading…' : 'Load more'),
                          ),
                        );
                      }
                      return AdminFadeIn(key:ValueKey(_read(items[index],['id'])),delay:Duration(milliseconds:25*index),child:_card(items[index], receivedTab));
                    },
                  );
                }),
              ),
    );
  }

  Widget _card(Map<String, dynamic> item, bool received) {
    final first = _read(item, ['firstName']);
    final last = _read(item, ['lastName']);
    final name = (first + ' ' + last).trim();
    final status = _read(item, ['status']);
    final dob=DateTime.tryParse(_read(item,['dateOfBirth']));
    String age='';if(dob!=null){final now=DateTime.now();var years=now.year-dob.year;if(now.month<dob.month||(now.month==dob.month&&now.day<dob.day))years--;age='$years yrs';}
    final details = [age,_read(item,['gender']),_read(item, ['profession']), _read(item, ['cityName']), _read(item, ['religionName']), _read(item, ['casteName'])]
        .where((value) => value.isNotEmpty).join(' · ');
    final actions = <Widget>[];
    // Labels mirror Web's InterestsPage.tsx copy exactly ("Decline"/"Resubmit"),
    // not Flutter's earlier "Reject"/"Resend" wording — same action/endpoint.
    if (received && status == 'Pending') {
      actions.add(_chip('Decline',Icons.close_rounded,const Color(0xFFBF6A02),_working?null:()=>_act(item,'reject')));
      actions.add(_chip('Accept',AppIcons.taskDone,const Color(0xFF287A55),_working?null:()=>_act(item,'accept')));
    } else if (received && status == 'Rejected') {
      actions.add(_chip('Accept',AppIcons.taskDone,const Color(0xFF287A55),_working?null:()=>_act(item,'accept')));
    } else if (!received && status == 'Rejected') {
      actions.add(_chip('Resubmit',Icons.send_rounded,AppPalette.gold,_working?null:()=>_act(item,'resubmit')));
    } else if (!received && status == 'Pending') {
      actions.add(_chip('Withdraw',Icons.undo_rounded,AppPalette.secondary,_working?null:()=>_act(item,'withdraw')));
    } else if (received && status == 'Accepted') {
      // Matches Web exactly: Message + Reject only show on the Received tab -
      // the Sent tab shows no action for an already-accepted interest.
      actions.add(_chip('Message',Icons.chat_bubble_outline_rounded,const Color(0xFF2E6F9E),_working?null:()=>_openChat(item)));
      actions.add(_chip('Reject connection',Icons.link_off_rounded,AppPalette.error,_working?null:()=>_act(item,'reject')));
    }
    final statusColor=status=='Accepted'?const Color(0xFF287A55):status=='Rejected'?AppPalette.error:AppPalette.gold;
    return UserSurfaceCard(
      padding:const EdgeInsets.all(14),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Container(width:48,height:58,decoration:BoxDecoration(color:AppPalette.background,borderRadius:BorderRadius.circular(7),border:Border.all(color:AppPalette.border)),clipBehavior:Clip.antiAlias,child:_avatars[_read(item,['userId'])]==null?Center(child:Text(name.isEmpty?'V':name[0].toUpperCase(),style:const TextStyle(color:AppPalette.maroon,fontSize:18,fontWeight:FontWeight.w700))):Image.memory(_avatars[_read(item,['userId'])]!,fit:BoxFit.cover)),
          const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(name.isEmpty?'VedicVivah member':name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:14,fontWeight:FontWeight.w700,color:AppPalette.darkMaroon)),
            if(details.isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text(details,style:const TextStyle(fontSize:11,height:1.4,color:AppPalette.secondary))),
            if(status=='Accepted')Padding(padding:const EdgeInsets.only(top:6),child:Text(_read(item,['contactNumber']).isEmpty?'Contact number unavailable.':'Contact: ${_read(item,['contactNumber'])}',style:const TextStyle(fontSize:11,color:AppPalette.maroon,fontWeight:FontWeight.w600)))
            else if(status=='Pending'||status=='Rejected')const Padding(padding:EdgeInsets.only(top:6),child:Text('Contact visible after accept',style:TextStyle(fontSize:10,color:AppPalette.secondary,fontStyle:FontStyle.italic))),
          ])),
          const SizedBox(width:8),
          UserStatusPill(label:status,color:statusColor),
        ]),
        if(actions.isNotEmpty)Padding(padding:const EdgeInsets.only(top:13),child:Wrap(alignment:WrapAlignment.end,spacing:8,runSpacing:8,children:actions)),
      ]),
    );
  }
  Widget _chip(String label,IconData icon,Color color,VoidCallback? onTap)=>Material(
    color: color.withValues(alpha: onTap==null ? .06 : .12),
    borderRadius: BorderRadius.circular(30),
    child: InkWell(onTap:onTap,borderRadius:BorderRadius.circular(30),splashColor:color.withValues(alpha:.2),child:Padding(
      padding: const EdgeInsets.symmetric(horizontal:12,vertical:8),
      child: Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:14,color:onTap==null?AppPalette.secondary:color),const SizedBox(width:6),Text(label,style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:onTap==null?AppPalette.secondary:color))]),
    )),
  );
}

class _InterestsSkeleton extends StatelessWidget{
  const _InterestsSkeleton();
  @override Widget build(BuildContext context)=>ListView.separated(
    padding:const EdgeInsets.all(14),itemCount:5,
    separatorBuilder:(_,__)=>const SizedBox(height:10),
    itemBuilder:(_,__)=>const AdminShimmer(height:92,borderRadius:16),
  );
}
