import 'package:flutter/material.dart';

import '../game/rummy_logic.dart';

const double kCardW = 54;
const double kCardH = 78;

String rankText(int r) => const {1: 'A', 11: 'J', 12: 'Q', 13: 'K'}[r] ?? '$r';

String rankName(int r) =>
    const {1: 'Ace', 11: 'Jack', 12: 'Queen', 13: 'King'}[r] ?? '$r';

String suitText(Suit? s) => switch (s) {
      Suit.spades => '♠',
      Suit.hearts => '♥',
      Suit.diamonds => '♦',
      Suit.clubs => '♣',
      null => '',
    };

class CardFace extends StatelessWidget {
  final PlayingCard card;
  final bool selected;
  final bool wild;

  const CardFace({
    super.key,
    required this.card,
    this.selected = false,
    this.wild = false,
  });

  @override
  Widget build(BuildContext context) {
    final red = card.suit == Suit.hearts || card.suit == Suit.diamonds;
    final color = red ? const Color(0xFFC62828) : Colors.black87;
    return Container(
      width: kCardW,
      height: kCardH,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? Colors.amber : Colors.black26,
          width: selected ? 2.5 : 1,
        ),
        boxShadow: const [
          BoxShadow(blurRadius: 2, offset: Offset(0, 1), color: Colors.black38),
        ],
      ),
      child: card.isPrintedJoker
          ? Stack(children: [
              const Center(child: Text('🃏', style: TextStyle(fontSize: 30))),
              const Positioned(
                right: 3,
                top: 3,
                child: Icon(Icons.star, size: 13, color: Colors.amber),
              ),
            ])
          : Stack(children: [
              Positioned(
                left: 5,
                top: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rankText(card.rank),
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            height: 1)),
                    Text(suitText(card.suit),
                        style: TextStyle(color: color, fontSize: 14, height: 1)),
                  ],
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Text(suitText(card.suit),
                      style: TextStyle(color: color, fontSize: 28)),
                ),
              ),
              if (wild)
                const Positioned(
                  right: 3,
                  top: 3,
                  child: Icon(Icons.star, size: 13, color: Colors.amber),
                ),
            ]),
    );
  }
}

class CardBack extends StatelessWidget {
  const CardBack({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: kCardW,
      height: kCardH,
      decoration: BoxDecoration(
        color: const Color(0xFF1A237E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(blurRadius: 2, offset: Offset(0, 1), color: Colors.black38),
        ],
      ),
      child: const Center(
        child: Icon(Icons.diamond_outlined, color: Colors.white38, size: 28),
      ),
    );
  }
}
