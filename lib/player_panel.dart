import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game.dart';
import 'player_edit_dialog.dart';

const monarchIcon = Icons.workspace_premium;
const initiativeIcon = Icons.flag;
const poisonIcon = Icons.science;
const energyIcon = Icons.bolt;
const experienceIcon = Icons.auto_awesome;

/// Das Feld eines Spielers: linke Hälfte −1, rechte Hälfte +1,
/// Gedrückthalten zählt in Zehnerschritten.
class PlayerPanel extends StatefulWidget {
  const PlayerPanel({super.key, required this.game, required this.index});

  final Game game;
  final int index;

  @override
  State<PlayerPanel> createState() => _PlayerPanelState();
}

class _PlayerPanelState extends State<PlayerPanel> {
  int _delta = 0;
  Timer? _deltaTimer;
  Timer? _holdTimer;
  bool _showCounters = false;

  Game get game => widget.game;
  Player get player => game.players[widget.index];

  void _change(int delta) {
    game.changeLife(widget.index, delta);
    HapticFeedback.selectionClick();
    setState(() => _delta += delta);
    _deltaTimer?.cancel();
    _deltaTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _delta = 0);
    });
  }

  void _startHold(int sign) {
    _change(10 * sign);
    _holdTimer?.cancel();
    _holdTimer = Timer.periodic(
      const Duration(milliseconds: 600),
      (_) => _change(10 * sign),
    );
  }

  void _stopHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  @override
  void dispose() {
    _deltaTimer?.cancel();
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: game,
      builder: (context, _) {
        final rolls = game.rolls;
        final isStarter = game.starter == widget.index;
        return Padding(
          padding: const EdgeInsets.all(3),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Material(
              color: player.color,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Row(children: [
                    Expanded(child: _tapZone(-1)),
                    Expanded(child: _tapZone(1)),
                  ]),
                  if (player.isOut)
                    const IgnorePointer(
                      child: ColoredBox(color: Color(0x88000000)),
                    ),
                  const IgnorePointer(
                    child: Align(
                      alignment: Alignment(-0.85, 0),
                      child: Icon(Icons.remove, color: Colors.white38, size: 32),
                    ),
                  ),
                  const IgnorePointer(
                    child: Align(
                      alignment: Alignment(0.85, 0),
                      child: Icon(Icons.add, color: Colors.white38, size: 32),
                    ),
                  ),
                  IgnorePointer(child: _centerInfo()),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: IconButton(
                      tooltip: 'Zähler, Name & Farbe',
                      icon: const Icon(Icons.tune),
                      color: Colors.white70,
                      onPressed: () => setState(() => _showCounters = true),
                    ),
                  ),
                  if (isStarter)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.amber, width: 5),
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  if (_showCounters) _countersOverlay(),
                  if (rolls != null && widget.index < rolls.length)
                    _rollOverlay(rolls[widget.index], isStarter),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tapZone(int sign) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _change(sign),
      onLongPressStart: (_) => _startHold(sign),
      onLongPressEnd: (_) => _stopHold(),
      onLongPressCancel: _stopHold,
      child: const SizedBox.expand(),
    );
  }

  Widget _centerInfo() {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest.shortestSide;
      final deltaText = _delta == 0 ? '' : (_delta > 0 ? '+$_delta' : '$_delta');
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                player.name,
                style: TextStyle(color: Colors.white70, fontSize: size * 0.09),
              ),
              Text(
                '${player.life}',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              SizedBox(
                height: size * 0.12,
                child: Text(
                  player.isOut ? 'Ausgeschieden' : deltaText,
                  style: TextStyle(
                    color: player.isOut ? Colors.white70 : Colors.white,
                    fontSize: size * 0.09,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _badges(size),
            ],
          ),
        ),
      );
    });
  }

  /// Kleine Anzeige für alle Zusatzzähler, sobald etwas zählt.
  Widget _badges(double size) {
    final style = TextStyle(color: Colors.white, fontSize: size * 0.08);
    final iconSize = size * 0.09;
    Widget counter(IconData icon, int value) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: iconSize),
          Text(' $value', style: style),
        ]);
    final i = widget.index;
    final items = <Widget>[
      if (game.monarch == i) Icon(monarchIcon, color: Colors.amber, size: iconSize * 1.2),
      if (game.initiative == i) Icon(initiativeIcon, color: Colors.amber, size: iconSize * 1.2),
      if (player.poison > 0) counter(poisonIcon, player.poison),
      if (player.energy > 0) counter(energyIcon, player.energy),
      if (player.experience > 0) counter(experienceIcon, player.experience),
      for (final other in game.activePlayers)
        if (player.commander[other.index] > 0)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: size * 0.07,
              height: size * 0.07,
              decoration: BoxDecoration(
                color: other.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
            Text(' ${player.commander[other.index]}', style: style),
          ]),
    ];
    return SizedBox(
      height: size * 0.11,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            Padding(padding: EdgeInsets.symmetric(horizontal: size * 0.025), child: item),
        ],
      ),
    );
  }

  Widget _countersOverlay() {
    final i = widget.index;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.9),
        padding: const EdgeInsets.only(left: 8),
        child: Column(
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  player.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Name & Farbe',
                icon: const Icon(Icons.edit),
                color: Colors.white,
                onPressed: () => showPlayerEditDialog(context, game, i),
              ),
              IconButton(
                tooltip: 'Fertig',
                icon: const Icon(Icons.check),
                color: Colors.white,
                onPressed: () => setState(() => _showCounters = false),
              ),
            ]),
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final columns = (constraints.maxWidth / 140).floor().clamp(1, 4);
                return GridView(
                  padding: const EdgeInsets.only(right: 8, bottom: 6),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: 74,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  children: [
                    _counterTile(
                      leading: const Icon(poisonIcon, color: Colors.white70, size: 14),
                      label: 'Gift',
                      value: player.poison,
                      onChange: (d) => game.changePoison(i, d),
                    ),
                    for (final other in game.activePlayers)
                      if (other.index != i)
                        _counterTile(
                          leading: CircleAvatar(radius: 6, backgroundColor: other.color),
                          label: 'Cmd. ${other.name}',
                          value: player.commander[other.index],
                          onChange: (d) => game.changeCommander(i, other.index, d),
                        ),
                    _counterTile(
                      leading: const Icon(energyIcon, color: Colors.white70, size: 14),
                      label: 'Energie',
                      value: player.energy,
                      onChange: (d) => game.changeEnergy(i, d),
                    ),
                    _counterTile(
                      leading: const Icon(experienceIcon, color: Colors.white70, size: 14),
                      label: 'Erfahrung',
                      value: player.experience,
                      onChange: (d) => game.changeExperience(i, d),
                    ),
                    _toggleTile(
                      icon: monarchIcon,
                      label: 'Monarch',
                      active: game.monarch == i,
                      onTap: () => game.toggleMonarch(i),
                    ),
                    _toggleTile(
                      icon: initiativeIcon,
                      label: 'Initiative',
                      active: game.initiative == i,
                      onTap: () => game.toggleInitiative(i),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counterTile({
    required Widget leading,
    required String label,
    required int value,
    required void Function(int) onChange,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            leading,
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_circle_outline),
              color: Colors.white,
              onPressed: () => onChange(-1),
            ),
            Text('$value',
                style: const TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add_circle_outline),
              color: Colors.white,
              onPressed: () => onChange(1),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _toggleTile({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Material(
      color: active ? Colors.amber.withValues(alpha: 0.25) : Colors.white10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: active ? Colors.amber : Colors.transparent, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: active ? Colors.amber : Colors.white54, size: 26),
            const SizedBox(height: 4),
            Text(
              active ? '$label ✓' : label,
              style: TextStyle(color: active ? Colors.amber : Colors.white70, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rollOverlay(int roll, bool isStarter) {
    return Positioned.fill(
      child: GestureDetector(
        onTap: game.clearRolls,
        child: Container(
          color: Colors.black.withValues(alpha: 0.85),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('W20', style: TextStyle(color: Colors.white70, fontSize: 18)),
              Text('$roll',
                  style: TextStyle(
                      color: isStarter ? Colors.amber : Colors.white,
                      fontSize: 64,
                      fontWeight: FontWeight.w800)),
              if (isStarter)
                const Text('Du beginnst!',
                    style: TextStyle(
                        color: Colors.amber, fontSize: 20, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
  }
}
