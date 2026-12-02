import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../data/models/notification_models.dart';
import '../../data/repositories/device_notifications_repository.dart';
import '../../features/main_shell/shell_navigation.dart';
import '../../shared/widgets/async_state_views.dart';
import '../../shared/widgets/header_top_app_bar.dart';

class NotificationInboxScreen extends StatefulWidget {
  final bool showBackButton;

  const NotificationInboxScreen({super.key, this.showBackButton = true});

  @override
  State<NotificationInboxScreen> createState() =>
      _NotificationInboxScreenState();
}

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  final _repo = DeviceNotificationsRepository();
  List<DeviceInboxItem> _items = const [];
  bool _loading = true;
  String? _error;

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
      final items = await _repo.fetchInbox();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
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
        _error = 'Unable to load notifications.';
      });
    }
  }

  Future<void> _markAll() async {
    try {
      await _repo.markAllRead();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : 'Failed.')),
      );
    }
  }

  Future<void> _openItem(DeviceInboxItem item) async {
    try {
      if (!item.isRead) await _repo.markRead(item.id);
    } catch (_) {}
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(item.category,
                  style: const TextStyle(
                      color: AppColors.primaryPurple,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(item.title,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                _formatWhen(item.createdAtUtc),
                style: const TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              Text(
                item.fullDescription?.isNotEmpty == true
                    ? item.fullDescription!
                    : item.message,
                style: const TextStyle(height: 1.45, fontSize: 15),
              ),
              if (item.deepLink != null && item.deepLink!.isNotEmpty) ...[
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _navigateDeepLink(item.deepLink!);
                  },
                  child: Text(item.actionLabel ?? 'Open'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    _load();
  }

  void _navigateDeepLink(String deepLink) {
    final prefix = deepLink.split(RegExp(r'[:/?]')).first.toLowerCase();
    switch (prefix) {
      case 'water_supply':
        ShellNavigation.instance.setIndex(2);
        break;
      case 'water_timing':
        ShellNavigation.instance.setIndex(1);
        break;
      case 'shuttle':
        ShellNavigation.instance.setIndex(3);
        break;
      case 'home':
        ShellNavigation.instance.setIndex(0);
        break;
      default:
        // Stay on inbox / official updates.
        break;
    }
    if (widget.showBackButton) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  String _formatWhen(DateTime utc) {
    final local = utc.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  IconData _iconFor(String category) {
    final c = category.toLowerCase();
    if (c.contains('water') || c.contains('utilit')) return Icons.water_drop;
    if (c.contains('maint')) return Icons.build_circle_outlined;
    if (c.contains('sales') || c.contains('product')) return Icons.local_offer_outlined;
    if (c.contains('safety')) return Icons.shield_outlined;
    return Icons.campaign_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceLight,
      appBar: buildHeaderTopAppBar(context, showBackButton: widget.showBackButton),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Notifications',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _items.any((e) => !e.isRead) ? _markAll : null,
                  child: const Text('Mark all read'),
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingStateView();
    if (_error != null) {
      return ErrorStateView(message: _error!, onRetry: _load);
    }
    if (_items.isEmpty) {
      return const EmptyStateView(
        title: 'No notifications yet',
        message: 'Community announcements from admins will appear here.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = _items[index];
          return Material(
            color: item.isRead ? Colors.white : const Color(0xFFF5F3FF),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openItem(item),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.primaryPurple.withValues(alpha: 0.12),
                      child: Icon(_iconFor(item.category),
                          color: AppColors.primaryPurple, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontWeight: item.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (!item.isRead)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryPurple,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${item.category} · ${_formatWhen(item.createdAtUtc)}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
