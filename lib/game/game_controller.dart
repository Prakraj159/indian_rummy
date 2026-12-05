import 'dart:async';

import 'package:flutter/foundation.dart';

import 'rummy_logic.dart';

enum Phase { draw, discard, botsPlaying, over }

// Top-level functions so they can run in a background isolate via compute().
Arrangement _arrangeTask(List<Object> a) =>
    autoArrange(a[0] as List<PlayingCard>, a[1] as int);
Advice _drawAdviceTask(List<Object> a) =>
    adviseDraw(a[0] as List<PlayingCard>, a[1] as PlayingCard, a[2] as int);
Advice _discardAdviceTask(List<Object> a) =>
    adviseDiscard(a[0] as List<PlayingCard>, a[1] as int);

class GameController extends ChangeNotifier {
  static const int botCount = 2;

  late List<PlayingCard> deck;
  final List<PlayingCard> discard = [];
  late PlayingCard wildJoker; // the face-up "cut" card
  int get wildRank => wildJoker.rank == 0 ? 1 : wildJoker.rank;

  /// The player's hand, as groups the player can rearrange.
  List<List<PlayingCard>> groups = [];
  final List<List<PlayingCard>> botHands = [];
  final Set<PlayingCard> selected = {};

  Phase phase = Phase.draw;
  String message = '';
  String? result;
  Advice? advice;
  bool busy = false;
  int botTurnIndex = -1;

  final RummyBot _bot = RummyBot();
  bool _disposed = false;

  List<PlayingCard> get allCards => [for (final g in groups) ...g];

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ---------- Setup ----------

  void newGame() {
    deck = buildShuffledDeck();
    wildJoker = deck.removeAt(deck.indexWhere((c) => !c.isPrintedJoker));
    discard.clear();
    botHands.clear();
    final mine = [for (var i = 0; i < 13; i++) deck.removeLast()];
    for (var b = 0; b < botCount; b++) {
      botHands.add([for (var i = 0; i < 13; i++) deck.removeLast()]);
    }
    discard.add(deck.removeLast());
    groups = _groupBySuit(mine);
    selected.clear();
    advice = null;
    result = null;
    busy = false;
    botTurnIndex = -1;
    phase = Phase.draw;
    message = 'Your turn: draw from the deck or the open pile.';
    notifyListeners();
  }

  List<List<PlayingCard>> _groupBySuit(List<PlayingCard> cards) {
    final out = <List<PlayingCard>>[];
    for (final c in sortHand(cards)) {
      if (out.isNotEmpty && out.last.first.suit == c.suit) {
        out.last.add(c);
      } else {
        out.add([c]);
      }
    }
    return out;
  }

  void _ensureDeck() {
    if (deck.isNotEmpty) return;
    final top = discard.removeLast();
    deck = [...discard]..shuffle();
    discard
      ..clear()
      ..add(top);
  }

  // ---------- Player actions ----------

  void toggleSelect(PlayingCard c) {
    if (!selected.remove(c)) selected.add(c);
    notifyListeners();
  }

  void drawFromDeck() {
    if (phase != Phase.draw) return;
    _ensureDeck();
    _give(deck.removeLast());
  }

  void drawFromDiscard() {
    if (phase != Phase.draw || discard.isEmpty) return;
    _give(discard.removeLast());
  }

  void _give(PlayingCard c) {
    groups.add([c]);
    selected
      ..clear()
      ..add(c);
    advice = null;
    phase = Phase.discard;
    message = 'Discard a card (or declare if your hand is complete).';
    notifyListeners();
  }

  /// Move [card] into group [to]; a negative index makes a new group.
  void moveCard(PlayingCard card, int to) {
    final target = (to >= 0 && to < groups.length) ? groups[to] : null;
    for (final g in groups) {
      g.remove(card);
    }
    if (target == null) {
      groups.add([card]);
    } else {
      target.add(card);
    }
    groups.removeWhere((g) => g.isEmpty);
    notifyListeners();
  }

