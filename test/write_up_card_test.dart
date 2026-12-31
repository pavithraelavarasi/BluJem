import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blujem/ui/theme.dart';
import 'package:blujem/ui/widgets/write_up_card.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildTheme(Brightness.dark),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  test('splits on blank lines and single line breaks, dropping empties', () {
    expect(WriteUpCard.paragraphs('One.\n\nTwo.\r\nThree.\n  \n'), ['One.', 'Two.', 'Three.']);
    expect(WriteUpCard.paragraphs('   \n  '), isEmpty);
  });

  testWidgets('shows a title and each paragraph', (tester) async {
    await tester.pumpWidget(_host(const WriteUpCard(text: 'The scene.\n\nThe pun, explained.')));
    expect(find.text('About this puzzle'), findsOneWidget);
    expect(find.text('The scene.'), findsOneWidget);
    expect(find.text('The pun, explained.'), findsOneWidget);
  });

  testWidgets('draws nothing for empty text', (tester) async {
    await tester.pumpWidget(_host(const WriteUpCard(text: '  \n ')));
    expect(find.byKey(const ValueKey('write-up')), findsNothing);
  });

  testWidgets('a capped write-up box scrolls inside itself', (tester) async {
    final long = List.generate(40, (i) => 'Sentence number $i of a long write-up.').join(' ');
    await tester.pumpWidget(_host(WriteUpCard(text: long, maxBodyHeight: 200)));
    expect(tester.getSize(find.byKey(const ValueKey('write-up'))).height, lessThan(300));
    // The text is taller than the box, so it scrolls inside it.
    expect(tester.getSize(find.byType(SelectableText)).height, greaterThan(200));
  });
}
