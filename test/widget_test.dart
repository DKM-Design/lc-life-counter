import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lc_life_counter/game.dart';
import 'package:lc_life_counter/main.dart';
import 'package:lc_life_counter/player_panel.dart';

void main() {
  testWidgets('Tippen links/rechts ändert die Lebenspunkte', (tester) async {
    final game = Game();
    await tester.pumpWidget(LifeCounterApp(game: game));
    expect(find.text('20'), findsNWidgets(2));

    // Spieler 2 sitzt unten und ist nicht gedreht.
    final rect = tester.getRect(find.byType(PlayerPanel).last);
    await tester.tapAt(Offset(rect.right - 40, rect.center.dy));
    await tester.pump();
    expect(game.players[1].life, 21);
    expect(find.text('+1'), findsOneWidget);

    await tester.tapAt(Offset(rect.left + 40, rect.center.dy));
    await tester.tapAt(Offset(rect.left + 40, rect.center.dy));
    await tester.pump();
    expect(game.players[1].life, 19);
    expect(game.players[0].life, 20);

    // Änderungsanzeige verschwindet nach 2 Sekunden.
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('-1'), findsNothing);
  });

  testWidgets('Alle Spielerzahlen lassen sich ohne Layoutfehler darstellen',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final game = Game();
    await tester.pumpWidget(LifeCounterApp(game: game));
    for (var n = 2; n <= maxPlayers; n++) {
      game.setPlayerCount(n);
      await tester.pump();
      expect(find.byType(PlayerPanel), findsNWidgets(n));
    }
  });

  test('Commander-Schaden kostet Leben, 21 lässt ausscheiden', () {
    final game = Game()..setStartLife(40);
    game.changeCommander(0, 1, 5);
    expect(game.players[0].life, 35);
    expect(game.players[0].commander[1], 5);
    game.changeCommander(0, 1, 16);
    expect(game.players[0].isOut, isTrue);
    game.changeCommander(0, 1, -30);
    expect(game.players[0].commander[1], 0);
    expect(game.players[0].life, 40);
  });

  test('Wer beginnt: genau ein Spieler mit dem höchsten Wurf', () {
    final game = Game()..setPlayerCount(4);
    for (var i = 0; i < 50; i++) {
      game.rollForStart();
      final rolls = game.rolls!;
      final best = rolls.reduce((a, b) => a > b ? a : b);
      expect(rolls.where((r) => r == best).length, 1);
      expect(rolls[game.starter!], best);
    }
    game.dispose();
  });

  test('Schnelle Taps werden zu einem Verlaufseintrag zusammengefasst', () {
    final game = Game();
    game.changeLife(0, -1);
    game.changeLife(0, -1);
    game.changeLife(0, -1);
    game.changeLife(1, 2);
    expect(game.history.length, 2);
    expect(game.history.first.delta, -3);
    expect(game.history.first.value, 17);
  });

  test('Rückgängig stellt den Stand vor dem letzten Schritt wieder her', () {
    final game = Game()..setStartLife(40);
    game.changeLife(0, -5);
    game.changeCommander(1, 0, 4);
    game.toggleMonarch(1);
    expect(game.monarch, 1);

    game.undo();
    expect(game.monarch, isNull);
    game.undo();
    expect(game.players[1].life, 40);
    expect(game.players[1].commander[0], 0);
    game.undo();
    expect(game.players[0].life, 40);
  });

  test('Neues Spiel lässt sich rückgängig machen, Namen bleiben', () {
    final game = Game();
    game.setAppearance(0, name: '  Anna ', colorIndex: 7);
    game.changeLife(0, -12);
    game.setPlayerCount(4);
    game.setStartLife(40);
    expect(game.players[0].life, 40);
    expect(game.players[0].name, 'Anna');

    game.undo(); // beide Neustarts sind ein Schritt
    expect(game.playerCount, 2);
    expect(game.startLife, 20);
    expect(game.players[0].life, 8);
    expect(game.players[0].colorIndex, 7);
  });

  test('Monarch und Initiative hat immer nur ein Spieler', () {
    final game = Game()..setPlayerCount(3);
    game.toggleMonarch(0);
    game.toggleMonarch(2);
    expect(game.monarch, 2);
    game.toggleInitiative(1);
    game.toggleInitiative(1);
    expect(game.initiative, isNull);
  });

  test('Zähler werden nicht negativ, Energie und Erfahrung zählen', () {
    final game = Game();
    game.changePoison(0, -1);
    expect(game.players[0].poison, 0);
    expect(game.history, isEmpty);
    game.changeEnergy(0, 3);
    game.changeExperience(0, 2);
    expect(game.players[0].energy, 3);
    expect(game.players[0].experience, 2);
  });

  test('Spielstand übersteht Speichern und Laden', () {
    final game = Game()..setPlayerCount(4);
    game.setAppearance(2, name: 'Ben', colorIndex: 9);
    game.changeCommander(2, 3, 6);
    game.toggleInitiative(3);
    final json = jsonDecode(jsonEncode(game.toJson())) as Map<String, dynamic>;

    final loaded = Game()..loadJsonForTest(json);
    expect(loaded.playerCount, 4);
    expect(loaded.players[2].name, 'Ben');
    expect(loaded.players[2].colorIndex, 9);
    expect(loaded.players[2].commander[3], 6);
    expect(loaded.initiative, 3);
    expect(loaded.history.length, game.history.length);
    loaded.undo();
    expect(loaded.initiative, isNull);
  });

  testWidgets('Rückgängig-Knopf erscheint nach einer Änderung', (tester) async {
    final game = Game();
    await tester.pumpWidget(LifeCounterApp(game: game));
    expect(find.byTooltip('Rückgängig'), findsNothing);
    game.changeLife(0, -4);
    await tester.pump();
    await tester.tap(find.byTooltip('Rückgängig'));
    await tester.pump();
    expect(game.players[0].life, 20);
    expect(find.byTooltip('Rückgängig'), findsNothing);
  });
}
