import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimantran/main.dart';
import 'package:nimantran/models/models.dart';
import 'package:nimantran/screens/auth_screen.dart';
import 'package:nimantran/services/card_service.dart';
import 'package:nimantran/services/gujarati_search.dart';
import 'package:nimantran/state/app_store.dart';
import 'package:provider/provider.dart';

void main() {
  test('Google Drive link converts to direct download URL', () {
    const shareUrl =
        'https://drive.google.com/file/d/1aBcDeFgHiJkLmNoPqRsTuVwXyZ/view?usp=sharing';
    expect(
      CardService.toGoogleDriveDirectUrl(shareUrl),
      'https://drive.usercontent.google.com/download?id=1aBcDeFgHiJkLmNoPqRsTuVwXyZ&export=download&confirm=t',
    );
  });

  test('CardService detects real file extensions from magic bytes', () {
    expect(CardService.detectExtensionFromBytes([0x25, 0x50, 0x44, 0x46]), '.pdf');
    expect(CardService.detectExtensionFromBytes([0x89, 0x50, 0x4E, 0x47]), '.png');
    expect(CardService.detectExtensionFromBytes([0xFF, 0xD8, 0xFF, 0xE0]), '.jpg');
    expect(CardService.looksLikeHtml('<!DOCTYPE html><html>'.codeUnits), isTrue);
    expect(CardService.looksLikeHtml([0xFF, 0xD8, 0xFF, 0xE0]), isFalse);
  });

  test('Guest requiredCardSlots returns exact 1 or 2 slots', () {
    const g = Guest(
      id: '1',
      name: 'Rameshbhai',
      mobile: '9876543210',
      mainCard: CardType.sajode,
      card2: CardType.sarvo,
    );
    expect(g.requiredCardSlots, [CardSlot.mainSajode, CardSlot.card2Sarvo]);
  });

  testWidgets('NimantranApp mounts cleanly', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(),
        child: const NimantranApp(),
      ),
    );
    expect(find.byType(NimantranApp), findsOneWidget);
  });

  testWidgets('AuthScreen prioritizes Google Sign-In over email/password',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(),
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Use email & password instead'), findsOneWidget);

    await tester.tap(find.text('Use email & password instead'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account with Email'), findsOneWidget);
  });

  test('GujaratiSearch matches Gujarati names with English queries', () {
    expect(GujaratiSearch.matchesAny(['જયેશ તેજાની'], 'jayesh'), isTrue);
    expect(GujaratiSearch.matchesAny(['જયેશ તેજાની'], 'tejani'), isTrue);
    expect(GujaratiSearch.matchesAny(['જયેશ તેજાની'], 'jayesh tejani'), isTrue);
    expect(GujaratiSearch.matchesAny(['રમેશભાઈ પટેલ'], 'rameshbhai'), isTrue);
    expect(GujaratiSearch.matchesAny(['રમેશભાઈ પટેલ'], 'patel'), isTrue);
    expect(GujaratiSearch.matchesAny(['પ્રીતિ'], 'preeti'), isTrue);
    expect(GujaratiSearch.matchesAny(['વિજય'], 'wijay'), isTrue);
    expect(GujaratiSearch.matchesAny(['ધર્મેશ'], 'dharmesh'), isTrue);
    expect(GujaratiSearch.matchesAny(['અક્ષય'], 'akshay'), isTrue);
    expect(GujaratiSearch.matchesAny(['કૃષ્ણ'], 'krishna'), isTrue);
    expect(GujaratiSearch.matchesAny(['કૃષ્ણ'], 'krushna'), isTrue);
    expect(GujaratiSearch.matchesAny(['જ્ઞાન'], 'gyan'), isTrue);
    // Reverse: Gujarati query against English name
    expect(GujaratiSearch.matchesAny(['Jayesh Tejani'], 'જયેશ'), isTrue);
    // Non-match
    expect(GujaratiSearch.matchesAny(['જયેશ તેજાની'], 'mahesh'), isFalse);
  });

  test('Guest.normalizeMobile & validateMobile handle +91, 0, spaces, and limits', () {
    expect(Guest.normalizeMobile('9876543210'), '9876543210');
    expect(Guest.normalizeMobile('+91 98765 43210'), '9876543210');
    expect(Guest.normalizeMobile('+91-98765-43210'), '9876543210');
    expect(Guest.normalizeMobile('0091 98765 43210'), '9876543210');
    expect(Guest.normalizeMobile('091 98765 43210'), '9876543210');
    expect(Guest.normalizeMobile('09876543210'), '9876543210');
    expect(Guest.normalizeMobile('\u200E+91\u00A098765\u00A043210'), '9876543210');
    expect(Guest.normalizeMobile('૯૮૭૬૫૪૩૨૧૦'), '9876543210');

    expect(Guest.validateMobile('+91 98765 43210'), isNull);
    expect(Guest.validateMobile('9876543210'), isNull);
    expect(Guest.validateMobile(''), isNotNull);
    expect(Guest.validateMobile('98765'), isNotNull);
    expect(Guest.validateMobile('98765432101'), isNotNull);
    expect(Guest.validateMobile('1234567890'), isNotNull);
  });

  test('Dynamic card presets resolve cards accurately', () {
    // General: 1 single card is auto-included for every guest
    final generalGroups = PrasangPreset.general.buildGroups();
    const g = Guest(id: '1', name: 'A', mobile: '9876543210');
    expect(g.resolveCards(generalGroups).length, 1);

    // Engagement: 1 group with 2 options (Sajode/Sarvo)
    final engGroups = PrasangPreset.engagement.buildGroups();
    expect(g.resolveCards(engGroups), isEmpty);
    final gEng = g.withGroupOption('engagement', 'sajode');
    expect(gEng.resolveCards(engGroups).single.key, 'engagement__sajode');

    // Marriage Separate: Kankotri + Ganesh Notru
    final sepGroups = PrasangPreset.marriageSeparate.buildGroups();
    final gSep = g
        .withGroupOption('kankotri', 'sarvo')
        .withGroupOption('ganesh_notru', 'sajode');
    expect(gSep.resolveCards(sepGroups).length, 2);

    // Marriage Combined: 1 group with 5 options
    final combGroups = PrasangPreset.marriageCombined.buildGroups();
    expect(combGroups.single.options.length, 5);
    final gComb = g.withGroupOption('kankotri', 'k_sarvo_gn_sajode');
    expect(gComb.resolveCards(combGroups).single.option.label,
        'Kankotri Sarvo + Ganesh Notru Sajode');

    // Legacy fallback preserves existing mainSajode / card2Sarvo keys
    final legacy = legacyDefaultCardGroups();
    const gLegacy = Guest(
      id: '2',
      name: 'B',
      mobile: '9876543210',
      mainCard: CardType.sajode,
      card2: CardType.sarvo,
    );
    expect(
      gLegacy.resolveCards(legacy).map((e) => e.key).toList(),
      ['mainSajode', 'card2Sarvo'],
    );
  });
}
