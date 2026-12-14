import 'package:blujem/data/api_client.dart';
import 'package:blujem/data/score_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('the solve count comes from puzzles/solves, and is unknown when it cannot be had', () async {
    String? route;
    String? body;
    final api = ApiClient(
      http: MockClient((req) async {
        route = req.url.path.split('/execute/').last;
        body = req.body;
        return http.Response('{"count": 412}', 200);
      }),
    );
    expect(await ScoreRepository(api, () => true).solveCount('p1'), 412);
    expect(route, 'puzzles/solves');
    expect(body, contains('"puzzleId":"p1"'));
    // Signed out: nothing is asked, nothing is shown.
    expect(await ScoreRepository(api, () => false).solveCount('p1'), isNull);
    // The server cannot say (not out yet, offline): unknown, not zero.
    final down = ApiClient(http: MockClient((req) async => http.Response('{"error":"x"}', 404)));
    expect(await ScoreRepository(down, () => true).solveCount('p1'), isNull);
  });
}
