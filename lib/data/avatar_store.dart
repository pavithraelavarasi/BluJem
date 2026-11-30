import 'dart:async';

import 'package:flutter/foundation.dart';

import 'auth_repository.dart';
import 'local_store.dart';
import 'profile_service.dart';

/// The signed-in player's avatar: kept on the phone so it shows at once, and
/// on the server (their profile) so it follows them to any phone.
class AvatarStore extends ChangeNotifier {
  AvatarStore(this._auth, this._profiles, this._store) {
    _auth.addListener(_onAuth);
    _onAuth();
  }

  final AuthRepository _auth;
  final ProfileService _profiles;
  final LocalStore _store;
  String? _for;
  String _avatar = '';

  /// Their chosen face, or the first one until they choose.
  String get avatar => _avatar.isEmpty ? ProfileService.avatars.first : _avatar;

  String _key(String id) => 'avatar:$id';

  void _onAuth() {
    final id = _auth.account?.id;
    if (id == _for) return;
    _for = id;
    _avatar = id == null ? '' : '${_store.readJson(_key(id))?['avatar'] ?? ''}';
    notifyListeners();
    if (id != null) unawaited(_fetch(id));
  }

  Future<void> _fetch(String id) async {
    final profile = await _profiles.load();
    if (profile == null || _for != id || profile.avatar.isEmpty) return;
    _remember(id, profile.avatar);
  }

  void _remember(String id, String avatar) {
    _avatar = avatar;
    unawaited(_store.writeJson(_key(id), {'avatar': avatar}));
    notifyListeners();
  }

  /// Picks [avatar]: shown at once, saved to the server. Throws when the
  /// server refuses it, leaving the one before.
  Future<void> choose(String avatar) async {
    final id = _for;
    if (id == null) return;
    final before = _avatar;
    _remember(id, avatar);
    try {
      await _profiles.saveAvatar(avatar);
    } catch (_) {
      _remember(id, before);
      rethrow;
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    super.dispose();
  }
}
