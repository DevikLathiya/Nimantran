import 'dart:ui';

enum CardType {
  none,
  sajode,
  sarvo;

  String get label {
    switch (this) {
      case CardType.none:
        return 'None';
      case CardType.sajode:
        return 'Sajode';
      case CardType.sarvo:
        return 'Sarvo';
    }
  }

  static CardType fromString(String? value) {
    final v = (value ?? '').trim().toLowerCase();
    if (v == 'sajode' || v == 'sjode') return CardType.sajode;
    if (v == 'sarvo' || v == 'servo') return CardType.sarvo;
    return CardType.none;
  }
}

enum CardSlot {
  mainSajode,
  mainSarvo,
  card2Sajode,
  card2Sarvo;

  String get label {
    switch (this) {
      case CardSlot.mainSajode:
        return 'Main Card — Sajode';
      case CardSlot.mainSarvo:
        return 'Main Card — Sarvo';
      case CardSlot.card2Sajode:
        return 'Card 2 (Limited) — Sajode';
      case CardSlot.card2Sarvo:
        return 'Card 2 (Limited) — Sarvo';
    }
  }

  String get fileKey => name;

  static CardSlot? fromName(String? value) {
    for (final slot in CardSlot.values) {
      if (slot.name == value) return slot;
    }
    return null;
  }
}

/// Maps a dynamic `(groupId, optionId)` pair to a stable asset storage key.
/// Preserves legacy keys (`mainSajode`, `mainSarvo`, `card2Sajode`, `card2Sarvo`)
/// so existing Firestore records and cached phone files keep working seamlessly.
String cardAssetKey(String groupId, String optionId) {
  if (groupId == 'main' && optionId == 'sajode') return CardSlot.mainSajode.name;
  if (groupId == 'main' && optionId == 'sarvo') return CardSlot.mainSarvo.name;
  if (groupId == 'card2' && optionId == 'sajode') return CardSlot.card2Sajode.name;
  if (groupId == 'card2' && optionId == 'sarvo') return CardSlot.card2Sarvo.name;
  return '${groupId}__$optionId';
}

/// Palette options for dynamic card types.
const List<String> kCardAccentPalette = [
  'FF7D1935', // Royal Maroon
  'FFC48F2E', // Antique Gold
  'FF155EAB', // Classic Blue
  'FF217A3C', // Forest Green
  'FF6B21A8', // Deep Plum
  'FFB45309', // Burnt Amber
];

Color parseCardColor(String? hex, {Color fallback = const Color(0xFF7D1935)}) {
  if (hex == null || hex.isEmpty) return fallback;
  final clean = hex.replaceAll('#', '').trim();
  final normalized = clean.length == 6 ? 'FF$clean' : clean;
  final value = int.tryParse(normalized, radix: 16);
  return value != null ? Color(value) : fallback;
}

/// One selectable variant inside a [CardGroupConfig] (e.g., `Sajode`, `Sarvo`,
/// or `Kankotri Sarvo + Ganesh Notru Sajode`).
class CardOptionConfig {
  final String id;
  final String label;
  final String? shortLabel;
  final String colorHex;

  const CardOptionConfig({
    required this.id,
    required this.label,
    this.shortLabel,
    this.colorHex = 'FF7D1935',
  });

  String get displayShort =>
      (shortLabel != null && shortLabel!.trim().isNotEmpty)
          ? shortLabel!.trim()
          : label;

  Color get color => parseCardColor(colorHex);

  CardOptionConfig copyWith({
    String? id,
    String? label,
    String? shortLabel,
    String? colorHex,
  }) =>
      CardOptionConfig(
        id: id ?? this.id,
        label: label ?? this.label,
        shortLabel: shortLabel ?? this.shortLabel,
        colorHex: colorHex ?? this.colorHex,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        if (shortLabel != null) 'shortLabel': shortLabel,
        'colorHex': colorHex,
      };

