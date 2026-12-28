#!/usr/bin/env bash
# Builds the release web app for /site/<name>/ on the EME server this folder is
# a plugin of. The app talks to the server that serves it.
#   ./build.sh          build only
#   ./build.sh --link   build and publish it at webapp/site/<name>
#   NAME=app ./build.sh --link   use /site/app/ instead of /site/{{APP_NAME}}/
set -euo pipefail
cd "$(dirname "$0")"

NAME="${NAME:-{{APP_NAME}}}"
SITE=../../webapp/site
LINK="$SITE/$NAME"
TARGET="../../plugins/{{APP_NAME}}/build/web"

if [ "${1:-}" = "--link" ]; then
  if [ ! -d "$SITE" ]; then
    echo "No webapp/site here: this app is not inside an eme-server's plugins folder." >&2
    exit 1
  fi
  # Only ever replace this app's own link.
  if [ -e "$LINK" ] || [ -L "$LINK" ]; then
    if [ "$(readlink "$LINK" || true)" != "$TARGET" ]; then
      echo "webapp/site/$NAME already exists and is not this app's link. Choose another NAME." >&2
      exit 1
    fi
  fi
fi

flutter build web --release --base-href "/site/$NAME/"
# With a wrong base the page loads but stays blank.
grep -q "<base href=\"/site/$NAME/\">" build/web/index.html

if [ "${1:-}" = "--link" ]; then
  ln -sfn "$TARGET" "$LINK"
  echo "Published at /site/$NAME/"
fi
