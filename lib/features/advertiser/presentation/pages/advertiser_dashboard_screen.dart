import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/storage/session_store.dart';
import '../../../admin/data/advertisement_realtime_service.dart';
import '../../../../core/errors/friendly_error_message.dart';
// (shared service lives under admin/data/ since this feature grew out of the
// admin advertisements screen; both the admin list and this dashboard use it)

/// Mirrors AdvertiserDashboardPage.tsx (Web) - the company owner's read-only
/// view of their own campaign: days/views remaining, their creative (photo
/// and/or video, with real playback) and its per-media view counts, and who
/// viewed it recently. There is nothing to edit here - renewing, uploading
/// and editing media all stay Admin/Web-only, same split used throughout
/// the advertisements feature.
class AdvertiserDashboardScreen extends StatefulWidget {
  const AdvertiserDashboardScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdvertiserDashboardScreen> createState() =>
      AdvertiserDashboardScreenState();
}

class AdvertiserDashboardScreenState extends State<AdvertiserDashboardScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  AdvertisementRealtimeService? _realtime;

  @override
  void initState() {
    super.initState();
    _load();
    _realtime = AdvertisementRealtimeService(
      api: widget.apiClient,
      mode: 'campaign',
      onImpression: (campaignId, photoViews, videoViews) {
        if (!mounted) return;
        final current = _data;
        if (current == null || current['campaignId']?.toString() != campaignId)
          return;
        setState(() {
          _data = {
            ...current,
            'photoViews': photoViews,
            'videoViews': videoViews
          };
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

  Future<void> refresh() => _load();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.apiClient
          .get('/advertisements/company/dashboard', authenticated: true);
      if (!mounted) return;
      final data = Map<String, dynamic>.from(response['data'] as Map);
      setState(() {
        _data = data;
        _loading = false;
      });
      final campaignId = data['campaignId']?.toString();
      if (campaignId != null) await _realtime?.joinCampaign(campaignId);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(_error!,
                  style: const TextStyle(color: AppPalette.error))));
    }
    final data = _data;
    if (data == null) return const SizedBox.shrink();

    final hasActiveCampaign = data['hasActiveCampaign'] == true;
    final companyName = (data['companyName'] ?? 'Your Company').toString();

    if (!hasActiveCampaign) {
      return RefreshIndicator(
        color: AppPalette.maroon,
        onRefresh: _load,
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const SizedBox(height: 40),
              const Icon(Icons.campaign_outlined,
                  size: 48, color: AppPalette.secondary),
              const SizedBox(height: 14),
              Text(companyName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                      color: AppPalette.darkMaroon),
                  textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text('No active campaign',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text(
                "Your advertisement isn't running right now. Please contact VedicVivah to renew it.",
                textAlign: TextAlign.center,
                style: TextStyle(color: AppPalette.secondary),
              ),
            ]),
          ),
        ]),
      );
    }

    final campaignId = data['campaignId']?.toString();
    final hasPhoto = data['hasPhoto'] == true;
    final hasVideo = data['hasVideo'] == true;
    final photoViews = (data['photoViews'] as num?)?.toInt() ?? 0;
    final videoViews = (data['videoViews'] as num?)?.toInt() ?? 0;
    final daysLeft = data['daysLeft'];
    final viewsLeft = data['viewsLeft'];
    final viewsUsed = (data['viewsUsed'] as num?)?.toInt() ?? 0;
    final viewsAllowed = data['viewsAllowed'];
    final viewers = (data['recentViewers'] as List?)
            ?.whereType<Map>()
            .map((v) => Map<String, dynamic>.from(v))
            .toList() ??
        const <Map<String, dynamic>>[];

    return RefreshIndicator(
      color: AppPalette.maroon,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          Text(companyName,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: AppPalette.darkMaroon)),
          const SizedBox(height: 2),
          const Text(
              'Track how your advertisement is performing on VedicVivah.',
              style: TextStyle(fontSize: 12, color: AppPalette.secondary)),
          const SizedBox(height: 16),
          const Text('OVERVIEW',
              style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.8,
                  color: AppPalette.gold,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.3,
            children: [
              _StatCard(
                  label: 'Days Remaining',
                  value: '${daysLeft ?? '—'}',
                  icon: Icons.event_outlined),
              _StatCard(
                  label: 'Views Remaining',
                  value: '${viewsLeft ?? '—'}',
                  icon: Icons.visibility_outlined),
              _StatCard(
                  label: 'Views Used',
                  value: '$viewsUsed / ${viewsAllowed ?? '—'}',
                  icon: Icons.groups_outlined),
              if (hasPhoto)
                _StatCard(
                    label: 'Photo Views',
                    value: '$photoViews',
                    icon: Icons.image_outlined),
              if (hasVideo)
                _StatCard(
                    label: 'Video Views',
                    value: '$videoViews',
                    icon: Icons.videocam_outlined),
            ],
          ),
          const SizedBox(height: 18),
          if ((hasPhoto || hasVideo) && campaignId != null) ...[
            const Text('YOUR CREATIVE',
                style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.8,
                    color: AppPalette.gold,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (hasPhoto)
              _MediaTile(
                  apiClient: widget.apiClient,
                  campaignId: campaignId,
                  isVideo: false,
                  views: photoViews),
            if (hasPhoto) const SizedBox(height: 10),
            if (hasVideo)
              _MediaTile(
                  apiClient: widget.apiClient,
                  campaignId: campaignId,
                  isVideo: true,
                  views: videoViews),
            const SizedBox(height: 18),
          ],
          const Text('AUDIENCE',
              style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.8,
                  color: AppPalette.gold,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('Who viewed your ad',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppPalette.darkMaroon)),
          const SizedBox(height: 10),
          if (viewers.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppPalette.border)),
              child: const Column(children: [
                Icon(Icons.visibility_outlined,
                    size: 26, color: AppPalette.secondary),
                SizedBox(height: 8),
                Text('No views yet',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text("As soon as a member sees your ad, they'll show up here.",
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 12, color: AppPalette.secondary)),
              ]),
            )
          else
            Container(
              decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppPalette.border)),
              child: Column(
                children: viewers.asMap().entries.map((entry) {
                  final viewer = entry.value;
                  final name = (viewer['viewerName'] ?? 'Member').toString();
                  final viewedAt = DateTime.tryParse(
                          (viewer['viewedAtUtc'] ?? '').toString())
                      ?.toLocal();
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      border: entry.key == viewers.length - 1
                          ? null
                          : const Border(
                              bottom: BorderSide(color: AppPalette.border)),
                    ),
                    child: Row(children: [
                      Expanded(
                          child: Text(name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13))),
                      Text(
                          viewedAt == null
                              ? '—'
                              : '${viewedAt.day}/${viewedAt.month}/${viewedAt.year}',
                          style: const TextStyle(
                              fontSize: 12, color: AppPalette.secondary)),
                    ]),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppPalette.surface,
              AppPalette.champagne.withOpacity(0.35)
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppPalette.border),
          boxShadow: [
            BoxShadow(
                color: AppPalette.gold.withOpacity(0.12),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppPalette.gold, AppPalette.maroon]),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: Colors.white),
              ),
              const SizedBox(height: 10),
              Text(value,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.darkMaroon)),
              Text(label,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.secondary)),
            ]),
      );
}