  factory CardOptionConfig.fromJson(Map<String, dynamic> json) =>
      CardOptionConfig(
        id: (json['id'] as String?) ?? 'card',
        label: (json['label'] as String?) ?? 'Card',
        shortLabel: json['shortLabel'] as String?,
        colorHex: (json['colorHex'] as String?) ?? 'FF7D1935',
      );
}

/// One invitation card group (e.g. `Kankotri`, `Ganesh Notru`, `Engagement Card`).
/// When [options] has 1 item (`isSingleCard`), every guest receives it automatically
/// without showing a card-type selector.
class CardGroupConfig {
  final String id;
  final String name;
  final List<CardOptionConfig> options;

  const CardGroupConfig({
    required this.id,
    required this.name,
    required this.options,
  });

  bool get isSingleCard => options.length <= 1;

  CardOptionConfig? optionById(String? optionId) {
    if (optionId == null) return null;
    for (final opt in options) {
      if (opt.id == optionId) return opt;
    }
    return null;
  }

  CardGroupConfig copyWith({
    String? id,
    String? name,
    List<CardOptionConfig>? options,
  }) =>
      CardGroupConfig(
        id: id ?? this.id,
        name: name ?? this.name,
        options: options ?? this.options,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'options': options.map((o) => o.toJson()).toList(),
      };

