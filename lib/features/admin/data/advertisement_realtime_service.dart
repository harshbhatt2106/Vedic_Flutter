import 'package:signalr_netcore/signalr_client.dart';
import '../../../core/config/app_config.dart';
import '../../../core/api/api_client.dart';

/// Pushes live photo/video view-count updates - a member scrolling an ad into
/// view triggers RecordAdImpressionCommand on the backend, which broadcasts the
/// campaign's fresh counts here, so the admin company list and the advertiser's
/// own dashboard update immediately instead of needing a manual refresh.
///
/// mode 'admin' joins the shared group that receives every campaign's updates
/// (the admin list shows many companies at once); mode 'campaign' joins only
/// one campaign's group (the advertiser dashboard only cares about its own).
class AdvertisementRealtimeService {
  HubConnection? _connection;
  String? _joinedCampaignId;
  final ApiClient api;
  final String mode;
  final void Function(String campaignId, int photoViews, int videoViews)
      onImpression;

  AdvertisementRealtimeService(
      {required this.api, required this.mode, required this.onImpression});

  Future<void> connect() async {
    if (_connection?.state == HubConnectionState.Connected) return;
    final base = AppConfig.apiBaseUrl
        .trim()
        .replaceFirst(RegExp(r'/api/?$'), '')
        .replaceFirst(RegExp(r'/+$'), '');
    final url = '$base/api/hubs/advertisements';
    final options = HttpConnectionOptions(
        accessTokenFactory: () async => await api.getValidAccessToken() ?? '');
    final connection = HubConnectionBuilder()
        .withUrl(url, options: options)
        .withAutomaticReconnect(
            retryDelays: <int>[2000, 5000, 10000, 20000]).build();
    connection.on('ImpressionRecorded', (arguments) {
      if (arguments == null || arguments.isEmpty || arguments.first is! Map)
        return;
      final data = Map<String, dynamic>.from(arguments.first as Map);
      onImpression(
        data['campaignId'].toString(),
        (data['photoViews'] as num?)?.toInt() ?? 0,
        (data['videoViews'] as num?)?.toInt() ?? 0,
      );
    });
    connection.onreconnected(({connectionId}) async {
      await _joinGroups(connection);
    });
    _connection = connection;
    await connection.start();
    await _joinGroups(connection);
  }

  Future<void> _joinGroups(HubConnection connection) async {
    if (mode == 'admin') {
      await connection.invoke('JoinAdmins');
    } else {
      final id = _joinedCampaignId;
      if (id != null)
        await connection.invoke('JoinCampaign', args: <Object>[id]);
    }
  }

  Future<void> joinCampaign(String id) async {
    _joinedCampaignId = id;
    final connection = _connection;
    if (connection?.state == HubConnectionState.Connected) {
      await connection!.invoke('JoinCampaign', args: <Object>[id]);
    }
  }

  Future<void> leaveCampaign() async {
    final id = _joinedCampaignId;
    _joinedCampaignId = null;
    final connection = _connection;
    if (id != null && connection?.state == HubConnectionState.Connected) {
      await connection!.invoke('LeaveCampaign', args: <Object>[id]);
    }
  }

  Future<void> dispose() async {
    if (mode == 'campaign') await leaveCampaign();
    final connection = _connection;
    _connection = null;
    if (connection != null) await connection.stop();
  }
}
