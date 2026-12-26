import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'game.dart';
import 'game_menu.dart';
import 'player_panel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // Bildschirm bleibt während des Spiels an.
  unawaited(WakelockPlus.enable().catchError((_) {}));
  final game = await Game.load();
  runApp(LifeCounterApp(game: game));
}

class LifeCounterApp extends StatelessWidget {
  const LifeCounterApp({super.key, required this.game});

  final Game game;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LC Life Counter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: GameScreen(game: game),
    );
  }
}

class GameScreen extends StatelessWidget {
  const GameScreen({super.key, required this.game});

  final Game game;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: game,
          builder: (context, _) => Stack(
            children: [
              Positioned.fill(child: _layout(game.playerCount)),
              // Schnelles Rückgängig direkt neben dem Menüknopf, auf der
              // Trennlinie zwischen den Feldern (bei 5/6 Spielern senkrecht).
              if (game.canUndo)
                Center(
                  child: Transform.translate(
                    offset: game.playerCount >= 5 ? const Offset(0, 52) : const Offset(-52, 0),
                    child: FloatingActionButton.small(
                      heroTag: null,
                      tooltip: 'Rückgängig',
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white70,
                      shape: const CircleBorder(side: BorderSide(color: Colors.white24, width: 2)),
                      onPressed: game.undo,
                      child: const Icon(Icons.undo, size: 20),
                    ),
                  ),
                ),
              Center(
                child: FloatingActionButton.small(
                  heroTag: null,
                  tooltip: 'Menü',
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  shape: const CircleBorder(side: BorderSide(color: Colors.white24, width: 2)),
                  onPressed: () => showGameMenu(context, game),
                  child: const Icon(Icons.menu),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ordnet die Felder so an, dass jeder Spieler seine Zahl von seinem
  /// Platz am Tisch aus lesen kann. Das Handy liegt dabei in der Mitte:
  /// oben = gegenüber (180°), linke Spalte = links sitzend, rechte = rechts.
  Widget _layout(int count) {
    Widget panel(int i, int quarterTurns) => Expanded(
          child: RotatedBox(
            quarterTurns: quarterTurns,
            child: PlayerPanel(key: ValueKey(i), game: game, index: i),
          ),
        );
    Widget pair(int left, int right) =>
        Expanded(child: Row(children: [panel(left, 1), panel(right, 3)]));

    return Column(
      children: switch (count) {
        2 => [panel(0, 2), panel(1, 0)],
        3 => [panel(0, 2), pair(1, 2)],
        4 => [pair(0, 1), pair(2, 3)],
        5 => [panel(0, 2), pair(1, 2), pair(3, 4)],
        _ => [pair(0, 1), pair(2, 3), pair(4, 5)],
      },
    );
  }
}