  factory CardGroupConfig.fromJson(Map<String, dynamic> json) => CardGroupConfig(
        id: (json['id'] as String?) ?? 'main',
        name: (json['name'] as String?) ?? 'Card',
        options: ((json['options'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(CardOptionConfig.fromJson)
            .toList(),
      );
}

/// Ready-to-use presets shown when creating a new prasang.
enum PrasangPreset {
  general,
  engagement,
  marriageSeparate,
  marriageCombined;

  String get title {
    switch (this) {
      case PrasangPreset.general:
        return 'General Invitation';
      case PrasangPreset.engagement:
        return 'Engagement';
      case PrasangPreset.marriageSeparate:
        return 'Marriage (Separate Files)';
      case PrasangPreset.marriageCombined:
        return 'Marriage (Combined PDF)';
    }
  }

  String get subtitle {
    switch (this) {
      case PrasangPreset.general:
        return '1 card • no types needed';
      case PrasangPreset.engagement:
        return '1 card • Sajode, Sarvo';
      case PrasangPreset.marriageSeparate:
        return '2 cards • Kankotri + Ganesh Notru';
      case PrasangPreset.marriageCombined:
        return '1 card • 5 Kankotri + Ganesh Notru types';
    }
  }

  List<CardGroupConfig> buildGroups() {
    switch (this) {
      case PrasangPreset.general:
        return const [
          CardGroupConfig(
            id: 'invitation',
            name: 'Invitation Card',
            options: [
              CardOptionConfig(
                id: 'single',
                label: 'Card',
                colorHex: 'FF7D1935',
              ),
            ],
          ),
        ];
      case PrasangPreset.engagement:
        return const [
          CardGroupConfig(
            id: 'engagement',
            name: 'Engagement Card',
            options: [
              CardOptionConfig(
                id: 'sajode',
                label: 'Sajode',
                colorHex: 'FF7D1935',
              ),
              CardOptionConfig(
                id: 'sarvo',
                label: 'Sarvo',
                colorHex: 'FFC48F2E',
              ),
            ],
          ),
        ];
      case PrasangPreset.marriageSeparate:
        return const [
          CardGroupConfig(
            id: 'kankotri',
            name: 'Kankotri',
            options: [
              CardOptionConfig(
                id: 'sajode',
                label: 'Sajode',
                colorHex: 'FF7D1935',
              ),
              CardOptionConfig(
                id: 'sarvo',
                label: 'Sarvo',
                colorHex: 'FFC48F2E',
              ),
            ],
          ),
          CardGroupConfig(
            id: 'ganesh_notru',
            name: 'Ganesh Notru',
            options: [
              CardOptionConfig(
                id: 'sajode',
                label: 'Sajode',
                colorHex: 'FF7D1935',
              ),
              CardOptionConfig(
                id: 'sarvo',
                label: 'Sarvo',
                colorHex: 'FFC48F2E',
              ),
            ],
          ),
        ];
      case PrasangPreset.marriageCombined:
        return const [
          CardGroupConfig(
            id: 'kankotri',
            name: 'Kankotri',
            options: [
              CardOptionConfig(
                id: 'k_sarvo',
                label: 'Kankotri Sarvo',
                shortLabel: 'K Sarvo',
                colorHex: 'FFC48F2E',
              ),
              CardOptionConfig(
                id: 'k_sajode',
                label: 'Kankotri Sajode',
                shortLabel: 'K Sajode',
                colorHex: 'FF7D1935',
              ),
              CardOptionConfig(
                id: 'k_sarvo_gn_sarvo',
                label: 'Kankotri Sarvo + Ganesh Notru Sarvo',
                shortLabel: 'Sarvo + GN Sarvo',
                colorHex: 'FFB45309',
              ),
              CardOptionConfig(
                id: 'k_sarvo_gn_sajode',
                label: 'Kankotri Sarvo + Ganesh Notru Sajode',
                shortLabel: 'Sarvo + GN Sajode',
                colorHex: 'FF155EAB',
              ),
              CardOptionConfig(
                id: 'k_sajode_gn_sajode',
                label: 'Kankotri Sajode + Ganesh Notru Sajode',
                shortLabel: 'Sajode + GN Sajode',
                colorHex: 'FF6B21A8',
              ),
            ],
          ),
        ];
    }
  }
}

/// Default card groups used for legacy events that don't have `cardGroups` saved yet.
List<CardGroupConfig> legacyDefaultCardGroups() => const [
      CardGroupConfig(
        id: 'main',
        name: 'Main Card',
        options: [
          CardOptionConfig(id: 'sajode', label: 'Sajode', colorHex: 'FF7D1935'),
          CardOptionConfig(id: 'sarvo', label: 'Sarvo', colorHex: 'FFC48F2E'),
        ],
      ),
      CardGroupConfig(
        id: 'card2',
        name: 'Card 2 (Limited)',
        options: [
          CardOptionConfig(id: 'sajode', label: 'Sajode', colorHex: 'FF7D1935'),
          CardOptionConfig(id: 'sarvo', label: 'Sarvo', colorHex: 'FFC48F2E'),
        ],
      ),
    ];

enum MemberRole {
  admin,
  manager,
  sender;

  String get label {
    switch (this) {
      case MemberRole.admin:
        return 'Admin';
      case MemberRole.manager:
        return 'Manager';
      case MemberRole.sender:
        return 'Sender';
    }
  }

  bool get canEditGuests => this == MemberRole.admin || this == MemberRole.manager;
  bool get canManageCards => this == MemberRole.admin;
  bool get canManageTeam => this == MemberRole.admin;
  bool get canImportExport => this == MemberRole.admin || this == MemberRole.manager;

  static MemberRole fromString(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'admin':
        return MemberRole.admin;
      case 'manager':
        return MemberRole.manager;
      default:
        return MemberRole.sender;
    }
  }
}

class GuestCategories {
  static const List<String> presets = [
    'Gam Notar / Village',
    'Parivar',
    'Mosal / Mama Side',
    'Sasri / In-Laws',
    'Friends',
    'Neighbors',
    'Office / Business',
    'VIP',
    'Other',
  ];
}

class AppUser {
  final String id;
  final String name;
  final String email;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        name: json['name'] as String,
        email: (json['email'] as String?) ?? '',
      );
}

class CardAsset {
  final String slotKey;
  final CardSlot slot;
  final String? cloudinaryUrl;
  final String? driveUrl;
  final String? localPath;
  final String? fileName;
  final int version;

