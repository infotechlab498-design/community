class NotificationOverview {
  final int total;
  final int draft;
  final int scheduled;
  final int published;
  final int paused;
  final int failedDeliveries;

  const NotificationOverview({
    required this.total,
    required this.draft,
    required this.scheduled,
    required this.published,
    required this.paused,
    required this.failedDeliveries,
  });

  factory NotificationOverview.fromJson(Map<String, dynamic> json) =>
      NotificationOverview(
        total: json['total'] as int? ?? 0,
        draft: json['draft'] as int? ?? 0,
        scheduled: json['scheduled'] as int? ?? 0,
        published: json['published'] as int? ?? 0,
        paused: json['paused'] as int? ?? 0,
        failedDeliveries: json['failedDeliveries'] as int? ?? 0,
      );
}

class NotificationTemplateItem {
  final int id;
  final String templateKey;
  final String templateName;
  final String category;
  final String defaultTitle;
  final String defaultMessage;
  final String? defaultFullDescription;
  final String? defaultActionLabel;
  final String? defaultDeepLink;

  const NotificationTemplateItem({
    required this.id,
    required this.templateKey,
    required this.templateName,
    required this.category,
    required this.defaultTitle,
    required this.defaultMessage,
    this.defaultFullDescription,
    this.defaultActionLabel,
    this.defaultDeepLink,
  });

  factory NotificationTemplateItem.fromJson(Map<String, dynamic> json) =>
      NotificationTemplateItem(
        id: json['id'] as int,
        templateKey: json['templateKey'] as String? ?? '',
        templateName: json['templateName'] as String? ?? '',
        category: json['category'] as String? ?? '',
        defaultTitle: json['defaultTitle'] as String? ?? '',
        defaultMessage: json['defaultMessage'] as String? ?? '',
        defaultFullDescription: json['defaultFullDescription'] as String?,
        defaultActionLabel: json['defaultActionLabel'] as String?,
        defaultDeepLink: json['defaultDeepLink'] as String?,
      );
}

class NotificationAudience {
  final String mode;
  final List<String> blockIds;

  const NotificationAudience({
    this.mode = 'AllDevices',
    this.blockIds = const [],
  });

  factory NotificationAudience.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const NotificationAudience();
    final blocks = json['blockIds'];
    return NotificationAudience(
      mode: json['mode'] as String? ?? 'AllDevices',
      blockIds: blocks is List
          ? blocks.map((e) => e.toString()).toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode,
        'blockIds': blockIds,
      };
}

class NotificationRecurrence {
  final String? timeOfDay;
  final List<int> weekdays;
  final List<String> selectedDates;
  final int? maxDeliveries;
  final int? deliveriesPerWeek;
  final int? minIntervalDays;

  const NotificationRecurrence({
    this.timeOfDay,
    this.weekdays = const [],
    this.selectedDates = const [],
    this.maxDeliveries,
    this.deliveriesPerWeek,
    this.minIntervalDays,
  });

  factory NotificationRecurrence.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const NotificationRecurrence();
    final days = json['weekdays'];
    final dates = json['selectedDates'];
    return NotificationRecurrence(
      timeOfDay: json['timeOfDay'] as String?,
      weekdays: days is List
          ? days.map((e) => int.tryParse(e.toString()) ?? 0).toList()
          : const [],
      selectedDates: dates is List
          ? dates.map((e) => e.toString()).toList()
          : const [],
      maxDeliveries: json['maxDeliveries'] as int?,
      deliveriesPerWeek: json['deliveriesPerWeek'] as int?,
      minIntervalDays: json['minIntervalDays'] as int?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (timeOfDay != null) 'timeOfDay': timeOfDay,
        'weekdays': weekdays,
        'selectedDates': selectedDates,
        if (maxDeliveries != null) 'maxDeliveries': maxDeliveries,
        if (deliveriesPerWeek != null) 'deliveriesPerWeek': deliveriesPerWeek,
        if (minIntervalDays != null) 'minIntervalDays': minIntervalDays,
      };
}

