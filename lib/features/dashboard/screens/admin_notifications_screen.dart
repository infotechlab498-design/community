import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/notification_models.dart';
import '../../../data/repositories/admin_notifications_repository.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../admin_common.dart';
import 'admin_notification_detail_screen.dart';
import 'admin_notification_editor_screen.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final _repo = AdminNotificationsRepository();
  final _search = TextEditingController();
  NotificationOverview? _overview;
  List<NotificationCampaign> _items = const [];
  bool _loading = true;
  String? _error;
  String? _statusFilter;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final overview = await _repo.fetchOverview();
      final items = await _repo.fetchCampaigns(
        status: _statusFilter,
        search: _search.text.trim().isEmpty ? null : _search.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _items = items;
        _loading = false;
      });
    } on SessionExpiredException catch (e) {
      if (!mounted) return;
      handleAdminError(context, e);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _openEditor([NotificationCampaign? existing]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminNotificationEditorScreen(existing: existing),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _openDetail(NotificationCampaign item) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminNotificationDetailScreen(campaignId: item.id),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _runAction(
    String label,
    Future<void> Function() action,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showAdminSuccess(context, label);
      await _load();
    } catch (e) {
      if (mounted) handleAdminError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBackground,
      appBar: buildAdminAppBar('Notification Center', onRefresh: _loading ? null : _load),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: adminPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_alert_outlined),
        label: const Text('Create notification'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _overview == null) return const LoadingStateView();
    if (_error != null && _overview == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [ErrorStateView(message: _error!, onRetry: _load)],
      );
    }

    final overview = _overview!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          const AdminHeaderCard(
            icon: Icons.notifications_active_outlined,
            title: 'Notification Center',
            subtitle:
                'Create, schedule, and publish community notifications without changing app code.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _statChip('Total', overview.total, null),
              _statChip('Draft', overview.draft, 'Draft'),
              _statChip('Scheduled', overview.scheduled, 'Scheduled'),
              _statChip('Published', overview.published, 'Published'),
              _statChip('Paused', overview.paused, 'Paused'),
              _statChip('Failed deliveries', overview.failedDeliveries, null),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: 'Search title, message, category',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                onPressed: _load,
              ),
            ),
            onSubmitted: (_) => _load(),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 8),
          if (_items.isEmpty)
            const EmptyStateView(
              title: 'No notifications yet',
              message: 'Create your first campaign with the button below.',
            )
          else
            ..._items.map(_campaignCard),
        ],
      ),
    );
  }

  Widget _statChip(String label, int value, String? filter) {
    final selected = _statusFilter == filter;
    return FilterChip(
      label: Text('$label · $value'),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _statusFilter = selected ? null : filter;
        });
        _load();
      },
    );
  }

  Widget _campaignCard(NotificationCampaign item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                _StatusBadge(item.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${item.category} · ${item.scheduleType} · ${item.templateName ?? 'Custom'}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Text(
              item.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              children: [
                TextButton(onPressed: () => _openDetail(item), child: const Text('View')),
                if (item.status == 'Draft' ||
                    item.status == 'Scheduled' ||
                    item.status == 'Paused')
                  TextButton(
                    onPressed: () => _openEditor(item),
                    child: const Text('Edit'),
                  ),
                TextButton(
                  onPressed: () => _runAction(
                    'Duplicated.',
                    () async {
                      await _repo.duplicate(item.id);
                    },
                  ),
                  child: const Text('Duplicate'),
                ),
                if (item.status == 'Draft' || item.status == 'Scheduled')
                  TextButton(
                    onPressed: () => _confirmPublish(item),
                    child: const Text('Publish'),
                  ),
                if (item.status == 'Draft' && item.scheduleType != 'Immediate')
                  TextButton(
                    onPressed: () => _runAction(
                      'Scheduled.',
                      () async {
                        await _repo.schedule(item.id);
                      },
                    ),
                    child: const Text('Schedule'),
                  ),
                if (item.status == 'Scheduled' || item.status == 'Published')
                  TextButton(
                    onPressed: () => _runAction(
                      'Paused.',
                      () async {
                        await _repo.pause(item.id);
                      },
                    ),
                    child: const Text('Pause'),
                  ),
                if (item.status == 'Paused')
                  TextButton(
                    onPressed: () => _runAction(
                      'Resumed.',
                      () async {
                        await _repo.resume(item.id);
                      },
                    ),
                    child: const Text('Resume'),
                  ),
                if (item.status != 'Cancelled' && item.status != 'Completed')
                  TextButton(
                    onPressed: () => _runAction(
                      'Cancelled.',
                      () async {
                        await _repo.cancel(item.id);
                      },
                    ),
                    child: const Text('Cancel'),
                  ),
                if (item.status == 'Draft')
                  TextButton(
                    onPressed: () async {
                      if (!await confirmAdminDelete(context, item.title)) return;
                      await _runAction('Deleted.', () => _repo.deleteDraft(item.id));
                    },
                    child: Text('Delete', style: TextStyle(color: Colors.red.shade700)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmPublish(NotificationCampaign item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Publish now?'),
        content: Text(
          'This will start delivery for "${item.title}". '
          'In-app inbox items are created for registered devices. '
          'Push requires Firebase credentials on the server.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Publish now'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _runAction('Published.', () async {
      await _repo.publish(item.id);
    });
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge(this.status);

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Draft' => Colors.blueGrey,
      'Scheduled' => Colors.indigo,
      'Published' || 'Publishing' => Colors.green.shade700,
      'Paused' => Colors.orange.shade800,
      'Cancelled' => Colors.red.shade700,
      'Failed' => Colors.red,
      'Completed' => Colors.teal,
      _ => Colors.grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11),
      ),
    );
  }
}
