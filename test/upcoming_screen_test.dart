import 'dart:io';

import 'package:blujem/data/api_client.dart';
import 'package:blujem/data/local_store.dart';
import 'package:blujem/data/puzzle_library.dart';
import 'package:blujem/models/puzzle.dart';
import 'package:blujem/ui/screens/upcoming_screen.dart';
import 'package:blujem/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _box(bool c) => {'x': 0, 'y': 0, 'w': 0, 'h': 0, if (c) 'c': true};

Puzzle _puzzle(String id, String date) => Puzzle.fromJson({
  'id': id,
  'publishDate': date,
  'slot': 'morning',
  'aspectRatio': 1,
  'sheetKey': 'puzzles/$date/morning/cartoon.png',
  'published': true,
  'words': [
    for (final w in const [('MUJP', 'JUMP'), ('MUPLP', 'PLUMP'), ('PIZREP', 'ZIPPER'), ('QYASEKU', 'SQUEAKY')])
      {
        'scrambled': w.$1,
        'answer': w.$2,
        'boxes': [for (var i = 0; i < w.$2.length; i++) _box(i == 1)],
      },
  ],
  'finalAnswer': 'PUP QUIZ',
  'finalPattern': '□□□ □□□□',
  'finalBoxes': [for (var i = 0; i < 7; i++) _box(true)],
});

void main() {
  late PuzzleLibrary library;
  final now = DateTime.utc(2026, 12, 30, 10, 0);

  setUp(() async {
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    final store = await LocalStore.forTest(Directory.systemTemp.createTempSync('upcoming'));
    library = PuzzleLibrary(
      ApiClient(http: MockClient((_) async => http.Response('{}', 500))),
      store,
      clock: () => now,
    );
  });

  Future<void> show(WidgetTester tester, void Function(Puzzle) onOpen) => tester.pumpWidget(
    ChangeNotifierProvider<PuzzleLibrary>.value(
      value: library,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(body: UpcomingScreen(onOpen: onOpen)),
      ),
    ),
  );

  testWidgets('lists the upcoming puzzles and opens the one tapped', (tester) async {
    final jan1 = _puzzle('22222222-2222-4222-8222-222222222222', '2027-01-01');
    library.debugSet(published: [jan1, _puzzle('11111111-1111-4111-8111-111111111111', '2026-12-29')]);
    Puzzle? opened;
    await show(tester, (p) => opened = p);

    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.textContaining('January 1'), findsOneWidget);
    expect(find.textContaining('December 29'), findsNothing, reason: 'a day already past is not upcoming');
    await tester.tap(find.textContaining('January 1'));
    expect(opened?.id, jan1.id);
  });

  testWidgets('says so when nothing is upcoming', (tester) async {
    library.debugSet(published: const []);
    await show(tester, (_) {});
    expect(find.textContaining('No upcoming puzzles'), findsOneWidget);
  });
}
