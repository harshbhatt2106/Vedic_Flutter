import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/app_icons.dart';
import '../../../../core/api/api_client.dart';
import '../../../admin/presentation/widgets/admin_motion.dart';

class UserInterestsScreen extends StatefulWidget {
  const UserInterestsScreen({super.key, required this.apiClient, required this.onOpenChat, required this.onOpenMenu, required this.onFindMatches});
  final ApiClient apiClient;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenMenu;
  final VoidCallback onFindMatches;

  @override
  State<UserInterestsScreen> createState() => _UserInterestsScreenState();
}

class _UserInterestsScreenState extends State<UserInterestsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = true;
  bool _working = false;
  String? _error;
  List<Map<String, dynamic>> _received = [];
  List<Map<String, dynamic>> _sent = [];
  final Map<String,Uint8List> _avatars={};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(() {
      if (mounted && !_tabs.indexIsChanging) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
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
      });
      for(final item in [..._received,..._sent]){
        final userId=_read(item,['userId']);if(userId.isEmpty||_avatars.containsKey(userId))continue;
        unawaited(widget.apiClient.getBytes('/user-profile/$userId/primary-photo',authenticated:true).then((bytes){if(mounted)setState(()=>_avatars[userId]=bytes);}).catchError((_){}));
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('ApiException: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _read(Map<String, dynamic> item, List<String> keys) {
    for (final key in keys) {
      final value = item[key];
      if (value != null && value.toString().trim().isNotEmpty) return value.toString();
    }
    return '';
  }

  Future<void> _openChat(Map<String,dynamic> item) async { final userId=_read(item,['userId']);if(userId.isEmpty)return;setState(()=>_working=true);try{await widget.apiClient.post('/conversations/$userId',body:{},authenticated:true);widget.onOpenChat();}catch(e){if(mounted)setState(()=>_error=e.toString().replaceFirst('ApiException: ',''));}finally{if(mounted)setState(()=>_working=false);} }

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
      if (mounted) setState(() => _error = error.toString().replaceFirst('ApiException: ', ''));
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
      appBar: AppBar(
        leading: IconButton(tooltip: 'Open navigation menu', onPressed: widget.onOpenMenu, icon: const Icon(Icons.menu_rounded, color: AppPalette.maroon)),
        backgroundColor: AppPalette.background,
        title: const Text('Interests', style: TextStyle(color: AppPalette.darkMaroon)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppPalette.maroon,
          unselectedLabelColor: AppPalette.secondary,
          indicatorColor: AppPalette.gold,
          tabs: [Tab(text: _received.isEmpty?'Received':'Received (${_received.where((e)=>_read(e,['status'])=='Pending').length} new)'), Tab(text: 'Sent (${_sent.length})')],
        ),
        actions: [IconButton(onPressed: _loading || _working ? null : _load, icon: const Icon(AppIcons.refresh, color: AppPalette.maroon))],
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
            ? Center(child: Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
                Icon(receivedTab?Icons.inbox_outlined:Icons.outbox_outlined,size:40,color:AppPalette.gold),
                const SizedBox(height:10),
                Text(receivedTab ? 'No interests received yet.' : 'Browse Find matches and send an interest to someone you like.', style: const TextStyle(color: AppPalette.secondary), textAlign: TextAlign.center),
                const SizedBox(height:14),
                FilledButton.icon(onPressed: widget.onFindMatches, icon: const Icon(Icons.favorite, size:16), label: const Text('Find matches')),
              ])))
            : RefreshIndicator(
                color: AppPalette.maroon,
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => AdminFadeIn(delay:Duration(milliseconds:25*index),child:_card(items[index], receivedTab)),
                ),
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
    } else if (status == 'Accepted') {
      actions.add(_chip('Message',Icons.chat_bubble_outline_rounded,const Color(0xFF2E6F9E),_working?null:()=>_openChat(item)));
      if(received)actions.add(_chip('Reject connection',Icons.link_off_rounded,AppPalette.error,_working?null:()=>_act(item,'reject')));
    }
    final statusColor=status=='Accepted'?const Color(0xFF287A55):status=='Rejected'?AppPalette.error:AppPalette.gold;
    return Container(
      decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border), boxShadow: [BoxShadow(color: AppPalette.darkMaroon.withValues(alpha: .04), blurRadius: 8, offset: const Offset(0, 3))]),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width:44,height:44,decoration:BoxDecoration(shape:BoxShape.circle,gradient: _avatars[_read(item,['userId'])]==null?const LinearGradient(colors:[AppPalette.gold,AppPalette.champagne]):null),clipBehavior:Clip.antiAlias,child:_avatars[_read(item,['userId'])]==null?Center(child:Text(name.isEmpty?'V':name[0].toUpperCase(),style:const TextStyle(color:AppPalette.darkMaroon,fontWeight:FontWeight.w700))):Image.memory(_avatars[_read(item,['userId'])]!,fit:BoxFit.cover)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isEmpty ? 'VedicVivah member' : name, style: const TextStyle(fontWeight: FontWeight.w600, color: AppPalette.darkMaroon)),
              if (details.isNotEmpty) Text(details, style: const TextStyle(fontSize: 12, color: AppPalette.secondary)),
              if (status == 'Accepted')
                Text(_read(item, ['contactNumber']).isEmpty ? 'Contact number unavailable.' : 'Contact: ${_read(item, ['contactNumber'])}', style: const TextStyle(fontSize: 12, color: AppPalette.maroon, fontWeight: FontWeight.w600))
              else if (status == 'Pending' || status == 'Rejected')
                const Text('Contact visible after accept', style: TextStyle(fontSize: 11, color: AppPalette.secondary, fontStyle: FontStyle.italic)),
            ])),
            Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:4),decoration:BoxDecoration(color:statusColor.withValues(alpha:.12),borderRadius:BorderRadius.circular(20)),child:Text(status, style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.w700))),
          ]),
          if (actions.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(alignment:WrapAlignment.end,spacing:8,runSpacing:8,children:actions),
          ),
        ]),
      ),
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
