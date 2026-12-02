import 'package:flutter/material.dart';

import '../../../data/models/notification_models.dart';
import '../../../data/repositories/admin_notifications_repository.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../admin_common.dart';

class AdminNotificationDetailScreen extends StatefulWidget {
  final int campaignId;

  const AdminNotificationDetailScreen({super.key, required this.campaignId});

  @override
  State<AdminNotificationDetailScreen> createState() =>
      _AdminNotificationDetailScreenState();
}

class _AdminNotificationDetailScreenState
    extends State<AdminNotificationDetailScreen> {
  final _repo = AdminNotificationsRepository();
  NotificationCampaign? _campaign;
  List<NotificationDeliveryRow> _deliveries = const [];
  bool _loading = true;
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final campaign = await _repo.fetchCampaign(widget.campaignId);
      final deliveries = await _repo.fetchDeliveries(widget.campaignId);
      if (!mounted) return;
      setState(() {
        _campaign = campaign;
        _deliveries = deliveries;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: adminBackground,
        appBar: buildAdminAppBar(
          'Notification details',
          onRefresh: _loading ? null : _load,
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingStateView();
    if (_error != null) {
      return ErrorStateView(message: _error!, onRetry: _load);
    }
    final c = _campaign!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('${c.status} · ${c.scheduleType} · ${c.category}'),
                const SizedBox(height: 10),
                Text(c.message),
                if (c.fullDescription != null) ...[
                  const SizedBox(height: 8),
                  Text(c.fullDescription!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Delivery report',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _metric('Intended / queued rows', c.intendedRecipients),
            _metric('Queued', c.deliveryQueued),
            _metric('Provider accepted', c.deliverySentToProvider),
            _metric('Failed', c.deliveryFailed),
            _metric('Skipped (no FCM)', c.deliverySkippedNoProvider),
            _metric('Read (in-app)', c.readCount),
            _metric('Unread (in-app)', c.unreadCount),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Provider accepted means FCM accepted the request — not guaranteed device display. '
          'Skipped (no FCM) means inbox was still created without push credentials.',
          style: TextStyle(color: Colors.grey.shade700, height: 1.35),
        ),
        const SizedBox(height: 12),
        if (c.deliveryFailed > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              onPressed: () async {
                try {
                  final n = await _repo.retryFailed(c.id);
                  if (!mounted) return;
                  _changed = true;
                  showAdminSuccess(context, 'Retried $n failed deliveries.');
                  _load();
                } catch (e) {
                  if (mounted) handleAdminError(context, e);
                }
              },
              child: const Text('Retry failed deliveries'),
            ),
          ),
        const SizedBox(height: 16),
        const Text('Recent delivery attempts',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (_deliveries.isEmpty)
          const Text('No delivery rows yet.')
        else
          ..._deliveries.take(50).map(
                (d) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${d.deviceId} · ${d.deliveryStatus}'),
                  subtitle: Text(
                    d.failureReason ?? 'Attempts: ${d.attemptCount}',
                  ),
                ),
              ),
      ],
    );
  }

  Widget _metric(String label, int value) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value',
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