  const CardAsset({
    String? slotKey,
    this.slot = CardSlot.mainSajode,
    this.cloudinaryUrl,
    this.driveUrl,
    this.localPath,
    this.fileName,
    this.version = 1,
  }) : slotKey = slotKey ??
            (slot == CardSlot.mainSajode
                ? 'mainSajode'
                : slot == CardSlot.mainSarvo
                    ? 'mainSarvo'
                    : slot == CardSlot.card2Sajode
                        ? 'card2Sajode'
                        : 'card2Sarvo');

  String get fileKey => slotKey;

  bool get hasCloudSource =>
      (cloudinaryUrl != null && cloudinaryUrl!.trim().isNotEmpty) ||
      (driveUrl != null && driveUrl!.trim().isNotEmpty);

  bool get hasLocalFile => localPath != null && localPath!.trim().isNotEmpty;

  bool get isConfigured => hasLocalFile || hasCloudSource;

  CardAsset copyWith({
    String? slotKey,
    String? cloudinaryUrl,
    String? driveUrl,
    String? localPath,
    String? fileName,
    int? version,
    bool clearCloudinary = false,
    bool clearDrive = false,
    bool clearLocal = false,
  }) =>
      CardAsset(
        slotKey: slotKey ?? this.slotKey,
        slot: CardSlot.fromName(slotKey ?? this.slotKey) ?? slot,
        cloudinaryUrl:
            clearCloudinary ? null : (cloudinaryUrl ?? this.cloudinaryUrl),
        driveUrl: clearDrive ? null : (driveUrl ?? this.driveUrl),
        localPath: clearLocal ? null : (localPath ?? this.localPath),
        fileName: fileName ?? this.fileName,
        version: version ?? this.version,
      );

  Map<String, dynamic> toJson() => {
        'slot': slotKey,
        'cloudinaryUrl': cloudinaryUrl,
        'driveUrl': driveUrl,
        'localPath': localPath,
        'fileName': fileName,
        'version': version,
      };

  factory CardAsset.fromJson(Map<String, dynamic> json, {String? fallbackKey}) {
    final key = (json['slot'] as String?) ?? fallbackKey ?? CardSlot.mainSajode.name;
    return CardAsset(
      slotKey: key,
      slot: CardSlot.fromName(key) ?? CardSlot.mainSajode,
      cloudinaryUrl: json['cloudinaryUrl'] as String?,
      driveUrl: json['driveUrl'] as String?,
      localPath: json['localPath'] as String?,
      fileName: json['fileName'] as String?,
      version: (json['version'] as int?) ?? 1,
    );
  }
}

class EventMember {
  final String userId;
  final String name;
  final String email;
  final MemberRole role;
  final bool isActive;
  final DateTime joinedAt;
  final DateTime? deactivatedAt;

  const EventMember({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    this.isActive = true,
    required this.joinedAt,
    this.deactivatedAt,
  });

  EventMember copyWith({
    String? name,
    MemberRole? role,
    bool? isActive,
    DateTime? deactivatedAt,
    bool clearDeactivatedAt = false,
  }) =>
      EventMember(
        userId: userId,
        name: name ?? this.name,
        email: email,
        role: role ?? this.role,
        isActive: isActive ?? this.isActive,
        joinedAt: joinedAt,
        deactivatedAt:
            clearDeactivatedAt ? null : (deactivatedAt ?? this.deactivatedAt),
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'name': name,
        'email': email,
        'role': role.name,
        'isActive': isActive,
        'joinedAt': joinedAt.toIso8601String(),
        'deactivatedAt': deactivatedAt?.toIso8601String(),
      };

