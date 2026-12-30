import 'package:blujem/data/app_updates.dart';
import 'package:flutter_test/flutter_test.dart';

AppRelease _r(int code) => AppRelease(
  versionCode: code,
  versionName: '1.$code',
  notes: '',
  sha256: 'a' * 64,
  size: 1,
  apkUrl: 'https://example.test/$code.apk',
);

void main() {
  test('nothing offered, or nothing newer, is no update', () {
    expect(AppUpdates.pickUpdate([null, null], 48), isNull);
    expect(AppUpdates.pickUpdate([_r(48)], 48), isNull);
    expect(AppUpdates.pickUpdate([_r(40), null], 48), isNull);
  });

  test("a player is offered the public release only; an admin also gets the admin channel's", () {
    expect(AppUpdates.pickUpdate([_r(50)], 48)?.versionCode, 50, reason: 'a player: only the public channel is asked');
    expect(AppUpdates.pickUpdate([_r(50), _r(52)], 48)?.versionCode, 52, reason: 'an admin: the higher of the two');
    expect(AppUpdates.pickUpdate([_r(55), _r(52)], 48)?.versionCode, 55);
    expect(AppUpdates.pickUpdate([null, _r(52)], 48)?.versionCode, 52, reason: 'only the admin channel has one');
  });
}
