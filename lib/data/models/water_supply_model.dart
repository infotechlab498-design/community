enum WaterSupplyStatus { opens, closed, available }

/// Calendar-cell activation for the currently selected block.
enum WaterDayActivationStatus { open, closed }

class WaterSupplySociety {
  final String id;
  final String name;

  const WaterSupplySociety({required this.id, required this.name});

  factory WaterSupplySociety.fromJson(Map<String, dynamic> json) =>
      WaterSupplySociety(
        id: json['id'] as String,
        name: json['name'] as String,
      );
}

class WaterBlock {
  final String id;
  final String name;
  final String societyId;
  final String letter;

  /// Oleander A–E; Lilly A/B/C/E (no D). Schedules are society-scoped separately.
  static const oleanderLetters = ['A', 'B', 'C', 'D', 'E'];
  static const lillyLetters = ['A', 'B', 'C', 'E'];

  const WaterBlock({
    required this.id,
    required this.name,
    this.societyId = '',
    this.letter = '',
  });

  /// Letter shown on chips; falls back to last segment of composite id.
  String get chipLabel {
    if (letter.isNotEmpty) return letter;
    final parts = id.split('-');
    return parts.isNotEmpty ? parts.last : id;
  }

  factory WaterBlock.fromJson(Map<String, dynamic> json) => WaterBlock(
        id: json['id'] as String,
        name: json['name'] as String? ?? json['id'] as String,
        societyId: json['societyId'] as String? ?? '',
        letter: json['letter'] as String? ?? '',
      );

  static List<String> lettersForSociety(String societyId) {
    final sid = societyId.trim().toLowerCase();
    return sid == 'oleander' ? oleanderLetters : lillyLetters;
  }

  /// Canonical chips for a society (Oleander includes D; Lilly hides D).
  static List<WaterBlock> canonicalForSociety(String societyId) {
    final sid = societyId.trim().toLowerCase();
    final isOleander = sid == 'oleander';
    final name = isOleander ? 'Oleander' : 'Lilly';
    final prefix = isOleander ? 'OLE' : 'LIL';
    return [
      for (final letter in lettersForSociety(sid))
        WaterBlock(
          id: '$prefix-$letter',
          name: '$name Block $letter',
          societyId: isOleander ? 'oleander' : 'lilly',
          letter: letter,
        ),
    ];
  }

  /// Prefer API metadata, keep the society letter set complete and ordered.
  static List<WaterBlock> ensureComplete(
    String societyId,
    Iterable<WaterBlock> source,
  ) {
    final letters = lettersForSociety(societyId);
    final byLetter = <String, WaterBlock>{};
    for (final block in source) {
      final letter = block.chipLabel.toUpperCase();
      if (!letters.contains(letter)) continue; // e.g. hide Lilly D
      byLetter[letter] = WaterBlock(
        id: WaterSupplyMonth.compositeBlockId(societyId, block.id),
        name: block.name.isNotEmpty
            ? block.name
            : canonicalForSociety(societyId)
                .firstWhere((b) => b.letter == letter)
                .name,
        societyId: societyId.trim().toLowerCase(),
        letter: letter,
      );
    }
    return [
      for (final letter in letters)
        byLetter[letter] ??
            canonicalForSociety(societyId).firstWhere((b) => b.letter == letter),
    ];
  }
}

/// One published calendar date and which blocks receive supply that day.
class WaterSupplyDayRecord {
  final DateTime date;
  final Set<String> activeBlockIds;

  const WaterSupplyDayRecord({
    required this.date,
    required this.activeBlockIds,
  });

  bool isBlockActive(String blockId) => activeBlockIds.contains(blockId);

  WaterDayActivationStatus statusFor(String blockId) {
    return isBlockActive(blockId)
        ? WaterDayActivationStatus.open
        : WaterDayActivationStatus.closed;
  }
}

class WaterDayInfo {
  final DateTime date;
  final WaterDayActivationStatus activationStatus;
  final bool isToday;
  final bool isSelected;

  const WaterDayInfo({
    required this.date,
    required this.activationStatus,
    required this.isToday,
    required this.isSelected,
  });

  bool get isOpen => activationStatus == WaterDayActivationStatus.open;

  String get accessibilityLabel {
    final month = waterMonthName(date.month);
    final status = isOpen
        ? 'Water supply available'
        : 'Water supply unavailable';
    final today = isToday ? ', today' : '';
    return '$month ${date.day}, ${date.year}$today. $status';
  }
}

class WaterMonthSchedule {
  final WaterBlock block;
  final DateTime month;
  final Set<int> openDays;
  final DateTime? selectedDate;

  const WaterMonthSchedule({
    required this.block,
    required this.month,
    required this.openDays,
    this.selectedDate,
  });

  int get openDayCount => openDays.length;

  bool isOpen(int day) => openDays.contains(day);

