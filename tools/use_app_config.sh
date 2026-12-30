#!/usr/bin/env bash
# Puts one saved set of the app's sign-in / Firebase config files into the project.
#
#   tools/use_app_config.sh new       com.jambav.blujem (redirect jambavblujem)
#   tools/use_app_config.sh current   com.dailyjumble.app (redirect dailyjumble)
#
# The files hold keys, so they are git-ignored and kept outside the repo in
# ~/WFH/BluJem-config/<set>/. The app id must match: use "new" only on the
# new-bundle-id branch (or once it is merged), "current" on main until then.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  new) SET=new-jambavblujem ;;
  current) SET=current-dailyjumble ;;
  *) echo "Usage: $0 new|current"; exit 1 ;;
esac
SRC="$HOME/WFH/BluJem-config/$SET"
[ -d "$SRC" ] || { echo "No saved set at $SRC"; exit 1; }
cp "$SRC"/app_configuration_*.properties android/app/src/main/assets/
cp "$SRC"/google-services.json android/app/
cp "$SRC"/AppConfiguration*.plist ios/Runner/
cp "$SRC"/GoogleService-Info.plist ios/Runner/
echo "Project now uses the $SET config."
