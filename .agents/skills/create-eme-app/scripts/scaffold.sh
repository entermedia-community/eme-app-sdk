#!/usr/bin/env bash
# Creates a new EME app in the plugins folder that contains eme-app-sdk, with
# the standard structure, the SDK login and a plugin descriptor.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: scaffold.sh <shortname> [options]
  <shortname>        lowercase words with hyphens; "inventory" creates eme-app-inventory
  --title TEXT       name shown to users (default: from the shortname)
  --org ID           reverse domain for mobile ids (default: world.eme)
  --platforms LIST   web, android, ios, comma separated (default: web)
  --repo URL         the app's git repo (default: eme-app-<shortname> in the server repo's GitHub org)
USAGE
}
fail() { echo "ERROR: $*" >&2; exit 1; }

[ $# -gt 0 ] || { usage >&2; exit 1; }
case "$1" in -h|--help) usage; exit 0 ;; esac
SHORT="${1#eme-app-}"; shift
TITLE="" ORG=world.eme PLATFORMS=web REPO=""
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || fail "$1 needs a value"
  case "$1" in
    --title) TITLE="$2" ;;
    --org) ORG="$2" ;;
    --platforms) PLATFORMS="$2" ;;
    --repo) REPO="$2" ;;
    *) usage >&2; fail "unknown option $1" ;;
  esac
  shift 2
done

[[ "$SHORT" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ ]] || fail "\"$SHORT\" must be lowercase words joined by hyphens"
[ "$SHORT" != sdk ] || fail "eme-app-sdk is the SDK, not an app"
APP="eme-app-$SHORT"
if [ -z "$TITLE" ]; then
  TITLE="$(printf '%s' "$SHORT" | tr - ' ' | awk '{for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2)} 1')"
fi
case "$TITLE" in *[\'\"\\\$]*) fail "the title cannot contain quotes, \\ or \$" ;; esac

SKILL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK="$(cd "$SKILL/../../.." && pwd)"
PLUGINS="$(dirname "$SDK")"
SERVER="$(dirname "$PLUGINS")"
[ "$(basename "$SDK")" = eme-app-sdk ] && [ "$(basename "$PLUGINS")" = plugins ] ||
  fail "run this from an eme-server's plugins/eme-app-sdk, not from $SDK"

for taken in "$PLUGINS/$APP" "$PLUGINS/$APP.json" "$SERVER/webapp/site/$APP"; do
  if [ -e "$taken" ] || [ -L "$taken" ]; then fail "the name $APP is taken: $taken exists"; fi
done

if ! command -v flutter >/dev/null 2>&1; then
  for dir in "$HOME/sdks/flutter" "$HOME/flutter" "$HOME/flutter/flutter" "$HOME/development/flutter" /opt/flutter /usr/local/flutter; do
    if [ -x "$dir/bin/flutter" ]; then export PATH="$dir/bin:$PATH"; break; fi
  done
fi
command -v flutter >/dev/null 2>&1 || fail "Flutter not found. Install it or add its bin folder to PATH"

if [ -z "$REPO" ]; then
  # An app belongs in the same GitHub org as the server it is made for.
  ORIGIN="$(git -C "$SERVER" remote get-url origin 2>/dev/null || true)"
  if [[ "$ORIGIN" =~ github\.com[:/]([^/]+)/ ]]; then
    REPO="https://github.com/${BASH_REMATCH[1]}/$APP.git"
  else
    fail "cannot tell the GitHub org from the server's origin; pass --repo"
  fi
fi

export T_APP_NAME="$APP" T_PACKAGE="${APP//-/_}" T_TITLE="$TITLE"
echo "*** Creating $APP ($TITLE) in $PLUGINS"
cd "$PLUGINS"
flutter create --empty --org "$ORG" --project-name "$T_PACKAGE" --platforms "$PLATFORMS" "$APP"
cd "$APP"
T_DART_SDK="$(sed -n 's/^  sdk: *\(\^.*\)$/\1/p' pubspec.yaml | head -1)"
[ -n "$T_DART_SDK" ] || fail "no Dart version in the generated pubspec.yaml"
export T_DART_SDK

rm -rf lib test
cp -R "$SKILL/templates/." .
grep -rlI '{{[A-Z_]*}}' pubspec.yaml README.md AGENTS.md dev.sh build.sh lib test | while IFS= read -r file; do
  perl -pi -e 's/\{\{([A-Z_]+)\}\}/$ENV{"T_$1"} \/\/ die "unknown token $1"/ge' "$file"
done
chmod +x dev.sh build.sh
if [ -f web/index.html ]; then
  perl -pi -e 's/<title>.*<\/title>/<title>$ENV{T_TITLE}<\/title>/' web/index.html
fi
if [ -f web/manifest.json ]; then
  perl -pi -e 's/("(?:short_)?name": )".*?"/$1"$ENV{T_TITLE}"/' web/manifest.json
fi

flutter pub get
dart format lib test >/dev/null
git init -q -b main
git remote add origin "$REPO"

printf '{\n\t"repo": "%s",\n\t"branch": "main"\n}\n' "$REPO" > "$PLUGINS/$APP.json"
IGNORE="$SERVER/.gitignore"
if ! grep -qxF "plugins/$APP/" "$IGNORE" 2>/dev/null; then
  if [ -s "$IGNORE" ] && [ -n "$(tail -c1 "$IGNORE")" ]; then echo >> "$IGNORE"; fi
  echo "plugins/$APP/" >> "$IGNORE"
fi

echo "*** Checking the new app"
LOG="$(mktemp)"
flutter analyze >"$LOG" 2>&1 &
ANALYZE=$!
TESTS=0; flutter test || TESTS=$?
ANALYSIS=0; wait "$ANALYZE" || ANALYSIS=$?
cat "$LOG"; rm -f "$LOG"
[ "$TESTS" = 0 ] && [ "$ANALYSIS" = 0 ] || fail "$APP was created, but its checks failed (see above)"
echo "*** $APP is ready in $PLUGINS/$APP"
echo "    Nothing is committed. plugins/$APP.json points at $REPO, which must exist before others can pull it."
