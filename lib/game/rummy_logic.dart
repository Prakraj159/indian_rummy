// Indian Rummy (13-card) core logic. Pure Dart: no Flutter imports, so it can
// be unit-tested and reused on a server for online multiplayer.
import 'dart:math';

enum Suit { spades, hearts, diamonds, clubs }

class PlayingCard {
  final int rank; // 1 = Ace ... 13 = King, 0 = printed joker
  final Suit? suit; // null for printed joker
  final int deck; // 0 or 1 (two decks are used)
  const PlayingCard(this.rank, this.suit, this.deck);
  const PlayingCard.joker(this.deck)
      : rank = 0,
        suit = null;

  bool get isPrintedJoker => rank == 0;

  /// Wild = printed joker or any card of the randomly chosen wild-joker rank.
  bool isWild(int wildRank) => isPrintedJoker || rank == wildRank;

  /// Penalty points: A, K, Q, J, 10 = 10; others = face value; jokers = 0.
  int get points => isPrintedJoker ? 0 : (rank == 1 || rank >= 10 ? 10 : rank);

  // Value equality: every physical card is unique by (rank, suit, deck).
  // Needed so cards survive being copied to/from a background isolate.
  @override
  bool operator ==(Object other) =>
      other is PlayingCard &&
      other.rank == rank &&
      other.suit == suit &&
      other.deck == deck;

  @override
  int get hashCode => Object.hash(rank, suit, deck);

  @override
  String toString() => isPrintedJoker ? 'JK' : '${_r(rank)}${suit!.name[0]}';
  static String _r(int r) =>
      const {1: 'A', 11: 'J', 12: 'Q', 13: 'K'}[r] ?? '$r';
}

/// 2 decks + 2 printed jokers = 106 cards.
List<PlayingCard> buildShuffledDeck([Random? rng]) {
  final cards = <PlayingCard>[];
  for (var d = 0; d < 2; d++) {
    for (final s in Suit.values) {
      for (var r = 1; r <= 13; r++) {
        cards.add(PlayingCard(r, s, d));
      }
    }
    cards.add(PlayingCard.joker(d));
  }
  cards.shuffle(rng ?? Random.secure());
  return cards;
}

// ---------- Meld validation ----------

bool _fitsRun(List<PlayingCard> naturals, int jokers) {
  if (naturals.isEmpty) return false;
  final suit = naturals.first.suit;
  if (naturals.any((c) => c.suit != suit)) return false;
  for (final aceHigh in [false, true]) {
    final ranks = naturals
        .map((c) => (c.rank == 1 && aceHigh) ? 14 : c.rank)
        .toList()
      ..sort();
    if (ranks.toSet().length != ranks.length) continue;
    var gaps = 0;
    for (var i = 1; i < ranks.length; i++) {
      gaps += ranks[i] - ranks[i - 1] - 1;
    }
    if (gaps <= jokers) return true;
  }
  return false;
}

/// [pure] = no jokers substituting (a wild-rank card in its natural place is OK).
bool isSequence(List<PlayingCard> g, int wildRank, {bool pure = false}) {
  if (g.length < 3 || g.length > 13) return false;
  if (pure) {
    if (g.any((c) => c.isPrintedJoker)) return false;
    return _fitsRun(g, 0);
  }
  final naturals = g.where((c) => !c.isWild(wildRank)).toList();
  return _fitsRun(naturals, g.length - naturals.length);
}

bool isSet(List<PlayingCard> g, int wildRank) {
  if (g.length < 3 || g.length > 4) return false;
  final naturals = g.where((c) => !c.isWild(wildRank)).toList();
  if (naturals.isEmpty) return false;
  final rank = naturals.first.rank;
  if (naturals.any((c) => c.rank != rank)) return false;
  return naturals.map((c) => c.suit).toSet().length == naturals.length;
}

