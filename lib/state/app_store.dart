import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';

class AppStore extends ChangeNotifier {
  static const _uuid = Uuid();
  static const _kCloudName = 'nimantran_cloudinary_cloud';
  static const _kUploadPreset = 'nimantran_cloudinary_preset';
  static const _kLocalCardPaths = 'nimantran_local_card_paths';
  static const _defaultCloudName = 'glityzat';
  static const _defaultUploadPreset = 'nimantran_cards';

  bool _initialized = false;
  bool get initialized => _initialized;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  AppUser? _currentUser;
  AppUser? get currentUser => _currentUser;

  String _cloudinaryCloudName = _defaultCloudName;
  String _cloudinaryUploadPreset = _defaultUploadPreset;
  String get cloudinaryCloudName => _cloudinaryCloudName;
  String get cloudinaryUploadPreset => _cloudinaryUploadPreset;

  final List<PrasangEvent> _events = [];
  List<PrasangEvent> get events => List.unmodifiable(_events);

  /// Local per-phone card file cache map: "{eventId}|{slotName}" -> localPath
  final Map<String, String> _localCardPaths = {};

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _eventsSub;
  String? _watchedEventId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _guestsSub;

  /// Latest members & guests for the currently watched event.
  final Map<String, List<EventMember>> _membersByEvent = {};
  final Map<String, List<Guest>> _guestsByEvent = {};

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _cloudinaryCloudName = prefs.getString(_kCloudName) ?? _defaultCloudName;
    _cloudinaryUploadPreset =
        prefs.getString(_kUploadPreset) ?? _defaultUploadPreset;