  factory EventMember.fromJson(Map<String, dynamic> json) => EventMember(
        userId: json['userId'] as String,
        name: json['name'] as String,
        email: (json['email'] as String?) ?? '',
        role: MemberRole.fromString(json['role'] as String?),
        isActive: (json['isActive'] as bool?) ?? true,
        joinedAt: DateTime.tryParse(json['joinedAt'] as String? ?? '') ??
            DateTime.now(),
        deactivatedAt: json['deactivatedAt'] != null
            ? DateTime.tryParse(json['deactivatedAt'] as String)
            : null,
      );
}

class ResolvedGuestCard {
  final CardGroupConfig group;
  final CardOptionConfig option;
  final String key;

  const ResolvedGuestCard({
    required this.group,
    required this.option,
    required this.key,
  });

  String get displayLabel =>
      group.isSingleCard ? group.name : '${group.name} — ${option.label}';
}

class Guest {
  final String id;
  final String name;
  final String mobile;
  final String? category;
  final CardType mainCard;
  final CardType card2;

  /// Dynamic card selection per group: `{groupId: optionId}`.
  final Map<String, String> assignedCards;
  final bool fileSent;
  final bool callDone;
  final String? note;
  final String? assignedTo;
  final String? sentBy;
  final DateTime? sentAt;
  final String? calledBy;
  final DateTime? calledAt;
  final int sortOrder;

  const Guest({
    required this.id,
    required this.name,
    required this.mobile,
    this.category,
    this.mainCard = CardType.none,
    this.card2 = CardType.none,
    this.assignedCards = const {},
    this.fileSent = false,
    this.callDone = false,
    this.note,
    this.assignedTo,
    this.sentBy,
    this.sentAt,
    this.calledBy,
    this.calledAt,
    this.sortOrder = 0,
  });

  /// Legacy slot resolver (kept for backward compatibility & existing tests).
  List<CardSlot> get requiredCardSlots {
    final slots = <CardSlot>[];
    if (mainCard == CardType.sajode) slots.add(CardSlot.mainSajode);
    if (mainCard == CardType.sarvo) slots.add(CardSlot.mainSarvo);
    if (card2 == CardType.sajode) slots.add(CardSlot.card2Sajode);
    if (card2 == CardType.sarvo) slots.add(CardSlot.card2Sarvo);
    return slots;
  }

  /// Returns the selected optionId for [groupId], falling back to legacy
  /// `mainCard` / `card2` fields for older events.
  String? optionIdForGroup(String groupId) {
    if (assignedCards.containsKey(groupId)) {
      return assignedCards[groupId];
    }
    if (groupId == 'main' && mainCard != CardType.none) return mainCard.name;
    if (groupId == 'card2' && card2 != CardType.none) return card2.name;
    return null;
  }

  /// Returns a copy with [optionId] selected for [groupId] (or removed if null).
  Guest withGroupOption(String groupId, String? optionId) {
    final updated = Map<String, String>.from(assignedCards);
    if (optionId == null || optionId.isEmpty) {
      updated.remove(groupId);
    } else {
      updated[groupId] = optionId;
    }
    return copyWith(
      assignedCards: updated,
      mainCard: groupId == 'main'
          ? CardType.fromString(optionId)
          : mainCard,
      card2: groupId == 'card2'
          ? CardType.fromString(optionId)
          : card2,
    );
  }

  /// Resolves every card that should be sent to this guest under [groups].
  /// Single-card groups (`isSingleCard`) are automatically included for all guests.
  List<ResolvedGuestCard> resolveCards(List<CardGroupConfig> groups) {
    final result = <ResolvedGuestCard>[];
    for (final group in groups) {
      if (group.options.isEmpty) continue;
      if (group.isSingleCard) {
        final opt = group.options.first;
        result.add(ResolvedGuestCard(
          group: group,
          option: opt,
          key: cardAssetKey(group.id, opt.id),
        ));
        continue;
      }
      final optId = optionIdForGroup(group.id);
      final opt = group.optionById(optId);
      if (opt != null) {
        result.add(ResolvedGuestCard(
          group: group,
          option: opt,
          key: cardAssetKey(group.id, opt.id),
        ));
      }
    }
    return result;
  }