/// A valid show: 13 cards, every group is a sequence or set,
/// at least one PURE sequence and at least two sequences in total.
bool isValidDeclaration(List<List<PlayingCard>> groups, int wildRank) {
  if (groups.fold<int>(0, (s, g) => s + g.length) != 13) return false;
  var pure = 0, seqs = 0;
  for (final g in groups) {
    if (isSequence(g, wildRank, pure: true)) {
      pure++;
      seqs++;
    } else if (isSequence(g, wildRank)) {
      seqs++;
    } else if (!isSet(g, wildRank)) {
      return false;
    }
  }
  return pure >= 1 && seqs >= 2;
}

/// Points a player loses when opponent declares (capped at 80).
int handPenalty(List<List<PlayingCard>> groups, int wildRank) {
  final hasPure = groups.any((g) => isSequence(g, wildRank, pure: true));
  var total = 0;
  for (final g in groups) {
    final valid = isSequence(g, wildRank) || isSet(g, wildRank);
    // Without a pure sequence, nothing else counts as a meld.
    final counts = hasPure && valid;
    if (!counts) total += g.fold<int>(0, (s, c) => s + c.points);
  }
  return min(total, 80);
}

// ---------- Simple bot ----------

class RummyBot {
  /// How well a card connects to the rest of the hand.
  int _links(PlayingCard c, List<PlayingCard> hand, int wild) {
    if (c.isWild(wild)) return 99; // never throw wilds
    var n = 0;
    for (final o in hand) {
      if (identical(o, c) || o.isPrintedJoker) continue;
      if (o.suit == c.suit && (o.rank - c.rank).abs() <= 2 && o.rank != c.rank) {
        n++;
      }
      if (o.rank == c.rank && o.suit != c.suit) n++;
    }
    return n;
  }

  /// Take the top discard only if it connects to 2+ cards in hand.
  bool shouldTakeDiscard(PlayingCard top, List<PlayingCard> hand, int wild) =>
      top.isWild(wild) || _links(top, [...hand, top], wild) >= 2;

  /// Discard the least-connected card (highest points breaks ties).
  PlayingCard chooseDiscard(List<PlayingCard> hand, int wild) {
    final sorted = [...hand]..sort((a, b) {
        final l = _links(a, hand, wild).compareTo(_links(b, hand, wild));
        return l != 0 ? l : b.points.compareTo(a.points);
      });
    return sorted.first;
  }
}

// ---------- Display helper ----------

extension CardLabel on PlayingCard {
  String get label {
    if (isPrintedJoker) return 'Joker';
    const sym = {
      Suit.spades: '♠',
      Suit.hearts: '♥',
      Suit.diamonds: '♦',
      Suit.clubs: '♣',
    };
    const names = {1: 'A', 11: 'J', 12: 'Q', 13: 'K'};
    return '${names[rank] ?? rank}${sym[suit]}';
  }
}

// ---------- Auto sort ----------

/// Quick "Sort" button: by suit, then rank (Ace low). Printed jokers last.
List<PlayingCard> sortHand(List<PlayingCard> hand) {
  const suitOrder = [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];
  final out = [...hand];
  out.sort((a, b) {
    if (a.isPrintedJoker != b.isPrintedJoker) return a.isPrintedJoker ? 1 : -1;
    if (a.isPrintedJoker) return 0;
    final s = suitOrder.indexOf(a.suit!).compareTo(suitOrder.indexOf(b.suit!));
    return s != 0 ? s : a.rank.compareTo(b.rank);
  });
  return out;
}

// ---------- Smart auto-group ("Auto Arrange" button) ----------

class Arrangement {
  /// Melds in order: pure sequences, impure sequences, sets.
  final List<List<PlayingCard>> melds;

  /// Cards that don't fit any meld (sorted).
  final List<PlayingCard> leftover;

  /// 0 = has pure + 2nd sequence, 1 = pure only, 2 = no pure sequence.
  final int tier;

  /// Penalty points of the leftover cards.
  final int deadwood;

  const Arrangement(this.melds, this.leftover, this.tier, this.deadwood);

  bool get readyToDeclare => tier == 0 && leftover.isEmpty;

