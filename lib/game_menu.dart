import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'game.dart';
import 'history_screen.dart';

final _random = Random();

Future<void> showGameMenu(BuildContext context, Game game) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => AnimatedBuilder(
      animation: game,
      builder: (context, _) {
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.undo),
                      label: const Text('Rückgängig'),
                      onPressed: game.canUndo ? game.undo : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.history),
                      label: const Text('Verlauf'),
                      onPressed: () {
                        final navigator = Navigator.of(sheetContext);
                        navigator.pop();
                        navigator.push(
                          MaterialPageRoute<void>(builder: (_) => HistoryScreen(game: game)),
                        );
                      },
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                Text('Spieler', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (var n = 2; n <= maxPlayers; n++)
                      ButtonSegment(value: n, label: Text('$n')),
                  ],
                  selected: {game.playerCount},
                  onSelectionChanged: (s) => game.setPlayerCount(s.first),
                ),
                const SizedBox(height: 16),
                Text('Startleben', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 20, label: Text('20')),
                    ButtonSegment(value: 30, label: Text('30')),
                    ButtonSegment(value: 40, label: Text('40')),
                  ],
                  selected: {game.startLife},
                  onSelectionChanged: (s) => game.setStartLife(s.first),
                ),
                const SizedBox(height: 6),
                Text(
                  '20 Standard · 30 Brawl · 40 Commander. Ändern startet ein neues Spiel.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Neues Spiel'),
                  onPressed: () {
                    game.newGame();
                    Navigator.pop(sheetContext);
                  },
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.casino),
                  label: const Text('Wer beginnt?'),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    game.rollForStart();
                  },
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _showRoll(context, 'W6', '${_random.nextInt(6) + 1}'),
                      child: const Text('W6'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _showRoll(context, 'W20', '${_random.nextInt(20) + 1}'),
                      child: const Text('W20'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _showRoll(
                          context, 'Münzwurf', _random.nextBool() ? 'Kopf' : 'Zahl'),
                      child: const Text('Münze'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    ),
  );
}

void _showRoll(BuildContext context, String title, String result) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, textAlign: TextAlign.center),
      content: Text(
        result,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
      ],
    ),
  );
}