  /// Converts Gujarati digits (૦–૯) to ASCII digits (0–9).
  static String _toAsciiDigits(String input) {
    const guDigits = '૦૧૨૩૪૫૬૭૮૯';
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final idx = guDigits.indexOf(ch);
      buf.write(idx != -1 ? idx.toString() : ch);
    }
    return buf.toString();
  }

  /// Normalizes pasted or typed Indian mobile numbers to 10 ASCII digits.
  /// Handles `+91`, `0091`, `091`, leading `0`, spaces, hyphens, invisible
  /// WhatsApp/Contacts Unicode marks, and Gujarati digits.
  static String normalizeMobile(String input) {
    final ascii = _toAsciiDigits(input);
    final digits = ascii.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 14 && digits.startsWith('0091')) {
      return digits.substring(4);
    }
    if (digits.length == 13 && digits.startsWith('091')) {
      return digits.substring(3);
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    return digits;
  }

  /// Returns an error message if [input] is not a valid 10-digit Indian mobile
  /// number (with or without `+91` / `0`), or `null` if valid.
  static String? validateMobile(String input) {
    final norm = normalizeMobile(input);
    if (norm.isEmpty) {
      return 'Enter a mobile number.';
    }
    if (norm.length < 10) {
      return 'Enter a 10-digit mobile number (${norm.length}/10).';
    }
    if (norm.length > 10) {
      return 'Mobile number must be 10 digits (got ${norm.length}).';
    }
    if (!RegExp(r'^[6-9]').hasMatch(norm)) {
      return 'Enter a valid Indian mobile number (starts with 6–9).';
    }
    return null;
  }

  static bool isValidMobile(String input) => validateMobile(input) == null;

  /// Formats a 10-digit Indian mobile number as `XXXXX XXXXX` (5-5 digits).
  static String formatMobile(String input) {
    final norm = normalizeMobile(input);
    if (norm.length == 10) {
      return '${norm.substring(0, 5)} ${norm.substring(5)}';
    }
    return input;
  }

  Guest copyWith({
    String? name,
    String? mobile,
    String? category,
    bool clearCategory = false,
    CardType? mainCard,
    CardType? card2,
    Map<String, String>? assignedCards,
    bool? fileSent,
    bool? callDone,
    String? note,
    bool clearNote = false,
    String? assignedTo,
    bool clearAssignedTo = false,
    String? sentBy,
    DateTime? sentAt,
    bool clearSentMeta = false,
    String? calledBy,
    DateTime? calledAt,
    bool clearCalledMeta = false,
    int? sortOrder,
  }) =>
      Guest(
        id: id,
        name: name ?? this.name,
        mobile: mobile ?? this.mobile,
        category: clearCategory ? null : (category ?? this.category),
        mainCard: mainCard ?? this.mainCard,
        card2: card2 ?? this.card2,
        assignedCards: assignedCards ?? this.assignedCards,
        fileSent: fileSent ?? this.fileSent,
        callDone: callDone ?? this.callDone,
        note: clearNote ? null : (note ?? this.note),
        assignedTo: clearAssignedTo ? null : (assignedTo ?? this.assignedTo),
        sentBy: clearSentMeta ? null : (sentBy ?? this.sentBy),
        sentAt: clearSentMeta ? null : (sentAt ?? this.sentAt),
        calledBy: clearCalledMeta ? null : (calledBy ?? this.calledBy),
        calledAt: clearCalledMeta ? null : (calledAt ?? this.calledAt),
        sortOrder: sortOrder ?? this.sortOrder,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mobile': mobile,
        'category': category,
        'mainCard': mainCard.name,
        'card2': card2.name,
        'assignedCards': assignedCards,
        'fileSent': fileSent,
        'callDone': callDone,
        'note': note,
        'assignedTo': assignedTo,
        'sentBy': sentBy,
        'sentAt': sentAt?.toIso8601String(),
        'calledBy': calledBy,
        'calledAt': calledAt?.toIso8601String(),
        'sortOrder': sortOrder,
      };

