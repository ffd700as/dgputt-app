#!/usr/bin/env bash
set -euo pipefail

EMULATOR_HOST="${EMULATOR_HOST:-127.0.0.1}"
EMULATOR_PORT="${EMULATOR_PORT:-9000}"
PROJECT_ID="${PROJECT_ID:-dgputt-dev}"

BASE_URL="http://${EMULATOR_HOST}:${EMULATOR_PORT}/.json?ns=${PROJECT_ID}"

echo "Resetting RTDB emulator at ${BASE_URL}"
curl -sS -X PUT "${BASE_URL}" -d '{}' >/dev/null

echo "RTDB reset complete"
