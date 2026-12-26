import 'package:material_ui/material_ui.dart';

import 'game.dart';

/// Dialog zum Ändern von Name und Farbe eines Spielers.
/// Beides bleibt auch bei „Neues Spiel“ erhalten.
Future<void> showPlayerEditDialog(BuildContext context, Game game, int index) {
  final player = game.players[index];
  final controller = TextEditingController(text: player.customName);
  var colorIndex = player.colorIndex;

  void save(BuildContext dialogContext) {
    game.setAppearance(index, name: controller.text, colorIndex: colorIndex);
    Navigator.pop(dialogContext);
  }

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('Spieler ${index + 1}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 16,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: 'Spieler ${index + 1}',
                ),
                onSubmitted: (_) => save(dialogContext),
              ),
              const SizedBox(height: 8),
              const Text('Farbe'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var c = 0; c < playerColors.length; c++)
                    Semantics(
                      label: 'Farbe ${c + 1}',
                      selected: c == colorIndex,
                      button: true,
                      child: GestureDetector(
                        onTap: () => setState(() => colorIndex = c),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: playerColors[c],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c == colorIndex ? Colors.white : Colors.white24,
                              width: c == colorIndex ? 3 : 1,
                            ),
                          ),
                          child: c == colorIndex
                              ? const Icon(Icons.check, color: Colors.white, size: 22)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => save(dialogContext),
            child: const Text('Speichern'),
          ),
        ],
      ),
    ),
  ).whenComplete(controller.dispose);
}
