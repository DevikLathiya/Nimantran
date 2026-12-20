import 'package:flutter_test/flutter_test.dart';
import 'package:nimantran/main.dart';
import 'package:nimantran/models/models.dart';
import 'package:nimantran/services/card_service.dart';
import 'package:nimantran/state/app_store.dart';
import 'package:provider/provider.dart';

void main() {
  test('Google Drive link converts to direct download URL', () {
    const shareUrl =
        'https://drive.google.com/file/d/1aBcDeFgHiJkLmNoPqRsTuVwXyZ/view?usp=sharing';
    expect(
      CardService.toGoogleDriveDirectUrl(shareUrl),
      'https://drive.google.com/uc?export=download&id=1aBcDeFgHiJkLmNoPqRsTuVwXyZ',
    );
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
}
