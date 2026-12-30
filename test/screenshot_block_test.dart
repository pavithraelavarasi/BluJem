import 'package:blujem/ui/screens/play_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('screenshots are blocked only while a game is in progress', () {
    bool blocked(bool started, bool completed) => PlayScreen.blocksScreenshots(started: started, completed: completed);
    expect(blocked(false, false), isFalse, reason: 'before the game starts');
    expect(blocked(true, false), isTrue, reason: 'during play');
    expect(blocked(true, true), isFalse, reason: 'after it has ended, so it can be shared');
  });
}