  void groupSelected() {
    if (selected.isEmpty) return;
    final picked = sortHand(selected.toList());
    for (final g in groups) {
      g.removeWhere(selected.contains);
    }
    groups.removeWhere((g) => g.isEmpty);
    groups.add(picked);
    selected.clear();
    notifyListeners();
  }

  /// "Sort" button: regroup by suit.
  void sortBysuit() {
    groups = _groupBySuit(allCards);
    selected.clear();
    notifyListeners();
  }

  /// "Auto" button: best melds first, loose cards last.
  Future<void> autoArrangeHand() async {
    if (busy) return;
    busy = true;
    message = 'Arranging your cards...';
    notifyListeners();
    final arr = await compute(_arrangeTask, <Object>[allCards, wildRank]);
    if (_disposed) return;
    groups = [for (final g in arr.groups) List<PlayingCard>.of(g)];
    selected.clear();
    busy = false;
    message = arr.readyToDeclare
        ? 'All cards are in valid groups!'
        : arr.tier == 2
            ? 'No pure sequence yet.'
            : '${arr.deadwood} penalty points in loose cards.';
    notifyListeners();
  }

  /// "Hint" button.
  Future<void> showHint() async {
    if (busy || (phase != Phase.draw && phase != Phase.discard)) return;
    busy = true;
    message = 'Thinking...';
    notifyListeners();
    final hand = allCards;
    final Advice a = phase == Phase.draw
        ? await compute(
            _drawAdviceTask, <Object>[hand, discard.last, wildRank])
        : await compute(_discardAdviceTask, <Object>[hand, wildRank]);
    if (_disposed) return;
    advice = a;
    busy = false;
    message = phase == Phase.draw
        ? 'Your turn: draw a card.'
        : 'Discard a card (or declare).';
    if (a.card != null) {
      selected
        ..clear()
        ..add(a.card!);
    }
    notifyListeners();
  }

  void discardCard(PlayingCard card) {
    if (phase != Phase.discard) return;
    for (final g in groups) {
      g.remove(card);
    }
    groups.removeWhere((g) => g.isEmpty);
    discard.add(card);
    selected.clear();
    advice = null;
    _runBots();
  }

  void discardSelected() {
    if (selected.length == 1) discardCard(selected.first);
  }

  void declare() {
    if (phase != Phase.discard || selected.length != 1) return;
    final finish = selected.first;
    for (final g in groups) {
      g.remove(finish);
    }
    final shown = groups.where((g) => g.isNotEmpty).toList();
    selected.clear();
    advice = null;
    phase = Phase.over;
    result = isValidDeclaration(shown, wildRank)
        ? 'You declared a valid hand. You win!'
        : 'Invalid declaration! You get the full 80 penalty points.';
    notifyListeners();
  }

  // ---------- Bots ----------

  Future<void> _runBots() async {
    phase = Phase.botsPlaying;
    notifyListeners();
    for (var b = 0; b < botCount; b++) {
      botTurnIndex = b;
      message = 'Bot ${b + 1} is playing...';
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (_disposed) return;

      final hand = botHands[b];
      if (_bot.shouldTakeDiscard(discard.last, hand, wildRank)) {
        hand.add(discard.removeLast());
      } else {
        _ensureDeck();
        hand.add(deck.removeLast());
      }
      notifyListeners();

      // Can this bot declare? (searched in a background isolate)
      final adv = await compute(
          _discardAdviceTask, <Object>[List<PlayingCard>.of(hand), wildRank]);
      if (_disposed) return;
      if (adv.type == AdviceType.declare) {
        final penalty = handPenalty(groups, wildRank);
        phase = Phase.over;
        botTurnIndex = -1;
        result = 'Bot ${b + 1} declared and wins! '
            'You get $penalty penalty points.';
        notifyListeners();
        return;
      }

      final out = _bot.chooseDiscard(hand, wildRank);
      hand.remove(out);
      discard.add(out);
      notifyListeners();
    }
    botTurnIndex = -1;
    phase = Phase.draw;
    message = 'Your turn: draw from the deck or the open pile.';
    notifyListeners();
  }
}
