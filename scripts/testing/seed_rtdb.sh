#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <fixture-json-file>"
  exit 1
fi

FIXTURE_FILE="$1"
if [[ ! -f "$FIXTURE_FILE" ]]; then
  echo "Fixture not found: $FIXTURE_FILE"
  exit 1
fi

EMULATOR_HOST="${EMULATOR_HOST:-127.0.0.1}"
EMULATOR_PORT="${EMULATOR_PORT:-9000}"
PROJECT_ID="${PROJECT_ID:-dgputt-dev}"

BASE_URL="http://${EMULATOR_HOST}:${EMULATOR_PORT}/.json?ns=${PROJECT_ID}"

echo "Seeding RTDB emulator at ${BASE_URL} from ${FIXTURE_FILE}"
curl -sS -X PUT "${BASE_URL}" --data-binary "@${FIXTURE_FILE}" >/dev/null

echo "RTDB seed complete"
