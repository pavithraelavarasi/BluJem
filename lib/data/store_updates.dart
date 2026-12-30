import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// A newer version on the App Store.
class StoreRelease {
  const StoreRelease({required this.version, required this.url, this.notes = ''});

  final String version;

  /// The App Store page to open.
  final Uri url;
  final String notes;
}

/// "Update available" for the store builds. The store does the installing; this
/// only notices that a newer version is out.
///
/// * iPhone: asks Apple's public lookup whether the App Store has a newer
///   version, and gives its page to open.
/// * Android (Play): Google's own in-app update. Play shows its dialog,
///   downloads in the background and restarts the app; nothing is installed by
///   this app.
class StoreUpdates {
  StoreUpdates({http.Client? client, this.bundleId = 'com.jambav.blujem', this.country = 'in'})
      : _http = client ?? http.Client();

  final http.Client _http;
  final String bundleId;
  final String country;

  /// A newer App Store version than the one installed, or null (none, not in
  /// the store yet, or no connection).
  Future<StoreRelease?> newerOnAppStore({String? installed}) async {
    try {
      installed ??= (await PackageInfo.fromPlatform()).version;
      final response = await _http
          .get(Uri.https('itunes.apple.com', '/lookup', {'bundleId': bundleId, 'country': country}))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      return releaseFromLookup(jsonDecode(utf8.decode(response.bodyBytes)), installed);
    } catch (e) {
      debugPrint('Could not check the App Store: $e');
      return null;
    }
  }

  /// Reads Apple's lookup reply; null unless it lists a newer version with an
  /// https App Store page.
  @visibleForTesting
  static StoreRelease? releaseFromLookup(Object? reply, String installed) {
    if (reply is! Map || reply['results'] is! List || (reply['results'] as List).isEmpty) return null;
    final app = (reply['results'] as List).first;
    if (app is! Map) return null;
    final version = '${app['version'] ?? ''}';
    final url = Uri.tryParse('${app['trackViewUrl'] ?? ''}');
    if (url == null || url.scheme != 'https' || !isNewer(version, installed)) return null;
    return StoreRelease(version: version, url: url, notes: '${app['releaseNotes'] ?? ''}');
  }

  /// Whether version [a] is higher than [b] ("1.41.0" over "1.40.0").
  @visibleForTesting
  static bool isNewer(String a, String b) {
    List<int> parts(String v) => v.split('.').map((p) => int.tryParse(p.replaceAll(RegExp(r'\D'), '')) ?? 0).toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < (x.length > y.length ? x.length : y.length); i++) {
      final l = i < x.length ? x[i] : 0, r = i < y.length ? y[i] : 0;
      if (l != r) return l > r;
    }
    return false;
  }

  /// Asks Google Play for a newer version and, if there is one, lets Play
  /// download it in the background, then restarts the app on it. Does nothing
  /// off Play (a sideloaded or debug copy has no Play listing).
  Future<void> offerPlayUpdate() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return;
      final result = await InAppUpdate.startFlexibleUpdate();
      if (result == AppUpdateResult.success) await InAppUpdate.completeFlexibleUpdate();
    } catch (e) {
      debugPrint('No Play update: $e');
    }
  }
}
