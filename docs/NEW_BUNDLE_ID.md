# New app id: com.jambav.blujem

Both apps move to `com.jambav.blujem` (they were `com.dailyjumble.app` on
Android and `com.bluejem.app` on iOS). Nothing was released under the old ids,
so no player has to reinstall. This branch holds the code side; the files below
come from other people and must be added before a build works.

## Already changed on this branch
- Android `applicationId` and `namespace`, and `MainActivity` moved to `com/jambav/blujem`.
- iOS bundle id (Runner and RunnerTests) and the URL type name in `Info.plist`.
- The update check (`lib/data/store_updates.dart`, its test) and `tools/publish_update.sh`.

## Still needed (a build fails or misbehaves until these are in)
1. **Catalyst Mobile SDK**: a project owner adds the packages `com.jambav.blujem`
   (Android and iOS, in Development and Production) with redirect scheme
   `jambavblujem`. The four downloaded config files replace
   `android/app/src/main/assets/app_configuration_{development,production}.properties`
   and `ios/Runner/AppConfiguration{Development,Production}.plist`.
2. **Redirect scheme**: when those files arrive, set the same scheme in
   `android/app/src/main/res/values/strings.xml` (`url_scheme`) and in
   `ios/Runner/Info.plist` (`CFBundleURLSchemes`). They must match the files.
3. **Firebase**: register both new apps, then replace `android/app/google-services.json`
   (its package name must be `com.jambav.blujem` or the Android build stops) and the
   iOS `GoogleService-Info.plist`.
4. **Apple**: the App ID with Push Notifications, the App Store Connect record, and
   signing/provisioning for the new id (done by the Apple admin).
5. **Google Play**: a new app with this package name (the first upload locks it).
6. **Zoho sign-in**: the IAM team whitelists the new Catalyst client ids.
