import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const maxPlayers = 6;
const maxHistory = 150;

/// Zeitfenster, in dem mehrere Taps auf denselben Zähler zu einem
/// Verlaufseintrag (und einem Rückgängig-Schritt) zusammengefasst werden.
const mergeWindow = Duration(seconds: 3);

const playerColors = <Color>[
  Color(0xFF8E3B46), // Rot
  Color(0xFF2E6F95), // Blau
  Color(0xFF3C7A4A), // Grün
  Color(0xFF6D4C8F), // Violett
  Color(0xFFB0741C), // Ocker
  Color(0xFF4A5563), // Schiefer
  Color(0xFFB04A7A), // Pink
  Color(0xFF1F7A7A), // Petrol
  Color(0xFF7A5A3A), // Braun
  Color(0xFF3F4FA0), // Indigo
  Color(0xFF5E7D25), // Oliv
  Color(0xFF26262B), // Schwarz
];

/// Lebenspunkte, auf die man zu Spielbeginn wählen kann.
const startLifeOptions = <int>[20, 30, 40];

enum CounterKind {
  life,
  poison,
  commander,
  energy,
  experience,
  monarch,
  initiative,
  newGame,
}

class Player {
  Player(this.index) : colorIndex = index;

  final int index;
  String customName = '';
  int colorIndex;

  int life = 20;
  int poison = 0;
  int energy = 0;
  int experience = 0;

  /// Commander-Schaden, den dieser Spieler von Spieler [i] erhalten hat.
  final List<int> commander = List.filled(maxPlayers, 0);

  String get name =>
      customName.trim().isEmpty ? 'Spieler ${index + 1}' : customName.trim();
  Color get color => playerColors[colorIndex % playerColors.length];

  /// Ausgeschieden: 0 Leben, 10 Giftmarken oder 21 Commander-Schaden
  /// von einem einzelnen Commander.
  bool get isOut => life <= 0 || poison >= 10 || commander.any((d) => d >= 21);

  void reset(int startLife) {
    life = startLife;
    poison = 0;
    energy = 0;
    experience = 0;
    commander.fillRange(0, maxPlayers, 0);
  }

  /// Spielstand (ohne Name und Farbe, die bleiben über Spiele hinweg).
  Map<String, dynamic> stateJson() => {
        'life': life,
        'poison': poison,
        'energy': energy,
        'experience': experience,
        'commander': List<int>.of(commander),
      };

  void loadState(Map<String, dynamic> json) {
    life = json['life'] as int;
    poison = json['poison'] as int? ?? 0;
    energy = json['energy'] as int? ?? 0;
    experience = json['experience'] as int? ?? 0;
    final c = (json['commander'] as List).cast<int>();
    for (var i = 0; i < maxPlayers; i++) {
      commander[i] = i < c.length ? c[i] : 0;
    }
  }
}

/// Ein Eintrag im Verlauf. Er merkt sich den kompletten Spielstand von
/// davor, damit „Rückgängig“ ihn exakt wiederherstellen kann.
class HistoryEntry {
  HistoryEntry({
    required this.kind,
    required this.player,
    required this.snapshot,
    required this.time,
    this.source,
  });

  final CounterKind kind;

  /// Betroffener Spieler, -1 bei „Neues Spiel“.
  final int player;

  /// Bei Commander-Schaden: von welchem Spieler.
  final int? source;
  final Map<String, dynamic> snapshot;
  DateTime time;

  /// Summe der Änderung (bei Neues Spiel: Spielerzahl).
  int delta = 0;

  /// Wert nach der Änderung (bei Neues Spiel: Startleben,
  /// bei Monarch/Initiative: 1 = erhalten, 0 = abgegeben).
  int value = 0;

  /// Leben nach Commander-Schaden.
  int? lifeAfter;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'player': player,
        'source': source,
        'snapshot': snapshot,
        'time': time.millisecondsSinceEpoch,
        'delta': delta,
        'value': value,
        'lifeAfter': lifeAfter,
      };

  static HistoryEntry fromJson(Map<String, dynamic> json) => HistoryEntry(
        kind: CounterKind.values.byName(json['kind'] as String),
        player: json['player'] as int,
        source: json['source'] as int?,
        snapshot: (json['snapshot'] as Map).cast<String, dynamic>(),
        time: DateTime.fromMillisecondsSinceEpoch(json['time'] as int),
      )
        ..delta = json['delta'] as int
        ..value = json['value'] as int
        ..lifeAfter = json['lifeAfter'] as int?;
}

