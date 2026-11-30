import 'api_client.dart';

/// A player as others see them: leaderboard name and the "About me" they
/// chose to share.
class PlayerProfile {
  const PlayerProfile({required this.name, required this.about, required this.you, this.avatar = ''});

  final String name;
  final String about;
  final bool you;

  /// The animal face they picked ([ProfileService.avatars]); '' for none yet.
  final String avatar;

  factory PlayerProfile.fromJson(Map<String, dynamic> j) => PlayerProfile(
    name: '${j['name'] ?? ''}'.isEmpty ? 'Player' : '${j['name']}',
    about: '${j['about'] ?? ''}',
    you: j['you'] == true,
    avatar: '${j['avatar'] ?? ''}',
  );
}

/// One puzzle the player finished, with the words they cracked in it.
class CrackedPuzzle {
  const CrackedPuzzle({
    required this.puzzleId,
    required this.date,
    required this.slot,
    required this.words,
    required this.finalAnswer,
  });

  final String puzzleId;

  /// yyyy-MM-dd, the puzzle's own date.
  final String date;
  final String slot;
  final List<String> words;
  final String finalAnswer;

  factory CrackedPuzzle.fromJson(Map<String, dynamic> j) => CrackedPuzzle(
    puzzleId: '${j['puzzleId'] ?? ''}',
    date: '${j['date'] ?? ''}',
    slot: '${j['slot'] ?? ''}',
    words: [for (final w in (j['words'] as List?) ?? const []) '$w'],
    finalAnswer: '${j['finalAnswer'] ?? ''}',
  );
}

/// "About me": a few lines a player can share — name, hobbies, how to reach
/// them — for other signed-in players who tap them on the leaderboard.
class ProfileService {
  ProfileService(this._api);

  final ApiClient _api;

  /// The server's limit, checked here too so the field can count down.
  static const maxAbout = 300;

  /// The avatars to pick from — the server's list (lib/profile.js), the
  /// first being everyone's until they choose.
  static const avatars = [
    '🦊', '🐼', '🐯', '🦁', '🐸', '🐵', '🐨', '🐙', '🦉', '🐧', //
    '🦄', '🐲', '🐱', '🐶', '🐰', '🐻', '🐝', '🦋', '🐢', '🦜',
  ];

  /// Saves the signed-in player's avatar; throws [ApiException] when refused.
  Future<String> saveAvatar(String avatar) async {
    final reply = await _api.post(JumbleFunction.data, 'profile/avatar', body: {'avatar': avatar});
    return '${reply['avatar'] ?? avatar}';
  }

  /// Every puzzle the signed-in player finished, newest first, with its
  /// words; null when it could not be loaded.
  Future<List<CrackedPuzzle>?> crackedWords() async {
    final reply = await _api.tryPost(JumbleFunction.data, 'profile/words');
    final rows = reply?['puzzles'] as List?;
    if (rows == null) return null;
    return [for (final r in rows.whereType<Map>()) CrackedPuzzle.fromJson(Map<String, dynamic>.from(r))];
  }

  /// The player behind a leaderboard row, or the signed-in player when [key]
  /// is null. Null when it could not be loaded.
  Future<PlayerProfile?> load({String? key}) async {
    final reply = await _api.tryPost(JumbleFunction.data, 'profile/get', body: {'key': ?key});
    return reply == null ? null : PlayerProfile.fromJson(reply);
  }

  /// Saves the signed-in player's About me; returns what was saved. Throws
  /// [ApiException] with the server's reason when it is refused.
  Future<String> saveAbout(String about) async {
    final reply = await _api.post(JumbleFunction.data, 'profile/about', body: {'about': about});
    return '${reply['about'] ?? ''}';
  }
}
