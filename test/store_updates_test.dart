import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:blujem/data/store_updates.dart';

Map<String, Object?> lookup(String version, {String url = 'https://apps.apple.com/in/app/blujem/id1'}) => {
      'resultCount': 1,
      'results': [
        {'version': version, 'trackViewUrl': url, 'releaseNotes': 'New words'}
      ]
    };

void main() {
  test('compares versions number by number', () {
    expect(StoreUpdates.isNewer('1.41.0', '1.40.0'), isTrue);
    expect(StoreUpdates.isNewer('1.10.0', '1.9.0'), isTrue);
    expect(StoreUpdates.isNewer('2.0', '1.99.9'), isTrue);
    expect(StoreUpdates.isNewer('1.40.0', '1.40.0'), isFalse);
    expect(StoreUpdates.isNewer('1.39.0', '1.40.0'), isFalse);
    expect(StoreUpdates.isNewer('1.40', '1.40.0'), isFalse);
  });

  test('offers a newer App Store version with its page', () {
    final release = StoreUpdates.releaseFromLookup(lookup('1.41.0'), '1.40.0');
    expect(release?.version, '1.41.0');
    expect(release?.url.host, 'apps.apple.com');
    expect(release?.notes, 'New words');
  });

  test('offers nothing when up to date, not listed or malformed', () {
    expect(StoreUpdates.releaseFromLookup(lookup('1.40.0'), '1.40.0'), isNull);
    expect(StoreUpdates.releaseFromLookup({'resultCount': 0, 'results': []}, '1.40.0'), isNull);
    expect(StoreUpdates.releaseFromLookup('nonsense', '1.40.0'), isNull);
    expect(StoreUpdates.releaseFromLookup({'results': [42]}, '1.40.0'), isNull);
  });

  test('only ever opens an https page', () {
    expect(StoreUpdates.releaseFromLookup(lookup('1.41.0', url: 'http://evil.example/x'), '1.40.0'), isNull);
    expect(StoreUpdates.releaseFromLookup(lookup('1.41.0', url: 'itms-apps://x'), '1.40.0'), isNull);
  });

  test('asks Apple about the bundle in the Indian store', () async {
    late Uri asked;
    final store = StoreUpdates(
      client: MockClient((request) async {
        asked = request.url;
        return http.Response('{"results": []}', 200);
      }),
    );
    expect(await store.newerOnAppStore(installed: '1.40.0'), isNull);
    expect(asked.host, 'itunes.apple.com');
    expect(asked.queryParameters, {'bundleId': 'com.jambav.blujem', 'country': 'in'});
  });

  test('a failed lookup offers nothing', () async {
    final store = StoreUpdates(client: MockClient((_) async => http.Response('', 500)));
    expect(await store.newerOnAppStore(installed: '1.40.0'), isNull);
  });
}