  /// Lower is better.
  int get score => tier * 100000 + deadwood * 100 + leftover.length;

  /// Groups to show on screen: melds, then leftover as the last group.
  List<List<PlayingCard>> get groups =>
      [...melds, if (leftover.isNotEmpty) leftover];
}

class _Meld {
  final int mask;
  final int type; // 0 pure sequence, 1 impure sequence, 2 set
  const _Meld(this.mask, this.type);
}

class _Sol {
  final int tier, dead, left;
  final List<_Meld> melds;
  final List<int> leftIdx;
  const _Sol(this.tier, this.dead, this.left, this.melds, this.leftIdx);
  int get key => tier * 100000 + dead * 100 + left;
}

int _lowestBit(int m) {
  var i = 0;
  while (((m >> i) & 1) == 0) {
    i++;
  }
  return i;
}

int _bitCount(int m) {
  var c = 0;
  while (m != 0) {
    m &= m - 1;
    c++;
  }
  return c;
}

/// Finds the best way to group a 13 or 14 card hand (exhaustive search with
/// memoisation; ~16k subsets, fast enough for a phone but run it in an
/// isolate with `compute()` if you want to be extra safe).
Arrangement autoArrange(List<PlayingCard> hand, int wildRank) {
  final n = hand.length;
  final full = (1 << n) - 1;

  // 1. Enumerate every valid meld, indexed by its lowest card.
  final byLowest = List.generate(n, (_) => <_Meld>[]);
  for (var m = 1; m <= full; m++) {
    if (_bitCount(m) < 3) continue;
    final g = [
      for (var i = 0; i < n; i++)
        if (((m >> i) & 1) == 1) hand[i]
    ];
    int? type;
    if (isSequence(g, wildRank, pure: true)) {
      type = 0;
    } else if (isSequence(g, wildRank)) {
      type = 1;
    } else if (isSet(g, wildRank)) {
      type = 2;
    }
    if (type != null) byLowest[_lowestBit(m)].add(_Meld(m, type));
  }

  // 2. Pick disjoint melds minimising (tier, deadwood, leftover count).
  final memo = <int, _Sol>{};
  _Sol solve(int used, bool pure, int seqs) {
    if (used == full) {
      final tier = pure ? (seqs >= 2 ? 0 : 1) : 2;
      return _Sol(tier, 0, 0, const [], const []);
    }
    final key = (used << 4) | (pure ? 8 : 0) | seqs;
    final hit = memo[key];
    if (hit != null) return hit;

    var i = 0;
    while (((used >> i) & 1) == 1) {
      i++;
    }

    // Option A: leave card i out of every meld.
    final rest = solve(used | (1 << i), pure, seqs);
    var best = _Sol(rest.tier, rest.dead + hand[i].points, rest.left + 1,
        rest.melds, [i, ...rest.leftIdx]);

    // Option B: put card i in a meld.
    for (final m in byLowest[i]) {
      if ((m.mask & used) != 0) continue;
      final sub = solve(
        used | m.mask,
        pure || m.type == 0,
        m.type == 2 ? seqs : (seqs + 1 > 2 ? 2 : seqs + 1),
      );
      if (sub.key < best.key) {
        best = _Sol(sub.tier, sub.dead, sub.left, [m, ...sub.melds], sub.leftIdx);
      }
    }
    return memo[key] = best;
  }

  final sol = solve(0, false, 0);
  final ordered = [...sol.melds]..sort((a, b) => a.type.compareTo(b.type));
  final melds = [
    for (final m in ordered)
      [
        for (var i = 0; i < n; i++)
          if (((m.mask >> i) & 1) == 1) hand[i]
      ]
  ];
  final leftover = sortHand([for (final i in sol.leftIdx) hand[i]]);
  return Arrangement(melds, leftover, sol.tier, sol.dead);
}

// ---------- Recommendations for the player ----------

enum AdviceType { takeDiscard, drawFromDeck, discard, declare }

