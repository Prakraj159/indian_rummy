import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../game/rummy_logic.dart';
import 'card_widgets.dart';

const double _kStep = 26; // visible strip of each overlapped card
const double _kLift = 14; // how far a selected card rises

class TableScreen extends StatefulWidget {
  const TableScreen({super.key});

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  final GameController c = GameController();

  @override
  void initState() {
    super.initState();
    c.newGame();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B5D3B),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => Column(
            children: [
              _topBar(),
              _bots(),
              Expanded(
                child: c.phase == Phase.over ? _resultPanel() : _centerTable(),
              ),
              _banner(),
              _hand(),
              _buttons(),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Top ----------

  Widget _topBar() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 0),
        child: Row(
          children: [
            const Text('Indian Rummy',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
              tooltip: 'New game',
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: c.newGame,
            ),
          ],
        ),
      );

  Widget _bots() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            for (var i = 0; i < GameController.botCount; i++)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: c.botTurnIndex == i
                          ? Colors.amber
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.smart_toy, color: Colors.white70),
                      const SizedBox(width: 8),
                      Text('Bot ${i + 1}  •  ${c.botHands[i].length} cards',
                          style: const TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );

  // ---------- Table centre ----------

  Widget _glow(Widget child, bool on) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: on
              ? const [BoxShadow(color: Colors.amber, blurRadius: 12)]
              : null,
        ),
        child: child,
      );

  Widget _labeled(String label, Widget child) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          const SizedBox(height: 6),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      );

  Widget _centerTable() {
    final canDraw = c.phase == Phase.draw;
    final canDiscard = c.phase == Phase.discard;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _labeled(
              'Deck (${c.deck.length})',
              GestureDetector(
                onTap: c.drawFromDeck,
                child: _glow(const CardBack(), canDraw),
              ),
            ),
            _labeled(
              'Open pile',
              DragTarget<PlayingCard>(
                onWillAcceptWithDetails: (_) => canDiscard,
                onAcceptWithDetails: (d) => c.discardCard(d.data),
                builder: (context, candidate, _) => GestureDetector(
                  onTap: c.drawFromDiscard,
                  child: _glow(
                    c.discard.isEmpty
                        ? Container(
                            width: kCardW,
                            height: kCardH,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white38),
                            ),
                          )
                        : CardFace(
                            card: c.discard.last,
                            wild: c.discard.last.isWild(c.wildRank)),
                    canDraw || candidate.isNotEmpty,
                  ),
                ),
              ),
            ),
            _labeled(
              'Wild joker',
              CardFace(card: c.wildJoker, wild: true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'All ${rankName(c.wildRank)}s and printed jokers are wild',
          style: const TextStyle(color: Colors.amber, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          canDraw
              ? 'Tap the deck or the open pile to draw'
              : canDiscard
                  ? 'Select a card and tap Discard, or drag it to the open pile'
                  : '',
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
      ],
    );
  }

  Widget _resultPanel() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(c.result ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              FilledButton(onPressed: c.newGame, child: const Text('Play again')),
            ],
          ),
        ),
      );

  // ---------- Message + advice ----------

  Widget _banner() {
    final a = c.advice;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 130),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black38,
          borderRadius: BorderRadius.circular(12),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.message, style: const TextStyle(color: Colors.white)),
              if (a != null) ...[
                const SizedBox(height: 4),
                Text('💡 ${a.message}',
                    style: const TextStyle(
                        color: Colors.amber, fontWeight: FontWeight.bold)),
                for (final t in a.tips.take(2))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('• $t',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Player's hand ----------

  Widget _hand() => SizedBox(
        height: kCardH + _kLift + 26,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          children: [
            for (var i = 0; i < c.groups.length; i++) _groupView(i),
            _newGroupTarget(),
          ],
        ),
      );

  (String, Color) _status(List<PlayingCard> g) {
    final w = c.wildRank;
    if (g.length < 3) return ('', Colors.white54);
    if (isSequence(g, w, pure: true)) return ('Pure sequence', Colors.greenAccent);
    if (isSequence(g, w)) return ('Sequence', Colors.lightGreenAccent);
    if (isSet(g, w)) return ('Set', Colors.lightBlueAccent);
    return ('Invalid', Colors.orangeAccent);
  }

  Widget _groupView(int index) {
    final g = c.groups[index];
    final (label, color) = _status(g);
    final width = kCardW + (g.length - 1) * _kStep;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: DragTarget<PlayingCard>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (d) => c.moveCard(d.data, index),
        builder: (context, candidate, _) => Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: 18,
              child: Text(label,
                  style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: candidate.isNotEmpty ? Colors.amber : Colors.transparent,
                  width: 2,
                ),
              ),
              child: SizedBox(
                width: width,
                height: kCardH + _kLift,
                child: Stack(
                  children: [
                    for (var j = 0; j < g.length; j++)
                      Positioned(
                        left: j * _kStep,
                        top: c.selected.contains(g[j]) ? 0 : _kLift,
                        child: _handCard(g[j]),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _handCard(PlayingCard card) {
    final face = CardFace(
      card: card,
      selected: c.selected.contains(card),
      wild: card.isWild(c.wildRank),
    );
    return LongPressDraggable<PlayingCard>(
      data: card,
      delay: const Duration(milliseconds: 150),
      feedback: Material(
        color: Colors.transparent,
        child: Transform.scale(scale: 1.1, child: face),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: face),
      child: GestureDetector(onTap: () => c.toggleSelect(card), child: face),
    );
  }

  Widget _newGroupTarget() => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: DragTarget<PlayingCard>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (d) => c.moveCard(d.data, -1),
          builder: (context, candidate, _) => Container(
            width: kCardW,
            height: kCardH + _kLift,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: candidate.isNotEmpty ? Colors.amber : Colors.white30,
                  width: 2),
            ),
            child: const Center(
                child: Icon(Icons.add, color: Colors.white54, size: 28)),
          ),
        ),
      );

  // ---------- Buttons ----------

  Widget _buttons() {
    final canAct = c.phase == Phase.discard && c.selected.length == 1;
    final canHint = !c.busy && (c.phase == Phase.draw || c.phase == Phase.discard);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
      child: Row(
        children: [
          _btn(Icons.sort, 'Sort', c.phase == Phase.over ? null : c.sortBysuit),
          _btn(Icons.auto_fix_high, 'Auto',
              c.busy || c.phase == Phase.over ? null : c.autoArrangeHand),
          _btn(Icons.lightbulb_outline, 'Hint', canHint ? c.showHint : null),
          _btn(Icons.playlist_add, 'Group',
              c.selected.isNotEmpty ? c.groupSelected : null),
          _btn(Icons.delete_outline, 'Discard', canAct ? c.discardSelected : null),
          _btn(Icons.check_circle_outline, 'Declare', canAct ? c.declare : null),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, String label, VoidCallback? onTap) {
    final enabled = onTap != null;
    final color = enabled ? Colors.white : Colors.white30;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: color, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}
