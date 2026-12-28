#!/usr/bin/env bash
# Runs the web app against an EME server, by default the local one.
#   ./dev.sh [-p port] [-s https://host]
set -euo pipefail
cd "$(dirname "$0")"

PORT=3000
SERVER=http://localhost:8080
while getopts "p:s:" option; do
  case "$option" in
    p) PORT="$OPTARG" ;;
    s) SERVER="${OPTARG%/}" ;;
    *) echo "Usage: $0 [-p port] [-s https://host]" >&2; exit 1 ;;
  esac
done

exec flutter run -d web-server --web-port="$PORT" --dart-define=EME_SERVER="$SERVER"
