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
    'Friends',
    'Business',
    'Residence / Society',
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
  final CardSlot slot;
  final String? cloudinaryUrl;
  final String? driveUrl;
  final String? localPath;
  final String? fileName;
  final int version;

  const CardAsset({
    required this.slot,
    this.cloudinaryUrl,
    this.driveUrl,
    this.localPath,
    this.fileName,
    this.version = 1,
  });

  bool get hasCloudSource =>
      (cloudinaryUrl != null && cloudinaryUrl!.trim().isNotEmpty) ||
      (driveUrl != null && driveUrl!.trim().isNotEmpty);

  bool get hasLocalFile => localPath != null && localPath!.trim().isNotEmpty;

  bool get isConfigured => hasLocalFile || hasCloudSource;

  CardAsset copyWith({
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
        slot: slot,
        cloudinaryUrl: clearCloudinary ? null : (cloudinaryUrl ?? this.cloudinaryUrl),
        driveUrl: clearDrive ? null : (driveUrl ?? this.driveUrl),
        localPath: clearLocal ? null : (localPath ?? this.localPath),
        fileName: fileName ?? this.fileName,
        version: version ?? this.version,
      );

  Map<String, dynamic> toJson() => {
        'slot': slot.name,
        'cloudinaryUrl': cloudinaryUrl,
        'driveUrl': driveUrl,
        'localPath': localPath,
        'fileName': fileName,
        'version': version,
      };

  factory CardAsset.fromJson(Map<String, dynamic> json) => CardAsset(
        slot: CardSlot.fromName(json['slot'] as String?) ?? CardSlot.mainSajode,
        cloudinaryUrl: json['cloudinaryUrl'] as String?,
        driveUrl: json['driveUrl'] as String?,
        localPath: json['localPath'] as String?,
        fileName: json['fileName'] as String?,
        version: (json['version'] as int?) ?? 1,
      );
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

class Guest {
  final String id;
  final String name;
  final String mobile;
  final String? category;
  final CardType mainCard;
  final CardType card2;
  final bool fileSent;
  final bool callDone;
  final String? note;
  final String? assignedTo;
  final String? sentBy;
  final DateTime? sentAt;
  final String? calledBy;
  final DateTime? calledAt;

  const Guest({
    required this.id,
    required this.name,
    required this.mobile,
    this.category,
    this.mainCard = CardType.none,
    this.card2 = CardType.none,
    this.fileSent = false,
    this.callDone = false,
    this.note,
    this.assignedTo,
    this.sentBy,
    this.sentAt,
    this.calledBy,
    this.calledAt,
  });

  List<CardSlot> get requiredCardSlots {
    final slots = <CardSlot>[];
    if (mainCard == CardType.sajode) slots.add(CardSlot.mainSajode);
    if (mainCard == CardType.sarvo) slots.add(CardSlot.mainSarvo);
    if (card2 == CardType.sajode) slots.add(CardSlot.card2Sajode);
    if (card2 == CardType.sarvo) slots.add(CardSlot.card2Sarvo);
    return slots;
  }

  static String normalizeMobile(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 10 && digits.startsWith('91')) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  Guest copyWith({
    String? name,
    String? mobile,
    String? category,
    bool clearCategory = false,
    CardType? mainCard,
    CardType? card2,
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
  }) =>
      Guest(
        id: id,
        name: name ?? this.name,
        mobile: mobile ?? this.mobile,
        category: clearCategory ? null : (category ?? this.category),
        mainCard: mainCard ?? this.mainCard,
        card2: card2 ?? this.card2,
        fileSent: fileSent ?? this.fileSent,
        callDone: callDone ?? this.callDone,
        note: clearNote ? null : (note ?? this.note),
        assignedTo: clearAssignedTo ? null : (assignedTo ?? this.assignedTo),
        sentBy: clearSentMeta ? null : (sentBy ?? this.sentBy),
        sentAt: clearSentMeta ? null : (sentAt ?? this.sentAt),
        calledBy: clearCalledMeta ? null : (calledBy ?? this.calledBy),
        calledAt: clearCalledMeta ? null : (calledAt ?? this.calledAt),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mobile': mobile,
        'category': category,
        'mainCard': mainCard.name,
        'card2': card2.name,
        'fileSent': fileSent,
        'callDone': callDone,
        'note': note,
        'assignedTo': assignedTo,
        'sentBy': sentBy,
        'sentAt': sentAt?.toIso8601String(),
        'calledBy': calledBy,
        'calledAt': calledAt?.toIso8601String(),
      };

  factory Guest.fromJson(Map<String, dynamic> json) => Guest(
        id: json['id'] as String,
        name: json['name'] as String,
        mobile: json['mobile'] as String,
        category: json['category'] as String?,
        mainCard: CardType.fromString(json['mainCard'] as String?),
        card2: CardType.fromString(json['card2'] as String?),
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
      );
}

class PrasangEvent {
  final String id;
  final String name;
  final String joinCode;
  final String ownerId;
  final bool isActive;
  final String messageTemplate;
  final Map<CardSlot, CardAsset> cards;
  final List<EventMember> members;
  final List<Guest> guests;
  final DateTime createdAt;

  const PrasangEvent({
    required this.id,
    required this.name,
    required this.joinCode,
    required this.ownerId,
    this.isActive = true,
    this.messageTemplate =
        'Jay Swaminarayan / Namaste {name}, please accept our warm invitation to our family prasang. Looking forward to welcoming you!',
    required this.cards,
    required this.members,
    required this.guests,
    required this.createdAt,
  });

  EventMember? memberFor(String userId) {
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    return null;
  }

  static Map<CardSlot, CardAsset> emptyCards() => {
        for (final slot in CardSlot.values) slot: CardAsset(slot: slot),
      };

  PrasangEvent copyWith({
    String? name,
    bool? isActive,
    String? messageTemplate,
    Map<CardSlot, CardAsset>? cards,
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
        cards: cards ?? this.cards,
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
        'cards': {for (final e in cards.entries) e.key.name: e.value.toJson()},
        'members': members.map((m) => m.toJson()).toList(),
        'guests': guests.map((g) => g.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory PrasangEvent.fromJson(Map<String, dynamic> json) {
    final rawCards = (json['cards'] as Map<String, dynamic>?) ?? {};
    final cards = emptyCards();
    rawCards.forEach((key, value) {
      final slot = CardSlot.fromName(key);
      if (slot != null && value is Map<String, dynamic>) {
        cards[slot] = CardAsset.fromJson(value);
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
      cards: cards,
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