    final rawPaths = prefs.getString(_kLocalCardPaths);
    if (rawPaths != null && rawPaths.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPaths) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is String) _localCardPaths[k] = v;
        });
      } catch (_) {}
    }

    if (_firebaseReady) {
      _authSub = _auth.authStateChanges().listen(_onAuthChanged);
      final user = _auth.currentUser;
      if (user != null) {
        await _loadUserProfile(user);
        _listenUserEvents(user.uid);
      }
    }

    _initialized = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _eventsSub?.cancel();
    _membersSub?.cancel();
    _guestsSub?.cancel();
    super.dispose();
  }

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      _currentUser = null;
      _events.clear();
      _membersByEvent.clear();
      _guestsByEvent.clear();
      await _eventsSub?.cancel();
      await _membersSub?.cancel();
      await _guestsSub?.cancel();
      _watchedEventId = null;
      notifyListeners();
      return;
    }
    await _loadUserProfile(user);
    _listenUserEvents(user.uid);
    notifyListeners();
  }

  Future<void> _loadUserProfile(User user) async {
    String name = user.displayName ?? '';
    try {
      final snap = await _db.collection('users').doc(user.uid).get();
      final data = snap.data();
      if (data != null && (data['name'] as String?)?.isNotEmpty == true) {
        name = data['name'] as String;
      }
    } catch (_) {}
    if (name.isEmpty) {
      name = (user.email ?? 'User').split('@').first;
    }
    _currentUser = AppUser(
      id: user.uid,
      name: name,
      email: user.email ?? '',
    );
  }

  void _listenUserEvents(String uid) {
    _eventsSub?.cancel();
    _eventsSub = _db
        .collection('events')
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .listen((snap) {
      _events
        ..clear()
        ..addAll(snap.docs.map(_eventFromDoc));
      _events.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      notifyListeners();
    });
  }

  /// Attaches real-time listeners for a single event's members and guests.
  void watchEvent(String eventId) {
    if (!_firebaseReady || _watchedEventId == eventId) return;
    _watchedEventId = eventId;
    _membersSub?.cancel();
    _guestsSub?.cancel();

    _membersSub = _db
        .collection('events')
        .doc(eventId)
        .collection('members')
        .snapshots()
        .listen((snap) {
      _membersByEvent[eventId] = snap.docs
          .map((d) => EventMember.fromJson(d.data()))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      notifyListeners();
    });

    _guestsSub = _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .snapshots()
        .listen((snap) {
      _guestsByEvent[eventId] = snap.docs
          .map((d) => Guest.fromJson({...d.data(), 'id': d.id}))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      notifyListeners();
    });
  }

  PrasangEvent _eventFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final rawCards = (data['cards'] as Map<String, dynamic>?) ?? {};
    final cards = PrasangEvent.emptyCards();
    rawCards.forEach((key, value) {
      final slot = CardSlot.fromName(key);
      if (slot != null && value is Map<String, dynamic>) {
        final localPath = _localCardPaths[_cacheKey(doc.id, slot)];
        cards[slot] = CardAsset.fromJson({
          ...value,
          'slot': slot.name,
          'localPath': localPath,
        });
      }
    });

    // Also attach local-only picked files even if no cloud URL exists yet.
    for (final slot in CardSlot.values) {
      final lp = _localCardPaths[_cacheKey(doc.id, slot)];
      if (lp != null && cards[slot]!.localPath == null) {
        cards[slot] = cards[slot]!.copyWith(localPath: lp);
      }
    }

    return PrasangEvent(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Prasang',
      joinCode: (data['joinCode'] as String?) ?? '',
      ownerId: (data['ownerId'] as String?) ?? '',
      isActive: (data['isActive'] as bool?) ?? true,
      messageTemplate: (data['messageTemplate'] as String?) ??
          'Jay Swaminarayan / Namaste {name}, please accept our warm invitation to our family prasang. Looking forward to welcoming you!',
      cards: cards,
      members: _membersByEvent[doc.id] ?? [],
      guests: _guestsByEvent[doc.id] ?? [],
      createdAt: DateTime.tryParse(data['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String _cacheKey(String eventId, CardSlot slot) => '$eventId|${slot.name}';

  Future<void> _saveLocalCardPath(
    String eventId,
    CardSlot slot,
    String? path,
  ) async {
    final key = _cacheKey(eventId, slot);
    if (path == null || path.isEmpty) {
      _localCardPaths.remove(key);
    } else {
      _localCardPaths[key] = path;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocalCardPaths, jsonEncode(_localCardPaths));
  }

  Future<String?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (cred.user != null) {
        await _loadUserProfile(cred.user!);
        _listenUserEvents(cred.user!.uid);
        notifyListeners();
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyAuthError(e);
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user != null) {
        await user.updateDisplayName(name.trim());
        await _db.collection('users').doc(user.uid).set({
          'id': user.uid,
          'name': name.trim(),
          'email': email.trim(),
          'createdAt': DateTime.now().toIso8601String(),
        });
        _currentUser = AppUser(
          id: user.uid,
          name: name.trim(),
          email: email.trim(),
        );
        _listenUserEvents(user.uid);
        notifyListeners();
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyAuthError(e);
    } catch (e) {
      return e.toString();
    }
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'wrong-password':
        return 'Wrong password. Please try again.';
      case 'email-already-in-use':
        return 'This email is already registered. Try Sign In instead.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }

  Future<void> signOut() async {
    if (_firebaseReady) {
      await _auth.signOut();
    }
    _currentUser = null;
    _events.clear();
    _membersByEvent.clear();
    _guestsByEvent.clear();
    notifyListeners();
  }

  Future<void> saveCloudinarySettings({
    required String cloudName,
    required String uploadPreset,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    _cloudinaryCloudName = cloudName.trim();
    _cloudinaryUploadPreset = uploadPreset.trim();
    await prefs.setString(_kCloudName, _cloudinaryCloudName);
    await prefs.setString(_kUploadPreset, _cloudinaryUploadPreset);
    notifyListeners();
  }

  String _generateJoinCode() {
    final rng = Random();
    return List.generate(6, (_) => rng.nextInt(10).toString()).join();
  }

  PrasangEvent? eventById(String id) {
    for (final e in _events) {
      if (e.id == id) return e.copyWith(
        members: _membersByEvent[id] ?? e.members,
        guests: _guestsByEvent[id] ?? e.guests,
      );
    }
    return null;
  }

  Future<PrasangEvent> createEvent(String name) async {
    final user = _currentUser!;
    final eventId = _uuid.v4();
    final now = DateTime.now();
    final joinCode = _generateJoinCode();

    final event = PrasangEvent(
      id: eventId,
      name: name.trim(),
      joinCode: joinCode,
      ownerId: user.id,
      cards: PrasangEvent.emptyCards(),
      members: [
        EventMember(
          userId: user.id,
          name: user.name,
          email: user.email,
          role: MemberRole.admin,
          isActive: true,
          joinedAt: now,
        ),
      ],
      guests: [],
      createdAt: now,
    );

    if (_firebaseReady) {
      final eventRef = _db.collection('events').doc(eventId);
      await eventRef.set({
        'name': event.name,
        'joinCode': event.joinCode,
        'ownerId': user.id,
        'memberIds': [user.id],
        'isActive': true,
        'messageTemplate': event.messageTemplate,
        'cards': {
          for (final slot in CardSlot.values)
            slot.name: {
              'slot': slot.name,
              'cloudinaryUrl': null,
              'driveUrl': null,
              'fileName': null,
              'version': 1,
            },
        },
        'createdAt': now.toIso8601String(),
      });
      await eventRef.collection('members').doc(user.id).set(
            event.members.first.toJson(),
          );
    }

    _membersByEvent[eventId] = event.members;
    _guestsByEvent[eventId] = [];
    _events.insert(0, event);
    notifyListeners();
    return event;
  }

  Future<String?> joinEventByCode(String code) async {
    final trimmed = code.trim();
    final user = _currentUser!;
    if (!_firebaseReady) return 'Firebase is not connected.';

    final snap = await _db
        .collection('events')
        .where('joinCode', isEqualTo: trimmed)
        .limit(1)
        .get();

    if (snap.docs.isEmpty) {
      return 'No prasang found with code "$trimmed".';
    }

    final doc = snap.docs.first;
    final eventRef = doc.reference;
    final memberRef = eventRef.collection('members').doc(user.id);
    final memberSnap = await memberRef.get();

    if (memberSnap.exists) {
      final isActive = (memberSnap.data()?['isActive'] as bool?) ?? true;
      if (!isActive) {
        return 'Your access to ${doc.data()['name']} is currently deactivated by the admin.';
      }
      return null;
    }

    final member = EventMember(
      userId: user.id,
      name: user.name,
      email: user.email,
      role: MemberRole.sender,
      isActive: true,
      joinedAt: DateTime.now(),
    );

    await memberRef.set(member.toJson());
    await eventRef.update({
      'memberIds': FieldValue.arrayUnion([user.id]),
    });
    return null;
  }

  Future<void> setEventActive(String eventId, bool isActive) async {
    await _db.collection('events').doc(eventId).update({'isActive': isActive});
  }

  Future<void> updateMessageTemplate(String eventId, String template) async {
    await _db
        .collection('events')
        .doc(eventId)
        .update({'messageTemplate': template});
  }

  Future<void> updateCardAsset(String eventId, CardAsset asset) async {
    // Always store localPath per-phone in SharedPreferences.
    await _saveLocalCardPath(eventId, asset.slot, asset.localPath);

    // Sync cloud metadata to Firestore (never overwrite other phones' localPath).
    if (_firebaseReady) {
      await _db.collection('events').doc(eventId).update({
        'cards.${asset.slot.name}': {
          'slot': asset.slot.name,
          'cloudinaryUrl': asset.cloudinaryUrl,
          'driveUrl': asset.driveUrl,
          'fileName': asset.fileName,
          'version': asset.version,
        },
      });
    }

    // Update in-memory copy right away for instant UI feedback.
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx != -1) {
      final cards = Map<CardSlot, CardAsset>.from(_events[idx].cards);
      cards[asset.slot] = asset;
      _events[idx] = _events[idx].copyWith(cards: cards);
      notifyListeners();
    }
  }

  Future<void> addOrUpdateGuest(String eventId, Guest guest) async {
    await _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .doc(guest.id)
        .set(guest.toJson());
  }

  Future<void> deleteGuest(String eventId, String guestId) async {
    await _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .doc(guestId)
        .delete();
  }

  Future<void> bulkAssignCards({
    required String eventId,
    required Set<String> guestIds,
    CardType? mainCard,
    CardType? card2,
  }) async {
    final batch = _db.batch();
    final col = _db.collection('events').doc(eventId).collection('guests');
    for (final id in guestIds) {
      final update = <String, dynamic>{};
      if (mainCard != null) update['mainCard'] = mainCard.name;
      if (card2 != null) update['card2'] = card2.name;
      if (update.isNotEmpty) {
        batch.update(col.doc(id), update);
      }
    }
    await batch.commit();
  }

  Future<void> toggleFileSent(String eventId, String guestId, bool value) async {
    final userName = _currentUser?.name ?? 'User';
    await _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .doc(guestId)
        .update({
      'fileSent': value,
      'sentBy': value ? userName : null,
      'sentAt': value ? DateTime.now().toIso8601String() : null,
    });
  }

  Future<void> toggleCallDone(String eventId, String guestId, bool value) async {
    final userName = _currentUser?.name ?? 'User';
    await _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .doc(guestId)
        .update({
      'callDone': value,
      'calledBy': value ? userName : null,
      'calledAt': value ? DateTime.now().toIso8601String() : null,
    });
  }

  Future<int> importGuests(String eventId, List<Guest> incoming) async {
    final existing = _guestsByEvent[eventId] ?? [];
    final existingMobiles =
        existing.map((g) => Guest.normalizeMobile(g.mobile)).toSet();

    final col = _db.collection('events').doc(eventId).collection('guests');
    final batch = _db.batch();
    int added = 0;

    for (final g in incoming) {
      final norm = Guest.normalizeMobile(g.mobile);
      if (norm.isNotEmpty && existingMobiles.contains(norm)) continue;
      batch.set(col.doc(g.id), g.toJson());
      if (norm.isNotEmpty) existingMobiles.add(norm);
      added++;
    }

    if (added > 0) await batch.commit();
    return added;
  }

  Future<void> addDemoMember({
    required String eventId,
    required String name,
    required String email,
    required MemberRole role,
  }) async {
    final id = _uuid.v4();
    final member = EventMember(
      userId: id,
      name: name.trim(),
      email: email.trim(),
      role: role,
      isActive: true,
      joinedAt: DateTime.now(),
    );
    await _db
        .collection('events')
        .doc(eventId)
        .collection('members')
        .doc(id)
        .set(member.toJson());
  }

  Future<void> updateMemberRole(
    String eventId,
    String userId,
    MemberRole role,
  ) async {
    await _db
        .collection('events')
        .doc(eventId)
        .collection('members')
        .doc(userId)
        .update({'role': role.name});
  }

  Future<void> setMemberActive(
    String eventId,
    String userId,
    bool isActive,
  ) async {
    await _db
        .collection('events')
        .doc(eventId)
        .collection('members')
        .doc(userId)
        .update({
      'isActive': isActive,
      'deactivatedAt': isActive ? null : DateTime.now().toIso8601String(),
    });
  }
}
