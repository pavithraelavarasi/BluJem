import 'dart:io';

import 'package:blujem/data/api_client.dart';
import 'package:blujem/data/hint_service.dart';
import 'package:blujem/data/local_store.dart';
import 'package:blujem/data/puzzle_library.dart';
import 'package:blujem/data/records_repository.dart';
import 'package:blujem/data/score_repository.dart';
import 'package:blujem/game/game_controller.dart';
import 'package:blujem/models/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _box(bool c) => {'x': 0, 'y': 0, 'w': 0, 'h': 0, if (c) 'c': true};

Map<String, dynamic> _json(String id, String date) => {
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
};

void main() {
  late LocalStore store;
  late ApiClient api;
  // 1 Jan 2027's morning opens at 9 AM in India; the clock is the afternoon of 30 Dec.
  final now = DateTime.utc(2026, 12, 30, 10, 0);
  DateTime clock() => now;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await LocalStore.forTest(Directory.systemTemp.createTempSync('testplay'));
    api = ApiClient(http: MockClient((req) async => http.Response('{}', 500)));
  });

  test('a puzzle whose day has not come is a test play: unscored, and listed for an admin', () {
    final past = Puzzle.fromJson(_json('11111111-1111-4111-8111-111111111111', '2026-12-29'));
    final future = Puzzle.fromJson(_json('22222222-2222-4222-8222-222222222222', '2027-01-01'));
    final library = PuzzleLibrary(api, store, clock: clock)..debugSet(published: [future, past]);
    final game = GameController(
      library: library,
      records: RecordsRepository(api, store, clock: clock),
      scores: ScoreRepository(api, () => true),
      hints: HintService(api, () => false, loadGlossary: () async => ''),
      clock: clock,
    );

    expect(library.isUpcoming(future), isTrue);
    expect(library.isUpcoming(past), isFalse);
    expect(library.upcomingForAdmin.map((p) => p.id), [future.id]);

    game.openPuzzle(future);
    game.start();
    expect(game.testPlay, isTrue);
    expect(game.pointsAtStake, isFalse);

    game.openPuzzle(past);
    expect(game.testPlay, isFalse);
  });
}