class NotificationCampaign {
  final int id;
  final String title;
  final String message;
  final String? fullDescription;
  final String category;
  final int? templateId;
  final String? templateName;
  final String? imageUrl;
  final String? actionLabel;
  final String? deepLink;
  final String? relatedEntityType;
  final String? relatedEntityId;
  final String status;
  final String scheduleType;
  final DateTime? startDateTimeUtc;
  final DateTime? endDateTimeUtc;
  final String timezone;
  final NotificationRecurrence recurrence;
  final NotificationAudience audience;
  final int createdByAdminId;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  final DateTime? publishedAtUtc;
  final String? lastError;
  final int intendedRecipients;
  final int deliveryQueued;
  final int deliverySentToProvider;
  final int deliveryFailed;
  final int deliverySkippedNoProvider;
  final int readCount;
  final int unreadCount;

  const NotificationCampaign({
    required this.id,
    required this.title,
    required this.message,
    this.fullDescription,
    required this.category,
    this.templateId,
    this.templateName,
    this.imageUrl,
    this.actionLabel,
    this.deepLink,
    this.relatedEntityType,
    this.relatedEntityId,
    required this.status,
    required this.scheduleType,
    this.startDateTimeUtc,
    this.endDateTimeUtc,
    required this.timezone,
    required this.recurrence,
    required this.audience,
    required this.createdByAdminId,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    this.publishedAtUtc,
    this.lastError,
    this.intendedRecipients = 0,
    this.deliveryQueued = 0,
    this.deliverySentToProvider = 0,
    this.deliveryFailed = 0,
    this.deliverySkippedNoProvider = 0,
    this.readCount = 0,
    this.unreadCount = 0,
  });

  factory NotificationCampaign.fromJson(Map<String, dynamic> json) =>
      NotificationCampaign(
        id: json['id'] as int,
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? '',
        fullDescription: json['fullDescription'] as String?,
        category: json['category'] as String? ?? '',
        templateId: json['templateId'] as int?,
        templateName: json['templateName'] as String?,
        imageUrl: json['imageUrl'] as String?,
        actionLabel: json['actionLabel'] as String?,
        deepLink: json['deepLink'] as String?,
        relatedEntityType: json['relatedEntityType'] as String?,
        relatedEntityId: json['relatedEntityId'] as String?,
        status: json['status'] as String? ?? 'Draft',
        scheduleType: json['scheduleType'] as String? ?? 'Immediate',
        startDateTimeUtc: _parseDate(json['startDateTimeUtc']),
        endDateTimeUtc: _parseDate(json['endDateTimeUtc']),
        timezone: json['timezone'] as String? ?? 'Asia/Karachi',
        recurrence: NotificationRecurrence.fromJson(
          json['recurrence'] is Map
              ? Map<String, dynamic>.from(json['recurrence'] as Map)
              : null,
        ),
        audience: NotificationAudience.fromJson(
          json['audience'] is Map
              ? Map<String, dynamic>.from(json['audience'] as Map)
              : null,
        ),
        createdByAdminId: json['createdByAdminId'] as int? ?? 0,
        createdAtUtc: _parseDate(json['createdAtUtc']) ?? DateTime.now().toUtc(),
        updatedAtUtc: _parseDate(json['updatedAtUtc']) ?? DateTime.now().toUtc(),
        publishedAtUtc: _parseDate(json['publishedAtUtc']),
        lastError: json['lastError'] as String?,
        intendedRecipients: json['intendedRecipients'] as int? ?? 0,
        deliveryQueued: json['deliveryQueued'] as int? ?? 0,
        deliverySentToProvider: json['deliverySentToProvider'] as int? ?? 0,
        deliveryFailed: json['deliveryFailed'] as int? ?? 0,
        deliverySkippedNoProvider:
            json['deliverySkippedNoProvider'] as int? ?? 0,
        readCount: json['readCount'] as int? ?? 0,
        unreadCount: json['unreadCount'] as int? ?? 0,
      );