class _MediaTile extends StatefulWidget {
  const _MediaTile(
      {required this.apiClient,
      required this.campaignId,
      required this.isVideo,
      required this.views});
  final ApiClient apiClient;
  final String campaignId;
  final bool isVideo;
  final int views;

  @override
  State<_MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<_MediaTile> {
  Uint8List? _photoBytes;
  VideoPlayerController? _videoController;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) {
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
        if (mounted) setState(() => _error = 'Unable to load the video.');
      });
    } else {
      widget.apiClient
          .getBytes('/advertisements/campaigns/${widget.campaignId}/photo',
              authenticated: true)
          .then((bytes) {
        if (mounted) setState(() => _photoBytes = bytes);
      }).catchError((_) {
        if (mounted) setState(() => _error = 'Unable to load the photo.');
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
    Widget content;
    if (_error != null) {
      content = Padding(
          padding: const EdgeInsets.all(20),
          child: Text(_error!,
              style: const TextStyle(color: AppPalette.error, fontSize: 12)));
    } else if (widget.isVideo) {
      final controller = _videoController;
      content = controller != null && controller.value.isInitialized
          ? GestureDetector(
              onTap: () => controller.value.isPlaying
                  ? controller.pause()
                  : controller.play(),
              child: AspectRatio(
                aspectRatio: controller.value.aspectRatio,
                child: Stack(alignment: Alignment.center, children: [
                  VideoPlayer(controller),
                  AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) => controller.value.isPlaying
                        ? const SizedBox.shrink()
                        : Container(
                            padding: const EdgeInsets.all(14),
                            decoration: const BoxDecoration(
                                color: Colors.black45, shape: BoxShape.circle),
                            child: const Icon(Icons.play_arrow,
                                color: Colors.white, size: 32)),
                  ),
                ]),
              ),
            )
          : const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()));
    } else {
      content = _photoBytes != null
          ? ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: Image.memory(_photoBytes!, fit: BoxFit.contain))
          : const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()));
    }
    return Container(
      decoration: BoxDecoration(
          color: AppPalette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppPalette.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
            color: AppPalette.background,
            alignment: Alignment.center,
            child: content),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            Icon(
                widget.isVideo ? Icons.videocam_outlined : Icons.image_outlined,
                size: 15,
                color: AppPalette.darkMaroon),
            const SizedBox(width: 6),
            Text(widget.isVideo ? 'Video' : 'Photo',
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppPalette.darkMaroon)),
            const Spacer(),
            Text('${widget.views} view${widget.views == 1 ? '' : 's'}',
                style:
                    const TextStyle(fontSize: 12, color: AppPalette.secondary)),
          ]),
        ),
      ]),
    );
  }
}
