import 'package:blujem/ui/theme.dart';
import 'package:blujem/ui/widgets/celebration.dart';
import 'package:blujem/ui/widgets/juice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('praise grows with each word', () {
    expect(praiseFor(1), 'Nice!');
    expect(praiseFor(4), 'Brilliant!');
    expect(praiseFor(9), 'Amazing!');
  });

  testWidgets('every celebration plays through and comes to rest', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(
          body: Stack(
            children: [
              ListView(
                children: [
                  const PraiseBanner(text: 'Great!', color: Colors.pink),
                  const PraiseBanner(text: 'Cracked it!', color: Colors.amber, big: true),
                  const StarPop(color: Colors.amber, child: Icon(Icons.emoji_events_rounded, size: 56)),
                  const TitleSlam(child: Text('Puzzle solved!')),
                  const CountUp(value: 120, prefix: '+'),
                  PopIn(delay: const Duration(milliseconds: 200), child: const Text('Breakdown')),
                  Shine(radius: BorderRadius.circular(14), child: const SizedBox(height: 40, child: Text('Perfect'))),
                  Beckon(
                    child: Chunky(
                      lip: Colors.brown,
                      child: FilledButton(onPressed: () => tapped++, child: const Text('Play')),
                    ),
                  ),
                ],
              ),
              const Positioned.fill(child: ConfettiBurst()),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('+120'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });
}