  Map<String, dynamic> toRequestJson() => {
        'title': title,
        'message': message,
        'fullDescription': fullDescription,
        'category': category,
        'templateId': templateId,
        'imageUrl': imageUrl,
        'actionLabel': actionLabel,
        'deepLink': deepLink,
        'relatedEntityType': relatedEntityType,
        'relatedEntityId': relatedEntityId,
        'scheduleType': scheduleType,
        'startDateTimeUtc': startDateTimeUtc?.toUtc().toIso8601String(),
        'endDateTimeUtc': endDateTimeUtc?.toUtc().toIso8601String(),
        'timezone': timezone,
        'recurrence': recurrence.toJson(),
        'audience': audience.toJson(),
      };

  NotificationCampaign copyWith({
    String? title,
    String? message,
    String? fullDescription,
    String? category,
    int? templateId,
    String? imageUrl,
    String? actionLabel,
    String? deepLink,
    String? scheduleType,
    DateTime? startDateTimeUtc,
    DateTime? endDateTimeUtc,
    String? timezone,
    NotificationRecurrence? recurrence,
    NotificationAudience? audience,
  }) {
    return NotificationCampaign(
      id: id,
      title: title ?? this.title,
      message: message ?? this.message,
      fullDescription: fullDescription ?? this.fullDescription,
      category: category ?? this.category,
      templateId: templateId ?? this.templateId,
      templateName: templateName,
      imageUrl: imageUrl ?? this.imageUrl,
      actionLabel: actionLabel ?? this.actionLabel,
      deepLink: deepLink ?? this.deepLink,
      relatedEntityType: relatedEntityType,
      relatedEntityId: relatedEntityId,
      status: status,
      scheduleType: scheduleType ?? this.scheduleType,
      startDateTimeUtc: startDateTimeUtc ?? this.startDateTimeUtc,
      endDateTimeUtc: endDateTimeUtc ?? this.endDateTimeUtc,
      timezone: timezone ?? this.timezone,
      recurrence: recurrence ?? this.recurrence,
      audience: audience ?? this.audience,
      createdByAdminId: createdByAdminId,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
      publishedAtUtc: publishedAtUtc,
      lastError: lastError,
      intendedRecipients: intendedRecipients,
      deliveryQueued: deliveryQueued,
      deliverySentToProvider: deliverySentToProvider,
      deliveryFailed: deliveryFailed,
      deliverySkippedNoProvider: deliverySkippedNoProvider,
      readCount: readCount,
      unreadCount: unreadCount,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toUtc();
  }
}

class DeviceInboxItem {
  final int id;
  final int campaignId;
  final String title;
  final String message;
  final String? fullDescription;
  final String category;
  final String? imageUrl;
  final String? deepLink;
  final String? actionLabel;
  final bool isRead;
  final DateTime createdAtUtc;

  const DeviceInboxItem({
    required this.id,
    required this.campaignId,
    required this.title,
    required this.message,
    this.fullDescription,
    required this.category,
    this.imageUrl,
    this.deepLink,
    this.actionLabel,
    required this.isRead,
    required this.createdAtUtc,
  });

  factory DeviceInboxItem.fromJson(Map<String, dynamic> json) => DeviceInboxItem(
        id: json['id'] as int,
        campaignId: json['campaignId'] as int? ?? 0,
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? '',
        fullDescription: json['fullDescription'] as String?,
        category: json['category'] as String? ?? '',
        imageUrl: json['imageUrl'] as String?,
        deepLink: json['deepLink'] as String?,
        actionLabel: json['actionLabel'] as String?,
        isRead: json['isRead'] as bool? ?? false,
        createdAtUtc:
            DateTime.tryParse(json['createdAtUtc']?.toString() ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
      );
}

class NotificationDeliveryRow {
  final int id;
  final String deviceId;
  final String deliveryStatus;
  final int attemptCount;
  final String? failureReason;

  const NotificationDeliveryRow({
    required this.id,
    required this.deviceId,
    required this.deliveryStatus,
    required this.attemptCount,
    this.failureReason,
  });

  factory NotificationDeliveryRow.fromJson(Map<String, dynamic> json) =>
      NotificationDeliveryRow(
        id: json['id'] as int,
        deviceId: json['deviceId'] as String? ?? '',
        deliveryStatus: json['deliveryStatus'] as String? ?? '',
        attemptCount: json['attemptCount'] as int? ?? 0,
        failureReason: json['failureReason'] as String?,
      );
}
