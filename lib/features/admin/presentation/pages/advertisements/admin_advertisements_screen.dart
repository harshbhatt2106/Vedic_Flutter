import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import '../../../../../core/config/app_config.dart';
import '../../../../../core/storage/session_store.dart';
import '../../../data/advertisement_realtime_service.dart';
import '../../../../../core/errors/friendly_error_message.dart';
import 'admin_advertiser_company_form_sheet.dart';

/// Mirrors AdvertisementsPage.tsx: registering/editing a company, seeing
/// which companies have a photo or video creative and how many views each
/// one got, viewing/uploading/deleting that creative, filtering by company
/// name and by active/expired status, and one-click renewing an expired
/// campaign.
class AdminAdvertisementsScreen extends StatefulWidget {
  const AdminAdvertisementsScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminAdvertisementsScreen> createState() =>
      _AdminAdvertisementsScreenState();
}

enum _StatusFilter { all, active, expired }

class _AdminAdvertisementsScreenState extends State<AdminAdvertisementsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _companies = [];
  String? _busySlot;
  String _query = '';
  _StatusFilter _statusFilter = _StatusFilter.all;

  List<Map<String, dynamic>> get _filteredCompanies {
    final query = _query.trim().toLowerCase();
    return _companies.where((company) {
      if (_statusFilter == _StatusFilter.active && company['isExpired'] == true)
        return false;
      if (_statusFilter == _StatusFilter.expired &&
          company['isExpired'] != true) return false;
      if (query.isEmpty) return true;
      final haystack = [
        company['companyName'],
        company['ownerName'],
        company['mobileNumber'],
        company['email']
      ].where((v) => v != null).join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  AdvertisementRealtimeService? _realtime;

  @override
  void initState() {
    super.initState();
    _load();
    _realtime = AdvertisementRealtimeService(
      api: widget.apiClient,
      mode: 'admin',
      onImpression: (campaignId, photoViews, videoViews) {
        if (!mounted) return;
        setState(() {
          _companies = _companies.map((c) {
            if (c['activeCampaignId']?.toString() != campaignId) return c;
            return {...c, 'photoViews': photoViews, 'videoViews': videoViews};
          }).toList();
        });
      },
    );
    unawaited(_realtime!.connect());
  }

  @override
  void dispose() {
    unawaited(_realtime?.dispose());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient
          .get('/advertisements/admin/companies', authenticated: true);
      final raw = response['data'];
      final companies = raw is List
          ? raw
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _companies = companies;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  void _viewCreative(Map<String, dynamic> company) {
    final campaignId = company['activeCampaignId']?.toString();
    if (campaignId == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: _CreativeViewDialog(
          apiClient: widget.apiClient,
          campaignId: campaignId,
          hasPhoto: company['hasPhoto'] == true,
          hasVideo: company['hasVideo'] == true,
          photoViews: (company['photoViews'] as num?)?.toInt() ?? 0,
          videoViews: (company['videoViews'] as num?)?.toInt() ?? 0,
        ),
      ),
    );
  }

  Future<void> _promptUpload(String campaignId) async {
    final isVideo = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upload creative'),
        content: const Text('What would you like to upload?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          OutlinedButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Photo')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Video')),
        ],
      ),
    );
    if (isVideo == null || !mounted) return;
    await _uploadMedia(campaignId, isVideo);
  }

  Future<void> _uploadMedia(String campaignId, bool isVideo) async {
    try {
      final picker = ImagePicker();
      final picked = isVideo
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final maxBytes = isVideo ? 50 * 1024 * 1024 : 5 * 1024 * 1024;
      if (bytes.isEmpty || bytes.length > maxBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(bytes.isEmpty
                ? 'The selected file is empty.'
                : '${isVideo ? 'Video' : 'Photo'} size must be under ${isVideo ? 50 : 5} MB.')));
        return;
      }
      if (!mounted) return;
      final slotKey = '$campaignId-${isVideo ? 'video' : 'photo'}';
      setState(() => _busySlot = slotKey);
      await widget.apiClient.putMultipartFile(
        '/advertisements/admin/campaigns/$campaignId/media',
        bytes: Uint8List.fromList(bytes),
        filename: picked.name,
        fieldName: isVideo ? 'video' : 'photo',
        authenticated: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${isVideo ? 'Video' : 'Photo'} uploaded.')));
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _busySlot = null);
    }
  }

  Future<void> _promptDelete(
      String campaignId, bool hasPhoto, bool hasVideo) async {
    if (!hasPhoto && !hasVideo) return;
    bool isVideo;
    if (hasPhoto && hasVideo) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete creative'),
          content: const Text('Which one do you want to delete?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Photo')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Video')),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      isVideo = choice;
    } else {
      isVideo = hasVideo;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${isVideo ? 'video' : 'photo'}?'),
        content: Text(
            'This deletes the current ${isVideo ? 'video' : 'photo'} creative from this campaign. You can upload a new one any time.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final slotKey = '$campaignId-${isVideo ? 'video' : 'photo'}';
    setState(() => _busySlot = slotKey);
    try {
      await widget.apiClient.delete(
          '/advertisements/admin/campaigns/$campaignId/media/${isVideo ? 'video' : 'photo'}',
          authenticated: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${isVideo ? 'Video' : 'Photo'} deleted.')));
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _busySlot = null);
    }
  }

  Future<void> _openForm([Map<String, dynamic>? company]) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => AdminAdvertiserCompanyFormSheet(apiClient: widget.apiClient, company: company),
    );
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    await _load();
  }

  Future<void> _renew(String companyId, String companyName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renew campaign?'),
        content: Text(
            'Renew "$companyName"\'s campaign with the same duration, views allowed, amount and location.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Renew')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final slotKey = 'renew-$companyId';
    setState(() => _busySlot = slotKey);
    try {
      await widget.apiClient.post(
          '/advertisements/admin/companies/$companyId/renew',
          body: const {},
          authenticated: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$companyName\'s campaign was renewed.')));
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(friendlyErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _busySlot = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredCompanies;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        child: Column(children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Add Company'),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            decoration: InputDecoration(
              hintText: 'Search by company, owner or mobile',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: AppPalette.background,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppPalette.border)),
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _filterChip('All', _StatusFilter.all)),
            const SizedBox(width: 8),
            Expanded(child: _filterChip('Active', _StatusFilter.active)),
            const SizedBox(width: 8),
            Expanded(child: _filterChip('Expired', _StatusFilter.expired)),
          ]),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          color: AppPalette.maroon,
          onRefresh: _load,
          child: _loading
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator()))
              : _error != null
                  ? ListView(children: [
                      Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(_error!,
                              style: const TextStyle(color: AppPalette.error)))
                    ])
                  : _companies.isEmpty
                      ? ListView(children: const [
                          Padding(
                              padding: EdgeInsets.all(30),
                              child: Center(
                                  child: Text('No advertiser companies yet.',
                                      style: TextStyle(
                                          color: AppPalette.secondary))))
                        ])
                      : filtered.isEmpty
                          ? ListView(children: const [
                              Padding(
                                  padding: EdgeInsets.all(30),
                                  child: Center(
                                      child: Text(
                                          'No companies match this filter.',
                                          style: TextStyle(
                                              color: AppPalette.secondary))))
                            ])
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 14, 24),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) => _CompanyCard(
                                company: filtered[index],
                                busySlotKey: _busySlot,
                                onView: _viewCreative,
                                onEdit: _openForm,
                                onUpload: _promptUpload,
                                onDelete: _promptDelete,
                                onRenew: _renew,
                              ),
                            ),
        ),
      ),
    ]);
  }

  Widget _filterChip(String label, _StatusFilter value) {
    final selected = _statusFilter == value;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _statusFilter = value),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppPalette.maroon : AppPalette.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected ? AppPalette.maroon : AppPalette.border),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppPalette.secondary)),
      ),
    );
  }
}