  factory Guest.fromJson(Map<String, dynamic> json) {
    final mainCard = CardType.fromString(json['mainCard'] as String?);
    final card2 = CardType.fromString(json['card2'] as String?);
    final rawAssigned = json['assignedCards'];
    final assigned = <String, String>{};
    if (rawAssigned is Map) {
      rawAssigned.forEach((k, v) {
        if (k is String && v is String && v.isNotEmpty) {
          assigned[k] = v;
        }
      });
    }
    // Seed from legacy fields if not present in assignedCards yet.
    if (!assigned.containsKey('main') && mainCard != CardType.none) {
      assigned['main'] = mainCard.name;
    }
    if (!assigned.containsKey('card2') && card2 != CardType.none) {
      assigned['card2'] = card2.name;
    }

    return Guest(
      id: json['id'] as String,
      name: json['name'] as String,
      mobile: json['mobile'] as String,
      category: json['category'] as String?,
      mainCard: mainCard,
      card2: card2,
      assignedCards: assigned,
      fileSent: (json['fileSent'] as bool?) ?? false,
      callDone: (json['callDone'] as bool?) ?? false,
      note: json['note'] as String?,
      assignedTo: json['assignedTo'] as String?,
      sentBy: json['sentBy'] as String?,
      sentAt: json['sentAt'] != null
          ? DateTime.tryParse(json['sentAt'] as String)
          : null,
      calledBy: json['calledBy'] as String?,
      calledAt: json['calledAt'] != null
          ? DateTime.tryParse(json['calledAt'] as String)
          : null,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class PrasangEvent {
  final String id;
  final String name;
  final String joinCode;
  final String ownerId;
  final bool isActive;
  final String messageTemplate;
  final List<CardGroupConfig> cardGroups;
  final Map<String, CardAsset> cardAssets;
  final List<EventMember> members;
  final List<Guest> guests;
  final DateTime createdAt;

  PrasangEvent({
    required this.id,
    required this.name,
    required this.joinCode,
    required this.ownerId,
    this.isActive = true,
    this.messageTemplate =
        'Namaste {name}, please accept our warm invitation to our family prasang.',
    List<CardGroupConfig>? cardGroups,
    Map<String, CardAsset>? cardAssets,
    Map<CardSlot, CardAsset>? cards,
    required this.members,
    required this.guests,
    required this.createdAt,
  })  : cardGroups = cardGroups ?? legacyDefaultCardGroups(),
        cardAssets = cardAssets ??
            {
              if (cards != null)
                for (final e in cards.entries) e.key.name: e.value,
            };

  /// Total upload slots across all configured groups.
  int get totalCardSlots =>
      cardGroups.fold<int>(0, (sum, g) => sum + g.options.length);

  /// Whether any group has 2+ selectable card options.
  bool get hasSelectableCardTypes =>
      cardGroups.any((g) => !g.isSingleCard);

  /// Groups that require per-guest selection (2+ options).
  List<CardGroupConfig> get selectableGroups =>
      cardGroups.where((g) => !g.isSingleCard).toList();

  /// Returns the [CardAsset] for a given dynamic key, creating an empty one if missing.
  CardAsset assetFor(String key) {
    return cardAssets[key] ??
        CardAsset(slotKey: key, slot: CardSlot.fromName(key) ?? CardSlot.mainSajode);
  }

  /// Legacy view for compatibility.
  Map<CardSlot, CardAsset> get cards => {
        for (final slot in CardSlot.values) slot: assetFor(slot.name),
      };

  EventMember? memberFor(String userId) {
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    return null;
  }

  static Map<CardSlot, CardAsset> emptyCards() => {
        for (final slot in CardSlot.values) slot: CardAsset(slot: slot),
      };

  static Map<String, CardAsset> emptyAssetsFor(List<CardGroupConfig> groups) => {
        for (final g in groups)
          for (final o in g.options)
            cardAssetKey(g.id, o.id): CardAsset(
              slotKey: cardAssetKey(g.id, o.id),
              slot: CardSlot.fromName(cardAssetKey(g.id, o.id)) ??
                  CardSlot.mainSajode,
            ),
      };

  PrasangEvent copyWith({
    String? name,
    bool? isActive,
    String? messageTemplate,
    List<CardGroupConfig>? cardGroups,
    Map<String, CardAsset>? cardAssets,
    List<EventMember>? members,
    List<Guest>? guests,
  }) =>
      PrasangEvent(
        id: id,
        name: name ?? this.name,
        joinCode: joinCode,
        ownerId: ownerId,
        isActive: isActive ?? this.isActive,
        messageTemplate: messageTemplate ?? this.messageTemplate,
        cardGroups: cardGroups ?? this.cardGroups,
        cardAssets: cardAssets ?? this.cardAssets,
        members: members ?? this.members,
        guests: guests ?? this.guests,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'joinCode': joinCode,
        'ownerId': ownerId,
        'isActive': isActive,
        'messageTemplate': messageTemplate,
        'cardGroups': cardGroups.map((g) => g.toJson()).toList(),
        'cards': {for (final e in cardAssets.entries) e.key: e.value.toJson()},
        'members': members.map((m) => m.toJson()).toList(),
        'guests': guests.map((g) => g.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory PrasangEvent.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['cardGroups'] as List<dynamic>?;
    final groups = (rawGroups != null && rawGroups.isNotEmpty)
        ? rawGroups
            .whereType<Map<String, dynamic>>()
            .map(CardGroupConfig.fromJson)
            .toList()
        : legacyDefaultCardGroups();

    final rawCards = (json['cards'] as Map<String, dynamic>?) ?? {};
    final assets = emptyAssetsFor(groups);
    rawCards.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        assets[key] = CardAsset.fromJson(value, fallbackKey: key);
      }
    });

    return PrasangEvent(
      id: json['id'] as String,
      name: json['name'] as String,
      joinCode: json['joinCode'] as String,
      ownerId: json['ownerId'] as String,
      isActive: (json['isActive'] as bool?) ?? true,
      messageTemplate: (json['messageTemplate'] as String?) ??
          'Namaste {name}, please accept our warm invitation!',
      cardGroups: groups,
      cardAssets: assets,
      members: ((json['members'] as List<dynamic>?) ?? [])
          .map((e) => EventMember.fromJson(e as Map<String, dynamic>))
          .toList(),
      guests: ((json['guests'] as List<dynamic>?) ?? [])
          .map((e) => Guest.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class GlobalContact {
  final String id;
  final String name;
  final String mobile;
  final String? category;
  final String? note;
  final int sortOrder;

  const GlobalContact({
    required this.id,
    required this.name,
    required this.mobile,
    this.category,
    this.note,
    this.sortOrder = 0,
  });

  GlobalContact copyWith({
    String? name,
    String? mobile,
    String? category,
    bool clearCategory = false,
    String? note,
    bool clearNote = false,
    int? sortOrder,
  }) =>
      GlobalContact(
        id: id,
        name: name ?? this.name,
        mobile: mobile ?? this.mobile,
        category: clearCategory ? null : (category ?? this.category),
        note: clearNote ? null : (note ?? this.note),
        sortOrder: sortOrder ?? this.sortOrder,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mobile': mobile,
        'category': category,
        'note': note,
        'sortOrder': sortOrder,
      };

  factory GlobalContact.fromJson(Map<String, dynamic> json) => GlobalContact(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? '',
        mobile: (json['mobile'] as String?) ?? '',
        category: json['category'] as String?,
        note: json['note'] as String?,
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      );
}
