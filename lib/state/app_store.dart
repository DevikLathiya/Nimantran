import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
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
  static const Set<String> _appOwnerEmails = {
    'devikl1783@gmail.com',
    'lathiyadevik9@gmail.com',
  };

  bool get isAppOwner {
    final email = (_currentUser?.email ?? _auth.currentUser?.email ?? '')
        .trim()
        .toLowerCase();
    return _appOwnerEmails.contains(email);
  }

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _googleSignInInitialized = false;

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
  List<PrasangEvent> get events => List.unmodifiable(
        _events.map(
          (e) => e.copyWith(
            members: _membersByEvent[e.id] ?? e.members,
            guests: _guestsByEvent[e.id] ?? e.guests,
          ),
        ),
      );

  final List<GlobalContact> _globalContacts = [];
  List<GlobalContact> get globalContacts => List.unmodifiable(_globalContacts);

  /// Local per-phone card file cache map: "{eventId}|{slotName}" -> localPath
  final Map<String, String> _localCardPaths = {};

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _eventsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _contactsSub;
  String? _watchedEventId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _guestsSub;
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _eventGuestSubs = {};
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
      _eventSelfMemberSubs = {};

  /// Latest members & guests for the currently watched event.
  final Map<String, List<EventMember>> _membersByEvent = {};
  final Map<String, List<Guest>> _guestsByEvent = {};
  final Set<String> _membersLoadedEvents = {};
  final Map<String, String> _eventErrors = {};
  String? _eventsError;
  bool _eventsLoaded = false;

  bool get eventsLoaded => _eventsLoaded;
  String? get eventsError => _eventsError;
  String? eventError(String eventId) => _eventErrors[eventId];
  bool isMembersLoaded(String eventId) => _membersLoadedEvents.contains(eventId);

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
        _listenGlobalContacts(user.uid);
      }
    }

    _initialized = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _eventsSub?.cancel();
    _contactsSub?.cancel();
    _membersSub?.cancel();
    _guestsSub?.cancel();
    for (final sub in _eventGuestSubs.values) {
      sub.cancel();
    }
    _eventGuestSubs.clear();
    for (final sub in _eventSelfMemberSubs.values) {
      sub.cancel();
    }
    _eventSelfMemberSubs.clear();
    super.dispose();
  }

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      _currentUser = null;
      _events.clear();
      _globalContacts.clear();
      _membersByEvent.clear();
      _guestsByEvent.clear();
      _membersLoadedEvents.clear();
      _eventErrors.clear();
      _eventsError = null;
      _eventsLoaded = false;
      await _eventsSub?.cancel();
      await _contactsSub?.cancel();
      await _membersSub?.cancel();
      await _guestsSub?.cancel();
      for (final sub in _eventGuestSubs.values) {
        await sub.cancel();
      }
      _eventGuestSubs.clear();
      for (final sub in _eventSelfMemberSubs.values) {
        await sub.cancel();
      }
      _eventSelfMemberSubs.clear();
      _watchedEventId = null;
      notifyListeners();
      return;
    }
    await _loadUserProfile(user);
    _listenUserEvents(user.uid);
    _listenGlobalContacts(user.uid);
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

  Future<void> refreshEvents() async {
    final user = _auth.currentUser;
    if (!_firebaseReady || user == null) return;
    for (final sub in _eventGuestSubs.values) {
      await sub.cancel();
    }
    _eventGuestSubs.clear();
    for (final sub in _eventSelfMemberSubs.values) {
      await sub.cancel();
    }
    _eventSelfMemberSubs.clear();
    _listenUserEvents(user.uid);
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  void _listenUserEvents(String uid) {
    _eventsSub?.cancel();
    _eventsError = null;
    _eventsSub = _db
        .collection('events')
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .listen(
      (snap) {
        _eventsError = null;
        _eventsLoaded = true;
        _events
          ..clear()
          ..addAll(snap.docs.map(_eventFromDoc));
        _events.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _syncEventGuestListeners(snap.docs.map((d) => d.id).toSet());
        notifyListeners();
      },
      onError: (Object error) {
        _eventsLoaded = true;
        _eventsError = _friendlyFirestoreError(error);
        notifyListeners();
      },
    );
  }

  void _syncEventGuestListeners(Set<String> activeEventIds) {
    final removed =
        _eventGuestSubs.keys.where((id) => !activeEventIds.contains(id)).toList();
    for (final id in removed) {
      _eventGuestSubs.remove(id)?.cancel();
    }
    final removedMemberSubs = _eventSelfMemberSubs.keys
        .where((id) => !activeEventIds.contains(id))
        .toList();
    for (final id in removedMemberSubs) {
      _eventSelfMemberSubs.remove(id)?.cancel();
    }
    final uid = _auth.currentUser?.uid ?? _currentUser?.id;
    for (final eventId in activeEventIds) {
      if (!_eventGuestSubs.containsKey(eventId)) {
        _eventGuestSubs[eventId] = _db
            .collection('events')
            .doc(eventId)
            .collection('guests')
            .snapshots()
            .listen(
          (snap) {
            _guestsByEvent[eventId] = snap.docs
                .map((d) => Guest.fromJson({...d.data(), 'id': d.id}))
                .toList()
              ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
            notifyListeners();
          },
          onError: (_) {},
        );
      }
      if (uid != null && !_eventSelfMemberSubs.containsKey(eventId)) {
        _eventSelfMemberSubs[eventId] = _db
            .collection('events')
            .doc(eventId)
            .collection('members')
            .doc(uid)
            .snapshots()
            .listen(
          (doc) {
            if (!doc.exists || doc.data() == null) return;
            final self = EventMember.fromJson(doc.data()!);
            final existing = _membersByEvent[eventId];
            if (existing == null || existing.isEmpty) {
              _membersByEvent[eventId] = [self];
            } else {
              final idx = existing.indexWhere((m) => m.userId == self.userId);
              if (idx >= 0) {
                existing[idx] = self;
              } else {
                existing.add(self);
              }
            }
            notifyListeners();
          },
          onError: (_) {},
        );
      }
    }
  }

  /// Attaches real-time listeners for a single event's members and guests.
  void watchEvent(String eventId, {bool force = false}) {
    if (!_firebaseReady) return;
    if (!force && _watchedEventId == eventId) return;
    _watchedEventId = eventId;
    _eventErrors.remove(eventId);
    _membersSub?.cancel();
    _guestsSub?.cancel();

    _membersSub = _db
        .collection('events')
        .doc(eventId)
        .collection('members')
        .snapshots()
        .listen(
      (snap) {
        _eventErrors.remove(eventId);
        _membersLoadedEvents.add(eventId);
        _membersByEvent[eventId] = snap.docs
            .map((d) => EventMember.fromJson(d.data()))
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        notifyListeners();
      },
      onError: (Object error) {
        _membersLoadedEvents.add(eventId);
        _eventErrors[eventId] = _friendlyFirestoreError(error);
        notifyListeners();
      },
    );

    _guestsSub = _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .snapshots()
        .listen(
      (snap) {
        _guestsByEvent[eventId] = snap.docs
            .map((d) => Guest.fromJson({...d.data(), 'id': d.id}))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        notifyListeners();
      },
      onError: (Object error) {
        _eventErrors[eventId] = _friendlyFirestoreError(error);
        notifyListeners();
      },
    );
  }

  String _friendlyFirestoreError(Object error) {
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'Firestore permission denied. Please publish the updated firestore.rules in Firebase Console.';
    }
    if (error is FirebaseException) {
      return error.message ?? 'Database error (${error.code}).';
    }
    return error.toString();
  }

  PrasangEvent _eventFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final rawGroups = data['cardGroups'] as List<dynamic>?;
    final groups = (rawGroups != null && rawGroups.isNotEmpty)
        ? rawGroups
            .whereType<Map<String, dynamic>>()
            .map(CardGroupConfig.fromJson)
            .toList()
        : legacyDefaultCardGroups();

    final rawCards = (data['cards'] as Map<String, dynamic>?) ?? {};
    final cardAssets = PrasangEvent.emptyAssetsFor(groups);
    rawCards.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        final localPath = _localCardPaths[_cacheKey(doc.id, key)];
        cardAssets[key] = CardAsset.fromJson({
          ...value,
          'slot': key,
          'localPath': localPath,
        }, fallbackKey: key);
      }
    });

    // Attach local-only picked files even if no cloud URL exists yet.
    for (final key in cardAssets.keys.toList()) {
      final lp = _localCardPaths[_cacheKey(doc.id, key)];
      if (lp != null && cardAssets[key]!.localPath == null) {
        cardAssets[key] = cardAssets[key]!.copyWith(localPath: lp);
      }
    }

    return PrasangEvent(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Prasang',
      joinCode: (data['joinCode'] as String?) ?? '',
      ownerId: (data['ownerId'] as String?) ?? '',
      isActive: (data['isActive'] as bool?) ?? true,
      messageTemplate: (data['messageTemplate'] as String?) ??
          'Namaste {name}, please accept our warm invitation to our family prasang.',
      cardGroups: groups,
      cardAssets: cardAssets,
      members: _membersByEvent[doc.id] ?? [],
      guests: _guestsByEvent[doc.id] ?? [],
      createdAt: DateTime.tryParse(data['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String _cacheKey(String eventId, String slotKey) => '$eventId|$slotKey';

  Future<void> _saveLocalCardPath(
    String eventId,
    String slotKey,
    String? path,
  ) async {
    final key = _cacheKey(eventId, slotKey);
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

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleSignInInitialized = true;
  }

  Future<String?> signInWithGoogle() async {
    if (!_firebaseReady) {
      return 'Firebase is not connected. Please configure Firebase first.';
    }
    try {
      UserCredential cred;
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.setCustomParameters({'prompt': 'select_account'});
        cred = await _auth.signInWithPopup(provider);
      } else {
        await _ensureGoogleSignInInitialized();
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          return 'Could not get Google ID token. Please try again.';
        }
        final oauthCred = GoogleAuthProvider.credential(idToken: idToken);
        cred = await _auth.signInWithCredential(oauthCred);
      }

      final user = cred.user;
      if (user != null) {
        final userRef = _db.collection('users').doc(user.uid);
        final snap = await userRef.get();
        if (!snap.exists) {
          final displayName = (user.displayName ?? '').trim().isNotEmpty
              ? user.displayName!.trim()
              : (user.email ?? 'User').split('@').first;
          await userRef.set({
            'id': user.uid,
            'name': displayName,
            'email': user.email ?? '',
            'createdAt': DateTime.now().toIso8601String(),
          });
        }
        await _loadUserProfile(user);
        _listenUserEvents(user.uid);
        notifyListeners();
      }
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          e.code == GoogleSignInExceptionCode.providerConfigurationError) {
        return 'Google Sign-In is not fully configured in Firebase yet (enable Google provider & add SHA-1 fingerprint).';
      }
      return e.description ?? 'Google Sign-In failed. Please try again.';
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
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using another sign-in method.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Authentication.';
      case 'popup-closed-by-user':
        return 'Sign-in popup was closed before completing.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }

  Future<void> signOut() async {
    if (_firebaseReady) {
      await _auth.signOut();
    }
    if (!kIsWeb && _googleSignInInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    _currentUser = null;
    _events.clear();
    _membersByEvent.clear();
    _guestsByEvent.clear();
    _membersLoadedEvents.clear();
    _eventErrors.clear();
    _eventsError = null;
    _watchedEventId = null;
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

  Future<PrasangEvent> createEvent(
    String name, {
    List<CardGroupConfig>? cardGroups,
  }) async {
    final user = _currentUser!;
    final eventId = _uuid.v4();
    final now = DateTime.now();
    final joinCode = _generateJoinCode();
    final groups = (cardGroups != null && cardGroups.isNotEmpty)
        ? cardGroups
        : PrasangPreset.engagement.buildGroups();
    final assets = PrasangEvent.emptyAssetsFor(groups);

    final event = PrasangEvent(
      id: eventId,
      name: name.trim(),
      joinCode: joinCode,
      ownerId: user.id,
      cardGroups: groups,
      cardAssets: assets,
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
      final batch = _db.batch();
      batch.set(eventRef, {
        'name': event.name,
        'joinCode': event.joinCode,
        'ownerId': user.id,
        'memberIds': [user.id],
        'isActive': true,
        'messageTemplate': event.messageTemplate,
        'cardGroups': groups.map((g) => g.toJson()).toList(),
        'cards': {
          for (final key in assets.keys)
            key: {
              'slot': key,
              'cloudinaryUrl': null,
              'driveUrl': null,
              'fileName': null,
              'version': 1,
            },
        },
        'createdAt': now.toIso8601String(),
      });
      batch.set(
        eventRef.collection('members').doc(user.id),
        event.members.first.toJson(),
      );
      await batch.commit();
    }

    _membersByEvent[eventId] = event.members;
    _membersLoadedEvents.add(eventId);
    _guestsByEvent[eventId] = [];
    _events.removeWhere((e) => e.id == eventId);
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

  /// Permanently deletes a prasang along with its guests and members.
  Future<void> deleteEvent(String eventId) async {
    if (_watchedEventId == eventId) {
      await _membersSub?.cancel();
      await _guestsSub?.cancel();
      _watchedEventId = null;
    }
    await _eventGuestSubs.remove(eventId)?.cancel();
    await _eventSelfMemberSubs.remove(eventId)?.cancel();

    final eventRef = _db.collection('events').doc(eventId);
    final myUid = _auth.currentUser?.uid ?? _currentUser?.id;

    // 1. Delete guests first
    final guestsSnap = await eventRef.collection('guests').get();
    for (int i = 0; i < guestsSnap.docs.length; i += 400) {
      final batch = _db.batch();
      for (final doc in guestsSnap.docs.skip(i).take(400)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    // 2. Delete other members (keep own member doc so isAdmin(eventId) stays true)
    final membersSnap = await eventRef.collection('members').get();
    final otherMembers =
        membersSnap.docs.where((d) => d.id != myUid).toList();
    for (int i = 0; i < otherMembers.length; i += 400) {
      final batch = _db.batch();
      for (final doc in otherMembers.skip(i).take(400)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    // 3. Delete event document while admin doc is still present
    await eventRef.delete();

    // 4. Best-effort cleanup of own member doc
    if (myUid != null) {
      try {
        await eventRef.collection('members').doc(myUid).delete();
      } catch (_) {}
    }

    _events.removeWhere((e) => e.id == eventId);
    _guestsByEvent.remove(eventId);
    _membersByEvent.remove(eventId);
    _membersLoadedEvents.remove(eventId);
    _eventErrors.remove(eventId);
    notifyListeners();
  }

  Future<void> updateMessageTemplate(String eventId, String template) async {
    await _db
        .collection('events')
        .doc(eventId)
        .update({'messageTemplate': template});
  }

  Future<void> updateCardGroups(
    String eventId,
    List<CardGroupConfig> groups,
  ) async {
    if (_firebaseReady) {
      await _db.collection('events').doc(eventId).update({
        'cardGroups': groups.map((g) => g.toJson()).toList(),
      });
    }
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx != -1) {
      final assets = Map<String, CardAsset>.from(_events[idx].cardAssets);
      for (final g in groups) {
        for (final o in g.options) {
          final key = cardAssetKey(g.id, o.id);
          assets.putIfAbsent(
            key,
            () => CardAsset(
              slotKey: key,
              slot: CardSlot.fromName(key) ?? CardSlot.mainSajode,
            ),
          );
        }
      }
      _events[idx] = _events[idx].copyWith(
        cardGroups: groups,
        cardAssets: assets,
      );
      notifyListeners();
    }
  }

  /// Saves a downloaded or offline card file path locally on this phone only
  /// (never writes to Firestore, so Senders & Managers never hit permission errors).
  Future<void> cacheLocalCardAsset(String eventId, CardAsset asset) async {
    await _saveLocalCardPath(eventId, asset.slotKey, asset.localPath);
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx != -1) {
      final assets = Map<String, CardAsset>.from(_events[idx].cardAssets);
      assets[asset.slotKey] = asset;
      _events[idx] = _events[idx].copyWith(cardAssets: assets);
      notifyListeners();
    }
  }

  Future<void> updateCardAsset(String eventId, CardAsset asset) async {
    // Always store localPath per-phone in SharedPreferences.
    await _saveLocalCardPath(eventId, asset.slotKey, asset.localPath);

    // Sync cloud metadata to Firestore only when cloud fields changed.
    final idx = _events.indexWhere((e) => e.id == eventId);
    final prev = idx != -1 ? _events[idx].cardAssets[asset.slotKey] : null;
    final cloudMetaChanged = prev == null ||
        prev.cloudinaryUrl != asset.cloudinaryUrl ||
        prev.driveUrl != asset.driveUrl ||
        prev.fileName != asset.fileName ||
        prev.version != asset.version;

    if (_firebaseReady && cloudMetaChanged) {
      await _db.collection('events').doc(eventId).update({
        'cards.${asset.slotKey}': {
          'slot': asset.slotKey,
          'cloudinaryUrl': asset.cloudinaryUrl,
          'driveUrl': asset.driveUrl,
          'fileName': asset.fileName,
          'version': asset.version,
        },
      });
    }

    // Update in-memory copy right away for instant UI feedback.
    if (idx != -1) {
      final assets = Map<String, CardAsset>.from(_events[idx].cardAssets);
      assets[asset.slotKey] = asset;
      _events[idx] = _events[idx].copyWith(cardAssets: assets);
      notifyListeners();
    }
  }

  int _nextGuestSortOrder(String eventId) {
    final existing = _guestsByEvent[eventId] ?? const <Guest>[];
    int maxOrder = 0;
    for (final g in existing) {
      if (g.sortOrder > maxOrder) maxOrder = g.sortOrder;
    }
    return maxOrder + 1;
  }

  Future<void> addOrUpdateGuest(String eventId, Guest guest) async {
    final existing = _guestsByEvent[eventId] ?? const <Guest>[];
    final isNew = !existing.any((g) => g.id == guest.id);
    final toSave = (isNew && guest.sortOrder == 0)
        ? guest.copyWith(sortOrder: _nextGuestSortOrder(eventId))
        : guest;
    await _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .doc(toSave.id)
        .set(toSave.toJson());
    if (isNew) {
      unawaited(syncGuestsToGlobal([toSave]));
    }
  }

  Future<void> deleteGuest(String eventId, String guestId) async {
    await _db
        .collection('events')
        .doc(eventId)
        .collection('guests')
        .doc(guestId)
        .delete();
  }

  /// Batch-deletes multiple guests from an event.
  Future<void> deleteGuests(String eventId, Set<String> guestIds) async {
    if (guestIds.isEmpty) return;
    final col = _db.collection('events').doc(eventId).collection('guests');
    final ids = guestIds.toList();
    for (int i = 0; i < ids.length; i += 400) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(400)) {
        batch.delete(col.doc(id));
      }
      await batch.commit();
    }
  }

  Future<void> bulkAssignCards({
    required String eventId,
    required Set<String> guestIds,
    Map<String, String?>? groupUpdates,
    CardType? mainCard,
    CardType? card2,
  }) async {
    final batch = _db.batch();
    final col = _db.collection('events').doc(eventId).collection('guests');
    for (final id in guestIds) {
      final update = <String, dynamic>{};
      if (groupUpdates != null) {
        groupUpdates.forEach((groupId, optionId) {
          if (optionId == null || optionId.isEmpty) {
            update['assignedCards.$groupId'] = FieldValue.delete();
          } else {
            update['assignedCards.$groupId'] = optionId;
          }
          if (groupId == 'main') {
            update['mainCard'] = CardType.fromString(optionId).name;
          }
          if (groupId == 'card2') {
            update['card2'] = CardType.fromString(optionId).name;
          }
        });
      }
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
    final existingMobiles = existing
        .map((g) => Guest.normalizeMobile(g.mobile))
        .where((m) => m.isNotEmpty)
        .toSet();
    final existingNames = existing
        .map((g) => g.name.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();

    final col = _db.collection('events').doc(eventId).collection('guests');
    final baseOrder = _nextGuestSortOrder(eventId);
    final toInsert = <Guest>[];

    for (final g in incoming) {
      final norm = Guest.normalizeMobile(g.mobile);
      final normName = g.name.trim().toLowerCase();
      if (norm.isNotEmpty && existingMobiles.contains(norm)) continue;
      if (norm.isEmpty && existingNames.contains(normName)) continue;
      toInsert.add(g.copyWith(sortOrder: baseOrder + toInsert.length));
      if (norm.isNotEmpty) existingMobiles.add(norm);
      if (normName.isNotEmpty) existingNames.add(normName);
    }

    for (int i = 0; i < toInsert.length; i += 400) {
      final batch = _db.batch();
      for (final g in toInsert.skip(i).take(400)) {
        batch.set(col.doc(g.id), g.toJson());
      }
      await batch.commit();
    }
    if (toInsert.isNotEmpty) {
      unawaited(syncGuestsToGlobal(toInsert));
    }
    return toInsert.length;
  }

  void _listenGlobalContacts(String uid) {
    _contactsSub?.cancel();
    _contactsSub = _db
        .collection('users')
        .doc(uid)
        .collection('contacts')
        .snapshots()
        .listen(
      (snap) {
        _globalContacts
          ..clear()
          ..addAll(
            snap.docs
                .map((d) => GlobalContact.fromJson({...d.data(), 'id': d.id})),
          );
        _globalContacts.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        notifyListeners();
      },
      onError: (_) {},
    );
  }

  int _nextGlobalContactOrder() {
    int maxOrder = 0;
    for (final c in _globalContacts) {
      if (c.sortOrder > maxOrder) maxOrder = c.sortOrder;
    }
    return maxOrder + 1;
  }

  Future<void> addOrUpdateGlobalContact(GlobalContact contact) async {
    final uid = _auth.currentUser?.uid ?? _currentUser?.id;
    if (!_firebaseReady || uid == null) return;
    final isNew = !_globalContacts.any((c) => c.id == contact.id);
    final toSave = (isNew && contact.sortOrder == 0)
        ? contact.copyWith(sortOrder: _nextGlobalContactOrder())
        : contact;
    await _db
        .collection('users')
        .doc(uid)
        .collection('contacts')
        .doc(toSave.id)
        .set(toSave.toJson());
  }

  Future<void> deleteGlobalContact(String contactId) async {
    final uid = _auth.currentUser?.uid ?? _currentUser?.id;
    if (!_firebaseReady || uid == null) return;
    await _db
        .collection('users')
        .doc(uid)
        .collection('contacts')
        .doc(contactId)
        .delete();
  }

  Future<void> deleteGlobalContacts(Set<String> contactIds) async {
    final uid = _auth.currentUser?.uid ?? _currentUser?.id;
    if (!_firebaseReady || uid == null || contactIds.isEmpty) return;
    final col = _db.collection('users').doc(uid).collection('contacts');
    final ids = contactIds.toList();
    for (int i = 0; i < ids.length; i += 400) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(400)) {
        batch.delete(col.doc(id));
      }
      await batch.commit();
    }
  }

  Future<int> importGlobalContacts(List<Guest> incoming) async {
    final uid = _auth.currentUser?.uid ?? _currentUser?.id;
    if (!_firebaseReady || uid == null) return 0;

    final existingMobiles = _globalContacts
        .map((c) => Guest.normalizeMobile(c.mobile))
        .where((m) => m.isNotEmpty)
        .toSet();
    final existingNames = _globalContacts
        .map((c) => c.name.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();

    final col = _db.collection('users').doc(uid).collection('contacts');
    final baseOrder = _nextGlobalContactOrder();
    final toInsert = <GlobalContact>[];

    for (final g in incoming) {
      final norm = Guest.normalizeMobile(g.mobile);
      final normName = g.name.trim().toLowerCase();
      if (norm.isNotEmpty && existingMobiles.contains(norm)) continue;
      if (norm.isEmpty && existingNames.contains(normName)) continue;
      toInsert.add(
        GlobalContact(
          id: _uuid.v4(),
          name: g.name,
          mobile: norm.isEmpty ? g.mobile : norm,
          category: g.category,
          note: g.note,
          sortOrder: baseOrder + toInsert.length,
        ),
      );
      if (norm.isNotEmpty) existingMobiles.add(norm);
      if (normName.isNotEmpty) existingNames.add(normName);
    }

    for (int i = 0; i < toInsert.length; i += 400) {
      final batch = _db.batch();
      for (final c in toInsert.skip(i).take(400)) {
        batch.set(col.doc(c.id), c.toJson());
      }
      await batch.commit();
    }
    return toInsert.length;
  }

  /// Ensures newly added/imported prasang guests are also saved in the global list.
  Future<void> syncGuestsToGlobal(List<Guest> guests) async {
    try {
      await importGlobalContacts(guests);
    } catch (_) {
      // Best-effort sync; never fail the primary prasang action.
    }
  }

  /// Adds selected global contacts to an event, skipping duplicates by mobile.
  Future<int> addGlobalContactsToEvent(
    String eventId,
    List<GlobalContact> selected,
  ) async {
    final existing = _guestsByEvent[eventId] ?? [];
    final existingMobiles = existing
        .map((g) => Guest.normalizeMobile(g.mobile))
        .where((m) => m.isNotEmpty)
        .toSet();
    final existingNames = existing
        .map((g) => g.name.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();

    final col = _db.collection('events').doc(eventId).collection('guests');
    final baseOrder = _nextGuestSortOrder(eventId);
    final toInsert = <Guest>[];

    for (final c in selected) {
      final norm = Guest.normalizeMobile(c.mobile);
      final normName = c.name.trim().toLowerCase();
      if (norm.isNotEmpty && existingMobiles.contains(norm)) continue;
      if (norm.isEmpty && existingNames.contains(normName)) continue;
      toInsert.add(
        Guest(
          id: _uuid.v4(),
          name: c.name,
          mobile: norm.isEmpty ? c.mobile : norm,
          category: c.category,
          note: c.note,
          sortOrder: baseOrder + toInsert.length,
        ),
      );
      if (norm.isNotEmpty) existingMobiles.add(norm);
      if (normName.isNotEmpty) existingNames.add(normName);
    }

    for (int i = 0; i < toInsert.length; i += 400) {
      final batch = _db.batch();
      for (final g in toInsert.skip(i).take(400)) {
        batch.set(col.doc(g.id), g.toJson());
      }
      await batch.commit();
    }
    return toInsert.length;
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
