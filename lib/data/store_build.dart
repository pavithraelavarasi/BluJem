/// True in the builds sent to Google Play and the App Store
/// (--dart-define=STORE_BUILD=true, set by tools/build_play.sh).
///
/// Those builds never download and install an APK of their own: the store
/// updates the app, and this app only tells the player a newer version is out
/// (store_updates.dart). The direct-download Android build leaves it false and
/// keeps its own updater (app_updates.dart).
const storeBuild = bool.fromEnvironment('STORE_BUILD');
