import 'package:flutter/material.dart';

import '../../../data/models/notification_models.dart';
import '../../../data/models/water_supply_model.dart';
import '../../../data/repositories/admin_notifications_repository.dart';
import '../../../data/repositories/water_supply_repository.dart';
import '../admin_common.dart';

class AdminNotificationEditorScreen extends StatefulWidget {
  final NotificationCampaign? existing;

  const AdminNotificationEditorScreen({super.key, this.existing});

  @override
  State<AdminNotificationEditorScreen> createState() =>
      _AdminNotificationEditorScreenState();
}

class _AdminNotificationEditorScreenState
    extends State<AdminNotificationEditorScreen> {
  final _repo = AdminNotificationsRepository();
  final _waterRepo = WaterSupplyRepository();
  final _title = TextEditingController();
  final _message = TextEditingController();
  final _description = TextEditingController();
  final _action = TextEditingController();
  final _deepLink = TextEditingController();
  final _imageUrl = TextEditingController();

  int _step = 0;
  bool _loadingTemplates = true;
  bool _saving = false;
  List<NotificationTemplateItem> _templates = const [];
  List<WaterBlock> _availableBlocks = const [];
  NotificationTemplateItem? _selectedTemplate;
  String _category = 'General';
  String _scheduleType = 'Immediate';
  String _audienceMode = 'AllDevices';
  final Set<String> _blocks = {};
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  DateTime? _oneTimeLocal;
  DateTime? _endLocal;
  final Set<int> _weekdays = {1, 2, 3, 4, 5};
  int? _maxDeliveries;
  int _deliveriesPerWeek = 1;
  int _estimatedAudience = 0;
  int? _savedId;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final templates = await _repo.fetchTemplates();
      List<WaterBlock> blocks = const [];
      try {
        blocks = await _waterRepo.fetchBlocks();
      } catch (_) {
        // Water blocks are optional for drafting; audience chips stay empty.
      }
      final existing = widget.existing;
      if (existing != null) {
        _savedId = existing.id;
        _title.text = existing.title;
        _message.text = existing.message;
        _description.text = existing.fullDescription ?? '';
        _action.text = existing.actionLabel ?? '';
        _deepLink.text = existing.deepLink ?? '';
        _imageUrl.text = existing.imageUrl ?? '';
        _category = existing.category;
        _scheduleType = existing.scheduleType;
        _audienceMode = existing.audience.mode;
        for (final id in existing.audience.blockIds) {
          final migrated = migrateLegacyBlockId(id) ?? id;
          _blocks.add(migrated);
        }
        if (existing.recurrence.timeOfDay != null) {
          final parts = existing.recurrence.timeOfDay!.split(':');
          if (parts.length == 2) {
            _time = TimeOfDay(
              hour: int.tryParse(parts[0]) ?? 9,
              minute: int.tryParse(parts[1]) ?? 0,
            );
          }
        }
        _weekdays
          ..clear()
          ..addAll(existing.recurrence.weekdays);
        if (_weekdays.isEmpty) _weekdays.addAll({1, 2, 3, 4, 5});
        _maxDeliveries = existing.recurrence.maxDeliveries;
        _deliveriesPerWeek = existing.recurrence.deliveriesPerWeek ?? 1;
        _oneTimeLocal = existing.startDateTimeUtc?.toLocal();
        _endLocal = existing.endDateTimeUtc?.toLocal();
        for (final t in templates) {
          if (t.id == existing.templateId) {
            _selectedTemplate = t;
            break;
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _templates = templates;
        _availableBlocks = blocks;
        _loadingTemplates = false;
      });
      await _refreshAudience();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingTemplates = false);
      handleAdminError(context, e);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    _description.dispose();
    _action.dispose();
    _deepLink.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  NotificationAudience get _audience => NotificationAudience(
        mode: _audienceMode,
        blockIds: _blocks.toList(),
      );

  NotificationRecurrence get _recurrence => NotificationRecurrence(
        timeOfDay:
            '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
        weekdays: _weekdays.toList()..sort(),
        maxDeliveries: _maxDeliveries,
        deliveriesPerWeek: _deliveriesPerWeek,
      );

  NotificationCampaign _draft({int id = 0}) => NotificationCampaign(
        id: id,
        title: _title.text.trim(),
        message: _message.text.trim(),
        fullDescription: _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        category: _category,
        templateId: _selectedTemplate?.id,
        imageUrl: _imageUrl.text.trim().isEmpty ? null : _imageUrl.text.trim(),
        actionLabel: _action.text.trim().isEmpty ? null : _action.text.trim(),
        deepLink:
            _deepLink.text.trim().isEmpty ? null : _deepLink.text.trim(),
        status: 'Draft',
        scheduleType: _scheduleType,
        startDateTimeUtc: _oneTimeLocal?.toUtc(),
        endDateTimeUtc: _endLocal?.toUtc(),
        timezone: 'Asia/Karachi',
        recurrence: _recurrence,
        audience: _audience,
        createdByAdminId: 0,
        createdAtUtc: DateTime.now().toUtc(),
        updatedAtUtc: DateTime.now().toUtc(),
      );

  Future<void> _refreshAudience() async {
    try {
      final count = await _repo.audienceCount(_audience);
      if (!mounted) return;
      setState(() => _estimatedAudience = count);
    } catch (_) {}
  }

  Future<int?> _saveDraft() async {
    if (_title.text.trim().isEmpty || _message.text.trim().isEmpty) {
      showAdminSuccess(context, 'Title and message are required.'); // misuse - use snack
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and message are required.')),
      );
      return null;
    }
    if (_message.text.trim().length > 240) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message must be 240 characters or fewer.')),
      );
      return null;
    }
    setState(() => _saving = true);
    try {
      final draft = _draft(id: _savedId ?? 0);
      final result = _savedId == null
          ? await _repo.create(draft)
          : await _repo.update(_draft(id: _savedId!));
      _savedId = result.id;
      return result.id;
    } catch (e) {
      if (mounted) handleAdminError(context, e);
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publish() async {
    final id = await _saveDraft();
    if (id == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm publish'),
        content: Text(
          'Publish "${_title.text.trim()}" now?\n\n'
          'Audience: $_audienceMode'
          '${_audienceMode == 'Blocks' ? ' (${_blocks.join(', ')})' : ''}\n'
          'Estimated devices: $_estimatedAudience\n'
          'Delivery: in-app inbox'
          '${_scheduleType == 'Immediate' ? ' + immediate dispatch' : ''}.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Publish')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      if (_scheduleType == 'Immediate') {
        await _repo.publish(id);
        if (!mounted) return;
        showAdminSuccess(context, 'Notification published.');
      } else {
        await _repo.schedule(id);
        if (!mounted) return;
        showAdminSuccess(context, 'Notification scheduled.');
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) handleAdminError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminBackground,
      appBar: buildAdminAppBar(
        widget.existing == null ? 'Create notification' : 'Edit notification',
      ),
      body: _loadingTemplates
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: List.generate(5, (i) {
                      final labels = [
                        'Template',
                        'Content',
                        'Audience',
                        'Schedule',
                        'Preview',
                      ];
                      final active = i == _step;
                      return Expanded(
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor:
                                  active ? adminPrimary : Colors.grey.shade300,
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: active ? Colors.white : Colors.black54,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(labels[i], style: const TextStyle(fontSize: 10)),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
                const Divider(height: 24),
                Expanded(child: _stepBody()),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Row(
                      children: [
                        if (_step > 0)
                          OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => setState(() => _step -= 1),
                            child: const Text('Back'),
                          ),
                        const Spacer(),
                        if (_step < 4)
                          FilledButton(
                            onPressed: _saving
                                ? null
                                : () async {
                                    if (_step == 2) await _refreshAudience();
                                    setState(() => _step += 1);
                                  },
                            child: const Text('Next'),
                          )
                        else ...[
                          OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () async {
                                    final messenger = ScaffoldMessenger.of(context);
                                    final navigator = Navigator.of(context);
                                    final id = await _saveDraft();
                                    if (id == null || !mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: const Text('Draft saved.'),
                                          backgroundColor: Colors.green.shade700,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    navigator.pop(true);
                                  },
                            child: const Text('Save draft'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _saving ? null : _publish,
                            child: Text(_scheduleType == 'Immediate'
                                ? 'Publish now'
                                : 'Schedule'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stepBody() {
    return switch (_step) {
      0 => _templateStep(),
      1 => _contentStep(),
      2 => _audienceStep(),
      3 => _scheduleStep(),
      _ => _previewStep(),
    };
  }

  Widget _templateStep() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Select a template to prefill content. You can edit everything next.',
          style: TextStyle(height: 1.4),
        ),
        const SizedBox(height: 12),
        ..._templates.map((t) {
          final selected = _selectedTemplate?.id == t.id;
          return Card(
            color: selected ? adminPrimary.withValues(alpha: 0.08) : null,
            child: ListTile(
              title: Text(t.templateName),
              subtitle: Text('${t.category} · ${t.defaultTitle}'),
              trailing: selected ? const Icon(Icons.check_circle, color: adminPrimary) : null,
              onTap: () {
                setState(() {
                  _selectedTemplate = t;
                  _category = t.category;
                  _title.text = t.defaultTitle;
                  _message.text = t.defaultMessage;
                  _description.text = t.defaultFullDescription ?? '';
                  _action.text = t.defaultActionLabel ?? '';
                  _deepLink.text = t.defaultDeepLink ?? '';
                });
              },
            ),
          );
        }),
      ],
    );
  }

  Widget _contentStep() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _title,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Title', filled: true, fillColor: Colors.white),
        ),
        TextField(
          controller: _message,
          maxLength: 240,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Short message (push preview)',
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        TextField(
          controller: _description,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Full description (in-app detail)',
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          // ignore: deprecated_member_use
          value: _category,
          decoration: const InputDecoration(labelText: 'Category', filled: true, fillColor: Colors.white),
          items: const [
            'Utilities', 'Community', 'Sales', 'Products', 'Market',
            'Services', 'Maintenance', 'General', 'Custom',
          ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: (v) => setState(() => _category = v ?? _category),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _imageUrl,
          decoration: const InputDecoration(labelText: 'Image URL (optional)', filled: true, fillColor: Colors.white),
        ),
        TextField(
          controller: _action,
          decoration: const InputDecoration(labelText: 'Action button label', filled: true, fillColor: Colors.white),
        ),
        TextField(
          controller: _deepLink,
          decoration: const InputDecoration(
            labelText: 'Deep link (e.g. water_supply, official_updates)',
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        const Text('Mobile preview', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _PhonePreview(title: _title.text, message: _message.text, category: _category),
      ],
    );
  }

  Widget _audienceStep() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Who should receive this notification?'),
        const SizedBox(height: 12),
        RadioListTile<String>(
          title: const Text('All registered devices'),
          value: 'AllDevices',
          // ignore: deprecated_member_use
          groupValue: _audienceMode,
          // ignore: deprecated_member_use
          onChanged: (v) {
            setState(() => _audienceMode = v ?? 'AllDevices');
            _refreshAudience();
          },
        ),
        RadioListTile<String>(
          title: const Text('Selected sectors / blocks'),
          value: 'Blocks',
          // ignore: deprecated_member_use
          groupValue: _audienceMode,
          // ignore: deprecated_member_use
          onChanged: (v) {
            setState(() => _audienceMode = v ?? 'Blocks');
            _refreshAudience();
          },
        ),
        if (_audienceMode == 'Blocks')
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _availableBlocks.isEmpty
                ? [
                    Text(
                      'No water blocks loaded. Open Water Supply once or restart the API.',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ]
                : _availableBlocks.map((block) {
                    final selected = _blocks.contains(block.id);
                    return FilterChip(
                      label: Text(block.name),
                      tooltip: block.id,
                      selected: selected,
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _blocks.add(block.id);
                          } else {
                            _blocks.remove(block.id);
                          }
                        });
                        _refreshAudience();
                      },
                    );
                  }).toList(),
          ),
        const SizedBox(height: 16),
        Text(
          'Estimated recipients: $_estimatedAudience',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 6),
        Text(
          'Count is based on devices that registered with NeighborHub. '
          'Overlapping filters are de-duplicated by device.',
          style: TextStyle(color: Colors.grey.shade700, height: 1.35),
        ),
      ],
    );
  }

  Widget _scheduleStep() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          // ignore: deprecated_member_use
          value: _scheduleType,
          decoration: const InputDecoration(labelText: 'Schedule type', filled: true, fillColor: Colors.white),
          items: const [
            'Immediate',
            'OneTime',
            'Daily',
            'Weekly',
            'SelectedDates',
            'DateRange',
            'ControlledRandom',
          ].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
          onChanged: (v) => setState(() => _scheduleType = v ?? _scheduleType),
        ),
        const SizedBox(height: 12),
        if (_scheduleType != 'Immediate') ...[
          ListTile(
            title: Text('Delivery time: ${_time.format(context)}'),
            trailing: const Icon(Icons.schedule),
            onTap: () async {
              final picked = await showTimePicker(context: context, initialTime: _time);
              if (picked != null) setState(() => _time = picked);
            },
          ),
        ],
        if (_scheduleType == 'OneTime')
          ListTile(
            title: Text(_oneTimeLocal == null
                ? 'Pick date & time'
                : 'At ${_oneTimeLocal!.toLocal()}'),
            trailing: const Icon(Icons.event),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                initialDate: DateTime.now().add(const Duration(days: 1)),
              );
              if (date == null || !mounted) return;
              setState(() {
                _oneTimeLocal = DateTime(
                  date.year,
                  date.month,
                  date.day,
                  _time.hour,
                  _time.minute,
                );
              });
            },
          ),
        if (_scheduleType == 'Weekly' ||
            _scheduleType == 'DateRange' ||
            _scheduleType == 'ControlledRandom')
          Wrap(
            spacing: 6,
            children: [
              for (final entry in {
                0: 'Sun',
                1: 'Mon',
                2: 'Tue',
                3: 'Wed',
                4: 'Thu',
                5: 'Fri',
                6: 'Sat',
              }.entries)
                FilterChip(
                  label: Text(entry.value),
                  selected: _weekdays.contains(entry.key),
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _weekdays.add(entry.key);
                      } else {
                        _weekdays.remove(entry.key);
                      }
                    });
                  },
                ),
            ],
          ),
        if (_scheduleType == 'ControlledRandom') ...[
          const SizedBox(height: 8),
          Text('Deliveries per week: $_deliveriesPerWeek'),
          Slider(
            value: _deliveriesPerWeek.toDouble(),
            min: 1,
            max: 7,
            divisions: 6,
            label: '$_deliveriesPerWeek',
            onChanged: (v) => setState(() => _deliveriesPerWeek = v.round()),
          ),
          TextFormField(
            initialValue: _maxDeliveries?.toString() ?? '',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Max total deliveries',
              filled: true,
              fillColor: Colors.white,
            ),
            onChanged: (v) => _maxDeliveries = int.tryParse(v),
          ),
        ],
        if (_scheduleType == 'DateRange' || _scheduleType == 'ControlledRandom')
          ListTile(
            title: Text(_endLocal == null ? 'End date (optional)' : 'Ends ${_endLocal!.toLocal()}'),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 730)),
                initialDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (date == null) return;
              setState(() => _endLocal = DateTime(date.year, date.month, date.day, 23, 59));
            },
          ),
        const SizedBox(height: 8),
        Text(
          'Timezone: Asia/Karachi (Pakistan Standard Time). Stored as UTC on the server.',
          style: TextStyle(color: Colors.grey.shade700),
        ),
      ],
    );
  }

  Widget _previewStep() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _PhonePreview(title: _title.text, message: _message.text, category: _category),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('In-app detail preview', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(_title.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(_description.text.isEmpty ? _message.text : _description.text),
                const SizedBox(height: 12),
                Text('Category: $_category'),
                Text('Schedule: $_scheduleType'),
                Text('Audience: $_audienceMode${_blocks.isEmpty ? '' : ' (${_blocks.join(', ')})'}'),
                Text('Estimated devices: $_estimatedAudience'),
                const Text('Delivery method: In-app inbox (+ FCM when configured)'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PhonePreview extends StatelessWidget {
  final String title;
  final String message;
  final String category;

  const _PhonePreview({
    required this.title,
    required this.message,
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.notifications, size: 18, color: adminPrimary),
                  const SizedBox(width: 6),
                  Text('NeighborHub · $category',
                      style: const TextStyle(fontSize: 11, color: Colors.black54)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title.isEmpty ? 'Notification title' : title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                message.isEmpty ? 'Short message preview' : message,
                style: const TextStyle(fontSize: 13, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
