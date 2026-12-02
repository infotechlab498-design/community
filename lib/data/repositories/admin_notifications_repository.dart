import '../../core/network/api_client.dart';
import '../models/notification_models.dart';

class AdminNotificationsRepository {
  AdminNotificationsRepository({ApiClient? client})
      : _api = client ?? ApiClient();

  final ApiClient _api;

  Future<NotificationOverview> fetchOverview() async {
    final decoded =
        await _api.get('/api/admin/notifications/overview', auth: true);
    return NotificationOverview.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<List<NotificationCampaign>> fetchCampaigns({
    String? status,
    String? search,
  }) async {
    final params = <String, String>{};
    if (status != null && status.isNotEmpty) params['status'] = status;
    if (search != null && search.isNotEmpty) params['search'] = search;
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    final decoded =
        await _api.get('/api/admin/notifications$query', auth: true);
    if (decoded is! List) {
      throw const ApiException('Invalid notifications list.');
    }
    return decoded
        .map((e) =>
            NotificationCampaign.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<NotificationCampaign> fetchCampaign(int id) async {
    final decoded =
        await _api.get('/api/admin/notifications/$id', auth: true);
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<List<NotificationTemplateItem>> fetchTemplates() async {
    final decoded =
        await _api.get('/api/admin/notification-templates', auth: true);
    if (decoded is! List) {
      throw const ApiException('Invalid templates list.');
    }
    return decoded
        .map((e) => NotificationTemplateItem.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<NotificationCampaign> create(NotificationCampaign draft) async {
    final decoded = await _api.post(
      '/api/admin/notifications',
      auth: true,
      body: draft.toRequestJson(),
    );
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<NotificationCampaign> update(NotificationCampaign draft) async {
    final decoded = await _api.put(
      '/api/admin/notifications/${draft.id}',
      auth: true,
      body: draft.toRequestJson(),
    );
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<NotificationCampaign> duplicate(int id) async {
    final decoded = await _api.post(
      '/api/admin/notifications/$id/duplicate',
      auth: true,
    );
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<void> deleteDraft(int id) =>
      _api.delete('/api/admin/notifications/$id', auth: true);

  Future<NotificationCampaign> publish(int id) async {
    final decoded =
        await _api.post('/api/admin/notifications/$id/publish', auth: true);
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<NotificationCampaign> schedule(int id) async {
    final decoded =
        await _api.post('/api/admin/notifications/$id/schedule', auth: true);
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<NotificationCampaign> pause(int id) async {
    final decoded =
        await _api.post('/api/admin/notifications/$id/pause', auth: true);
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<NotificationCampaign> resume(int id) async {
    final decoded =
        await _api.post('/api/admin/notifications/$id/resume', auth: true);
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<NotificationCampaign> cancel(int id) async {
    final decoded =
        await _api.post('/api/admin/notifications/$id/cancel', auth: true);
    return NotificationCampaign.fromJson(
        Map<String, dynamic>.from(decoded as Map));
  }

  Future<int> audienceCount(NotificationAudience audience) async {
    final decoded = await _api.post(
      '/api/admin/notifications/audience-count',
      auth: true,
      body: {'audience': audience.toJson()},
    );
    return (decoded as Map)['estimatedRecipients'] as int? ?? 0;
  }

  Future<List<NotificationDeliveryRow>> fetchDeliveries(int id) async {
    final decoded =
        await _api.get('/api/admin/notifications/$id/deliveries', auth: true);
    if (decoded is! List) return const [];
    return decoded
        .map((e) => NotificationDeliveryRow.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<int> retryFailed(int id) async {
    final decoded = await _api.post(
      '/api/admin/notifications/$id/retry-failed',
      auth: true,
    );
    return (decoded as Map)['retried'] as int? ?? 0;
  }
}
