#!/bin/sh
# Generates Almanac.xcodeproj, injecting machine-specific values from .env (see .env.example).
set -e
cd "$(dirname "$0")"
if [ -f .env ]; then set -a; . ./.env; set +a; fi
export DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}"
[ -n "$DEVELOPMENT_TEAM" ] || echo "note: DEVELOPMENT_TEAM is empty (set it in .env to sign for a device or the Mac)" >&2
xcodegen generate "$@"