class _CreativeViewDialog extends StatefulWidget {
  const _CreativeViewDialog({
    required this.apiClient,
    required this.campaignId,
    required this.hasPhoto,
    required this.hasVideo,
    required this.photoViews,
    required this.videoViews,
  });
  final ApiClient apiClient;
  final String campaignId;
  final bool hasPhoto;
  final bool hasVideo;
  final int photoViews;
  final int videoViews;

  @override
  State<_CreativeViewDialog> createState() => _CreativeViewDialogState();
}

class _CreativeViewDialogState extends State<_CreativeViewDialog> {
  Uint8List? _photoBytes;
  VideoPlayerController? _videoController;
  String? _photoError;
  String? _videoError;

  @override
  void initState() {
    super.initState();
    if (widget.hasPhoto) {
      widget.apiClient
          .getBytes('/advertisements/campaigns/${widget.campaignId}/photo',
              authenticated: true)
          .then((bytes) {
        if (mounted) setState(() => _photoBytes = bytes);
      }).catchError((_) {
        if (mounted) setState(() => _photoError = 'Unable to load the photo.');
      });
    }
    if (widget.hasVideo) {
      final token = SessionStore.instance.current?.accessToken;
      final controller = VideoPlayerController.networkUrl(
        AppConfig.endpoint(
            '/advertisements/campaigns/${widget.campaignId}/video'),
        httpHeaders: token == null || token.isEmpty
            ? const {}
            : {'Authorization': 'Bearer $token'},
      );
      _videoController = controller;
      controller.initialize().then((_) {
        if (!mounted) return;
        controller.setLooping(true);
        setState(() {});
      }).catchError((_) {
        if (mounted) setState(() => _videoError = 'Unable to load the video.');
      });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close))),
              if (!widget.hasPhoto && !widget.hasVideo)
                const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                        child: Text('No creative uploaded yet.',
                            style: TextStyle(color: AppPalette.secondary)))),
              if (widget.hasPhoto) ...[
                const Text('Photo',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppPalette.darkMaroon)),
                const SizedBox(height: 6),
                if (_photoError != null)
                  Text(_photoError!,
                      style: const TextStyle(color: AppPalette.error))
                else if (_photoBytes != null)
                  Image.memory(_photoBytes!, fit: BoxFit.contain)
                else
                  const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator())),
                const SizedBox(height: 4),
                Text(
                    '${widget.photoViews} view${widget.photoViews == 1 ? '' : 's'}',
                    style: const TextStyle(
                        fontSize: 12, color: AppPalette.secondary)),
                const SizedBox(height: 16),
              ],
              if (widget.hasVideo) ...[
                const Text('Video',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppPalette.darkMaroon)),
                const SizedBox(height: 6),
                if (_videoError != null)
                  Text(_videoError!,
                      style: const TextStyle(color: AppPalette.error))
                else if (_videoController != null &&
                    _videoController!.value.isInitialized)
                  GestureDetector(
                    onTap: () => _videoController!.value.isPlaying
                        ? _videoController!.pause()
                        : _videoController!.play(),
                    child: AspectRatio(
                      aspectRatio: _videoController!.value.aspectRatio,
                      child: Stack(alignment: Alignment.center, children: [
                        VideoPlayer(_videoController!),
                        AnimatedBuilder(
                          animation: _videoController!,
                          builder: (context, _) => _videoController!
                                  .value.isPlaying
                              ? const SizedBox.shrink()
                              : Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: const BoxDecoration(
                                      color: Colors.black45,
                                      shape: BoxShape.circle),
                                  child: const Icon(Icons.play_arrow,
                                      color: Colors.white, size: 32)),
                        ),
                      ]),
                    ),
                  )
                else
                  const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator())),
                const SizedBox(height: 4),
                Text(
                    '${widget.videoViews} view${widget.videoViews == 1 ? '' : 's'}',
                    style: const TextStyle(
                        fontSize: 12, color: AppPalette.secondary)),
              ],
            ]),
      ),
    );
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({
    required this.company,
    required this.busySlotKey,
    required this.onView,
    required this.onEdit,
    required this.onUpload,
    required this.onDelete,
    required this.onRenew,
  });
  final Map<String, dynamic> company;
  final String? busySlotKey;
  final void Function(Map<String, dynamic> company) onView;
  final void Function(Map<String, dynamic> company) onEdit;
  final void Function(String campaignId) onUpload;
  final void Function(String campaignId, bool hasPhoto, bool hasVideo) onDelete;
  final void Function(String companyId, String companyName) onRenew;

  @override
  Widget build(BuildContext context) {
    final companyId = company['companyId'].toString();
    final companyName = (company['companyName'] ?? 'Company').toString();
    final ownerName = (company['ownerName'] ?? '').toString();
    final mobileNumber = (company['mobileNumber'] ?? '').toString();
    final campaignId = company['activeCampaignId']?.toString();
    final hasPhoto = company['hasPhoto'] == true;
    final hasVideo = company['hasVideo'] == true;
    final photoViews = (company['photoViews'] as num?)?.toInt() ?? 0;
    final videoViews = (company['videoViews'] as num?)?.toInt() ?? 0;
    final viewsUsed = company['viewsUsed'];
    final viewsAllowed = company['viewsAllowed'];
    final isExpired = company['isExpired'] == true;
    final renewBusy = busySlotKey == 'renew-$companyId';
    final mediaBusy = campaignId != null &&
        busySlotKey != null &&
        busySlotKey!.startsWith('$campaignId-');

    Widget actionChip(
        {required IconData icon,
        required String text,
        required Color color,
        required VoidCallback? onTap}) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: .35)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(text,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: color)),
          ]),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.border.withValues(alpha: .9)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(companyName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppPalette.darkMaroon)),
              const SizedBox(height: 3),
              Text('$ownerName · $mobileNumber',
                  style: const TextStyle(
                      fontSize: 12, color: AppPalette.secondary)),
            ]),
          ),
          IconButton(
            onPressed: () => onEdit(company),
            icon: const Icon(Icons.edit_outlined, size: 18),
            color: AppPalette.secondary,
            tooltip: 'Edit company details',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: (isExpired ? AppPalette.error : const Color(0xFF287A55))
                  .withValues(alpha: .1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(isExpired ? 'Expired' : 'Active',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isExpired
                        ? AppPalette.error
                        : const Color(0xFF287A55))),
          ),
        ]),
        if (viewsAllowed != null) ...[
          const SizedBox(height: 6),
          Text('Campaign views: ${viewsUsed ?? 0} / $viewsAllowed',
              style:
                  const TextStyle(fontSize: 12, color: AppPalette.secondary)),
        ],
        if (campaignId != null) ...[
          const SizedBox(height: 4),
          Text(
            'Photo: ${hasPhoto ? '$photoViews view${photoViews == 1 ? '' : 's'}' : 'not uploaded'} · Video: ${hasVideo ? '$videoViews view${videoViews == 1 ? '' : 's'}' : 'not uploaded'}',
            style: const TextStyle(fontSize: 12, color: AppPalette.secondary),
          ),
          const SizedBox(height: 10),
          if (mediaBusy)
            const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              actionChip(
                  icon: Icons.visibility_outlined,
                  text: 'View',
                  color: AppPalette.darkMaroon,
                  onTap: (hasPhoto || hasVideo) ? () => onView(company) : null),
              actionChip(
                  icon: Icons.upload_outlined,
                  text: 'Upload',
                  color: AppPalette.darkMaroon,
                  onTap: () => onUpload(campaignId)),
              actionChip(
                  icon: Icons.delete_outline_rounded,
                  text: 'Delete',
                  color: AppPalette.error,
                  onTap: (hasPhoto || hasVideo)
                      ? () => onDelete(campaignId, hasPhoto, hasVideo)
                      : null),
            ]),
        ] else ...[
          const SizedBox(height: 6),
          const Text('No campaign found for this company yet.',
              style: TextStyle(
                  fontSize: 11,
                  color: AppPalette.secondary,
                  fontStyle: FontStyle.italic)),
        ],
        if (isExpired) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  renewBusy ? null : () => onRenew(companyId, companyName),
              icon: renewBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.autorenew_rounded, size: 18),
              label: Text(renewBusy ? 'Renewing...' : 'Renew with same plan'),
              style: FilledButton.styleFrom(backgroundColor: AppPalette.maroon),
            ),
          ),
        ],
      ]),
    );
  }
}