class Advice {
  final AdviceType type;
  final PlayingCard? card; // card to discard (for discard/declare advice)
  final String message;
  final List<String> tips; // short strategy tips for the current hand
  const Advice(this.type, this.message, {this.card, this.tips = const []});
}

/// Short, plain-language tips based on how the hand currently looks.
List<String> strategyTips(Arrangement a, int wildRank) {
  final tips = <String>[];
  if (a.tier == 2) {
    tips.add('You have no pure sequence yet. Build one first: without it '
        'you cannot declare, and jokers do not count in it.');
  } else if (a.tier == 1) {
    tips.add('Pure sequence done. Now make a second sequence (jokers allowed).');
  }
  final high = a.leftover.where((c) => !c.isWild(wildRank) && c.points >= 10);
  if (high.isNotEmpty) {
    tips.add('Drop unmatched high cards (${high.map((c) => c.label).join(', ')}) '
        'early. They cost 10 points each if an opponent declares.');
  }
  if (a.leftover.length >= 4 && a.tier != 2) {
    tips.add('${a.leftover.length} cards are still loose. '
        'Look for cards one step from a run or set.');
  }
  final wilds = a.leftover.where((c) => c.isWild(wildRank));
  if (wilds.isNotEmpty) {
    tips.add('Keep your joker(s). They can fill any gap in a sequence or set.');
  }
  return tips;
}

/// Best card to throw from a 14-card hand, plus the resulting arrangement.
({PlayingCard card, Arrangement after}) _bestDiscard(
    List<PlayingCard> hand14, int wildRank,
    {PlayingCard? exclude}) {
  PlayingCard? bestCard;
  Arrangement? bestArr;
  for (var i = 0; i < hand14.length; i++) {
    if (exclude != null && identical(hand14[i], exclude)) continue;
    final rest = [...hand14]..removeAt(i);
    final arr = autoArrange(rest, wildRank);
    final better = bestArr == null ||
        arr.score < bestArr.score ||
        (arr.score == bestArr.score &&
            !hand14[i].isWild(wildRank) &&
            hand14[i].points > bestCard!.points);
    if (better) {
      bestCard = hand14[i];
      bestArr = arr;
    }
  }
  return (card: bestCard!, after: bestArr!);
}

/// Start of turn (13 cards): should I take the open card or draw closed?
Advice adviseDraw(List<PlayingCard> hand13, PlayingCard topDiscard, int wildRank) {
  final now = autoArrange(hand13, wildRank);
  final withTop = [...hand13, topDiscard];
  final r = _bestDiscard(withTop, wildRank, exclude: topDiscard);
  final tips = strategyTips(now, wildRank);

  if (r.after.score < now.score) {
    final why = r.after.readyToDeclare
        ? 'it lets you declare this turn'
        : r.after.tier < now.tier
            ? 'it gets you closer to a valid declaration'
            : 'it cuts your penalty from ${now.deadwood} to ${r.after.deadwood} points';
    return Advice(AdviceType.takeDiscard,
        'Take the ${topDiscard.label} from the open pile: $why.',
        tips: tips);
  }
  return Advice(AdviceType.drawFromDeck,
      'Draw from the closed deck. The ${topDiscard.label} does not improve your hand.',
      tips: tips);
}

/// After drawing (14 cards): what should I throw, or can I declare?
Advice adviseDiscard(List<PlayingCard> hand14, int wildRank) {
  final r = _bestDiscard(hand14, wildRank);
  final tips = strategyTips(r.after, wildRank);
  if (r.after.readyToDeclare) {
    return Advice(AdviceType.declare,
        'You can declare! Discard the ${r.card.label} and show your hand.',
        card: r.card, tips: tips);
  }
  final pts = r.card.points;
  final why = r.after.leftover.length <= 1 && r.after.tier == 0
      ? 'You are one card away from declaring.'
      : 'It does not fit any group'
          '${pts > 0 ? ' and would cost $pts points' : ''}.';
  return Advice(AdviceType.discard, 'Discard the ${r.card.label}. $why',
      card: r.card, tips: tips);
}
