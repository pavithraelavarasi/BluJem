#!/bin/bash
# Builds the Android App Bundle for Google Play.
#
#   tools/build_play.sh
#
# A Play build differs from the direct-download APK (tools/publish_update.sh):
#   * no APK installer: REQUEST_INSTALL_PACKAGES and the FileProvider are removed
#     from the manifest, and the app asks Play for updates instead of its server
#   * pointed at the Production backend (FUNCTIONS_BASE_URL, below)
#   * code shrunk and obfuscated; the symbols are kept in build/symbols so crash
#     reports can be read later (keep that folder; it is not in git)
# The bundle is signed with the release key from android/local.properties; the
# build stops if that key is missing.
#
# Needs android/app/src/main/assets/app_configuration_production.properties
# (gitignored) for Google and Zoho sign-in.
#
# PRODUCTION_URL=… to build for another address.

set -euo pipefail
cd "$(dirname "$0")/.."
command -v flutter >/dev/null || export PATH="$HOME/development/flutter/bin:$PATH"

PRODUCTION_URL="${PRODUCTION_URL:-https://blujem-60058535742.catalystserverless.in}"

# Google and Zoho sign-in read the Production config issued by the Catalyst
# console (Settings > Android SDK / Mobile SDK, Production environment).
CONFIG=android/app/src/main/assets/app_configuration_production.properties
if [ ! -f "$CONFIG" ]; then
    echo "Missing $CONFIG (download it from the Catalyst console, Production). Not building a Play bundle without it." >&2
    exit 1
fi

flutter test
BLUJEM_STORE=1 flutter build appbundle --release \
    --dart-define=STORE_BUILD=true \
    --dart-define=FUNCTIONS_BASE_URL="$PRODUCTION_URL" \
    --dart-define=CATALYST_ENV=production \
    --obfuscate --split-debug-info=build/symbols

AAB=build/app/outputs/bundle/release/app-release.aab
echo "Built $AAB"
