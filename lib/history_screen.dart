import 'package:material_ui/material_ui.dart';

import 'game.dart';
import 'player_panel.dart';

/// Verlauf aller Änderungen, neueste oben. Der oberste Eintrag lässt sich
/// rückgängig machen.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.game});

  final Game game;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: game,
      builder: (context, _) {
        final entries = game.history.reversed.toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Verlauf'),
            actions: [
              IconButton(
                tooltip: 'Rückgängig',
                icon: const Icon(Icons.undo),
                onPressed: game.canUndo ? game.undo : null,
              ),
            ],
          ),
          body: entries.isEmpty
              ? const Center(child: Text('Noch keine Änderungen in diesem Spiel.'))
              : ListView.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) => _tile(context, entries[i], latest: i == 0),
                ),
        );
      },
    );
  }

  Widget _tile(BuildContext context, HistoryEntry e, {required bool latest}) {
    String two(int n) => n.toString().padLeft(2, '0');
    final time = '${two(e.time.hour)}:${two(e.time.minute)}';
    if (e.kind == CounterKind.newGame) {
      return ListTile(
        leading: const Icon(Icons.refresh),
        title: const Text('Neues Spiel', style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${e.delta} Spieler · ${e.value} Leben · $time'),
      );
    }
    final player = game.players[e.player];
    final signed = e.delta > 0 ? '+${e.delta}' : '${e.delta}';
    final (IconData icon, String text) = switch (e.kind) {
      CounterKind.life => (Icons.favorite, 'Leben $signed  →  ${e.value}'),
      CounterKind.poison => (poisonIcon, 'Gift $signed  →  ${e.value}'),
      CounterKind.energy => (energyIcon, 'Energie $signed  →  ${e.value}'),
      CounterKind.experience => (experienceIcon, 'Erfahrung $signed  →  ${e.value}'),
      CounterKind.commander => (
          Icons.shield,
          'Commander-Schaden von ${game.players[e.source!].name} $signed  →  ${e.value}'
              ' (Leben ${e.lifeAfter})'
        ),
      CounterKind.monarch =>
        (monarchIcon, e.value == 1 ? 'wird Monarch' : 'gibt den Monarchen ab'),
      CounterKind.initiative =>
        (initiativeIcon, e.value == 1 ? 'übernimmt die Initiative' : 'gibt die Initiative ab'),
      CounterKind.newGame => (Icons.refresh, ''),
    };
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: player.color,
        child: Icon(icon, color: Colors.white, size: 20),
      ),
      title: Text(player.name),
      subtitle: Text('$text · $time'),
      trailing: latest
          ? TextButton.icon(
              onPressed: game.undo,
              icon: const Icon(Icons.undo, size: 18),
              label: const Text('Rückgängig'),
            )
          : null,
    );
  }
}