/// Der komplette Spielstand. Änderungen werden automatisch gespeichert,
/// damit nichts verloren geht, wenn die App geschlossen wird.
class Game extends ChangeNotifier {
  Game({this._prefs}) {
    for (final p in players) {
      p.reset(startLife);
    }
  }

  static const _storageKey = 'game_v1';

  final SharedPreferences? _prefs;
  final _random = Random();
  Timer? _rollTimer;
  Timer? _saveTimer;

  int playerCount = 2;
  int startLife = 20;
  final List<Player> players = List.generate(maxPlayers, Player.new);
  int? monarch;
  int? initiative;
  final List<HistoryEntry> history = [];

  /// W20-Wurf je Spieler bei „Wer beginnt?“ (null = nicht sichtbar).
  List<int>? rolls;
  int? starter;

  static Future<Game> load() async {
    final prefs = await SharedPreferences.getInstance();
    final game = Game(prefs: prefs);
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        game._loadJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        game.newGame();
        game.history.clear();
      }
    }
    return game;
  }

  List<Player> get activePlayers => players.sublist(0, playerCount);

  // ---------------------------------------------------------------- Zähler

  void changeLife(int player, int delta) =>
      _adjust(CounterKind.life, player, delta);
  void changePoison(int player, int delta) =>
      _adjust(CounterKind.poison, player, delta);
  void changeEnergy(int player, int delta) =>
      _adjust(CounterKind.energy, player, delta);
  void changeExperience(int player, int delta) =>
      _adjust(CounterKind.experience, player, delta);

  /// Commander-Schaden ist gleichzeitig Lebensverlust.
  void changeCommander(int target, int source, int delta) =>
      _adjust(CounterKind.commander, target, delta, source: source);

  int _get(Player p, CounterKind kind, int? source) => switch (kind) {
        CounterKind.life => p.life,
        CounterKind.poison => p.poison,
        CounterKind.energy => p.energy,
        CounterKind.experience => p.experience,
        CounterKind.commander => p.commander[source!],
        _ => 0,
      };

  void _set(Player p, CounterKind kind, int? source, int value) {
    switch (kind) {
      case CounterKind.life:
        p.life = value;
      case CounterKind.poison:
        p.poison = value;
      case CounterKind.energy:
        p.energy = value;
      case CounterKind.experience:
        p.experience = value;
      case CounterKind.commander:
        p.commander[source!] = value;
      default:
        break;
    }
  }

  void _adjust(CounterKind kind, int player, int delta, {int? source}) {
    final p = players[player];
    final before = _get(p, kind, source);
    // Leben darf negativ werden, alle anderen Zähler nicht.
    final after = kind == CounterKind.life ? before + delta : max(0, before + delta);
    if (after == before) return;
    final entry = _entryFor(kind, player, source: source);
    _set(p, kind, source, after);
    if (kind == CounterKind.commander) p.life -= after - before;
    entry
      ..delta += after - before
      ..value = after
      ..lifeAfter = p.life;
    _changed();
  }

  /// Es kann immer nur einen Monarchen geben. Nochmal tippen gibt ihn ab.
  void toggleMonarch(int player) {
    final entry = _entryFor(CounterKind.monarch, player);
    monarch = monarch == player ? null : player;
    entry.value = monarch == player ? 1 : 0;
    _changed();
  }

  /// Wie Monarch: nur ein Spieler hat die Initiative.
  void toggleInitiative(int player) {
    final entry = _entryFor(CounterKind.initiative, player);
    initiative = initiative == player ? null : player;
    entry.value = initiative == player ? 1 : 0;
    _changed();
  }

  // ------------------------------------------------------- Name und Farbe

  void setAppearance(int player, {required String name, required int colorIndex}) {
    players[player]
      ..customName = name.trim()
      ..colorIndex = colorIndex;
    _changed();
  }

  // ------------------------------------------------------------ Spielablauf

  void newGame({int? playerCount, int? startLife}) {
    final last = history.isEmpty ? null : history.last;
    // Mehrere Neustarts hintereinander (z. B. erst Spielerzahl, dann
    // Startleben ändern) sind ein Schritt: Rückgängig springt vor alle zurück.
    // Der Schnappschuss entsteht vor dem Ändern von Spielerzahl/Startleben.
    final entry = last != null && last.kind == CounterKind.newGame
        ? (last..time = DateTime.now())
        : _newEntry(CounterKind.newGame, -1);
    if (playerCount != null) this.playerCount = playerCount;
    if (startLife != null) this.startLife = startLife;
    for (final p in players) {
      p.reset(this.startLife);
    }
    monarch = null;
    initiative = null;
    entry
      ..delta = this.playerCount
      ..value = this.startLife;
    _clearRolls();
    _changed();
  }

  void setPlayerCount(int count) => newGame(playerCount: count);

  void setStartLife(int life) => newGame(startLife: life);

  // ------------------------------------------------- Verlauf / Rückgängig

  bool get canUndo => history.isNotEmpty;

  void undo() {
    if (history.isEmpty) return;
    _restore(history.removeLast().snapshot);
    _clearRolls();
    _changed();
  }

  HistoryEntry _entryFor(CounterKind kind, int player, {int? source}) {
    final now = DateTime.now();
    final last = history.isEmpty ? null : history.last;
    final mergeable = kind != CounterKind.monarch &&
        kind != CounterKind.initiative &&
        kind != CounterKind.newGame;
    if (mergeable &&
        last != null &&
        last.kind == kind &&
        last.player == player &&
        last.source == source &&
        now.difference(last.time) < mergeWindow) {
      last.time = now;
      return last;
    }
    return _newEntry(kind, player, source: source);
  }

  HistoryEntry _newEntry(CounterKind kind, int player, {int? source}) {
    final entry = HistoryEntry(
      kind: kind,
      player: player,
      source: source,
      snapshot: _snapshot(),
      time: DateTime.now(),
    );
    history.add(entry);
    if (history.length > maxHistory) history.removeAt(0);
    return entry;
  }

  Map<String, dynamic> _snapshot() => {
        'playerCount': playerCount,
        'startLife': startLife,
        'monarch': monarch,
        'initiative': initiative,
        'players': [for (final p in players) p.stateJson()],
      };

  void _restore(Map<String, dynamic> s) {
    playerCount = (s['playerCount'] as int).clamp(2, maxPlayers);
    startLife = s['startLife'] as int;
    monarch = s['monarch'] as int?;
    initiative = s['initiative'] as int?;
    final ps = s['players'] as List;
    for (var i = 0; i < ps.length && i < maxPlayers; i++) {
      players[i].loadState((ps[i] as Map).cast<String, dynamic>());
    }
  }

  // ---------------------------------------------------------- Würfeln

  /// Jeder würfelt einen W20, bei Gleichstand an der Spitze wird neu gewürfelt.
  void rollForStart() {
    late List<int> result;
    late int best;
    do {
      result = List.generate(playerCount, (_) => _random.nextInt(20) + 1);
      best = result.reduce(max);
    } while (result.where((r) => r == best).length > 1);
    rolls = result;
    starter = result.indexOf(best);
    _rollTimer?.cancel();
    _rollTimer = Timer(const Duration(seconds: 6), clearRolls);
    notifyListeners();
  }

  void clearRolls() {
    _clearRolls();
    notifyListeners();
  }

  void _clearRolls() {
    _rollTimer?.cancel();
    rolls = null;
    starter = null;
  }

  // -------------------------------------------------------- Speichern

  Map<String, dynamic> toJson() => {
        ..._snapshot(),
        'appearance': [
          for (final p in players) {'name': p.customName, 'color': p.colorIndex},
        ],
        'history': [for (final e in history) e.toJson()],
      };

  @visibleForTesting
  void loadJsonForTest(Map<String, dynamic> json) => _loadJson(json);

  void _loadJson(Map<String, dynamic> json) {
    _restore(json);
    final looks = json['appearance'] as List?;
    if (looks != null) {
      for (var i = 0; i < looks.length && i < maxPlayers; i++) {
        final l = (looks[i] as Map).cast<String, dynamic>();
        players[i]
          ..customName = l['name'] as String? ?? ''
          ..colorIndex = l['color'] as int? ?? i;
      }
    }
    final h = json['history'] as List?;
    if (h != null) {
      history
        ..clear()
        ..addAll(h.map((e) => HistoryEntry.fromJson((e as Map).cast<String, dynamic>())));
    }
  }

  void _changed() {
    notifyListeners();
    final prefs = _prefs;
    if (prefs == null) return;
    // Kurz sammeln, damit schnelles Tippen nicht bei jedem Tap schreibt.
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      prefs.setString(_storageKey, jsonEncode(toJson()));
    });
  }

  @override
  void dispose() {
    _rollTimer?.cancel();
    _saveTimer?.cancel();
    super.dispose();
  }
}