  WaterDayActivationStatus activationStatusFor(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.year != month.year || normalized.month != month.month) {
      return WaterDayActivationStatus.closed;
    }
    return isOpen(normalized.day)
        ? WaterDayActivationStatus.open
        : WaterDayActivationStatus.closed;
  }

  String get monthLabel => '${waterMonthName(month.month)} ${month.year}';

  static String formatFullDate(DateTime date) {
    return '${waterMonthName(date.month)} ${date.day}, ${date.year}';
  }

  WaterSupplyStatus get badgeStatus {
    if (selectedDate == null) return WaterSupplyStatus.available;
    return activationStatusFor(selectedDate!) == WaterDayActivationStatus.open
        ? WaterSupplyStatus.opens
        : WaterSupplyStatus.closed;
  }

  String get badgeTitle {
    switch (badgeStatus) {
      case WaterSupplyStatus.opens:
        return 'Supply Opens';
      case WaterSupplyStatus.closed:
        return 'Supply Closed';
      case WaterSupplyStatus.available:
        return 'Supply Opens';
    }
  }

  String get badgeSubtitle {
    switch (badgeStatus) {
      case WaterSupplyStatus.closed:
        return 'Not this date';
      case WaterSupplyStatus.opens:
      case WaterSupplyStatus.available:
        return 'On Selected Days';
    }
  }
}

DateTime waterDateKey(DateTime date) =>
    DateTime(date.year, date.month, date.day);

String waterMonthName(int month) {
  const names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return names[month - 1];
}

/// Maps composite block ids (OLE-A / LIL-A) or legacy letters to a society id.
String? societyIdFromBlockId(String? blockId) {
  if (blockId == null || blockId.isEmpty) return null;
  final upper = blockId.trim().toUpperCase();
  if (upper.startsWith('OLE-')) return 'oleander';
  if (upper.startsWith('LIL-')) return 'lilly';
  if (RegExp(r'^[A-E]$').hasMatch(upper)) return 'lilly';
  return null;
}

/// Migrates legacy single-letter block ids to Lilly composites.
String? migrateLegacyBlockId(String? blockId) {
  if (blockId == null || blockId.isEmpty) return null;
  final trimmed = blockId.trim();
  final upper = trimmed.toUpperCase();
  if (RegExp(r'^[A-E]$').hasMatch(upper)) return 'LIL-$upper';
  if (upper.startsWith('OLE-') || upper.startsWith('LIL-')) {
    return upper;
  }
  return trimmed;
}

/// A month returned by `GET /api/water-supply/month` (or the admin draft).
class WaterSupplyMonth {
  final String societyId;
  final String societyName;
  final int year;
  final int month;
  final bool isPublished;
  final List<WaterBlock> blocks;

  /// Date (midnight, local) → block ids that receive supply that day.
  final Map<DateTime, Set<String>> activeBlocks;

  const WaterSupplyMonth({
    this.societyId = '',
    this.societyName = '',
    required this.year,
    required this.month,
    required this.isPublished,
    required this.blocks,
    required this.activeBlocks,
  });

  factory WaterSupplyMonth.fromJson(Map<String, dynamic> json) {
    final blocks = (json['blocks'] as List? ?? const [])
        .map((e) => WaterBlock.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final active = <DateTime, Set<String>>{};
    for (final raw in json['days'] as List? ?? const []) {
      final day = Map<String, dynamic>.from(raw as Map);
      final date = DateTime.parse(day['date'] as String);
      active[waterDateKey(date)] =
          (day['activeBlockIds'] as List? ?? const []).cast<String>().toSet();
    }
    return WaterSupplyMonth(
      societyId: json['societyId'] as String? ?? '',
      societyName: json['societyName'] as String? ?? '',
      year: json['year'] as int,
      month: json['month'] as int,
      isPublished: json['isPublished'] as bool? ?? false,
      blocks: blocks,
      activeBlocks: active,
    );
  }

  int get daysInMonth => DateTime(year, month + 1, 0).day;

  Set<String> activeBlocksOn(DateTime date) =>
      activeBlocks[waterDateKey(date)] ?? const {};

  WaterMonthSchedule scheduleFor(WaterBlock block, {DateTime? selectedDate}) {
    final open = <int>{};
    for (var day = 1; day <= daysInMonth; day++) {
      if (activeBlocksOn(DateTime(year, month, day)).contains(block.id)) {
        open.add(day);
      }
    }
    return WaterMonthSchedule(
      block: block,
      month: DateTime(year, month),
      openDays: open,
      selectedDate: selectedDate == null ? null : waterDateKey(selectedDate),
    );
  }

  /// Maps any letter / composite id onto this month's society composites.
  static String compositeBlockId(String societyId, String blockId) {
    final migrated = migrateLegacyBlockId(blockId) ?? blockId.trim();
    final letter = migrated.contains('-')
        ? migrated.split('-').last.toUpperCase()
        : migrated.toUpperCase();
    final sid = societyId.trim().toLowerCase();
    final prefix = sid == 'oleander' ? 'OLE' : 'LIL';
    return '$prefix-$letter';
  }

  /// Request body for `PUT /api/admin/water-supply`; every date is included.
  /// Days with no blocks send an empty list (no default block assignment).
  Map<String, dynamic> toSaveRequestJson() => {
        'societyId': societyId,
        'year': year,
        'month': month,
        'days': [
          for (var day = 1; day <= daysInMonth; day++)
            {
              'date': '$year-${month.toString().padLeft(2, '0')}-'
                  '${day.toString().padLeft(2, '0')}',
              'activeBlockIds': () {
                final ids = activeBlocksOn(DateTime(year, month, day))
                    .where((id) => id.trim().isNotEmpty)
                    .map((id) => compositeBlockId(societyId, id))
                    .toSet()
                    .toList()
                  ..sort();
                return ids;
              }(),
            },
        ],
      };
}
