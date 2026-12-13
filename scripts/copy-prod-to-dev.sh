#!/bin/bash
# Copies prod data into the dev Firebase project so changes can be tested on
# realistic data. Overwrites dev data. Run from the project root.
#
#   ./scripts/copy-prod-to-dev.sh
#
# Requires: firebase CLI (logged in) and gcloud CLI (logged in, access to both
# projects). The script asks before each step.
#
# What it does:
#   1. Removes the database-triggered functions in dev, so the import does not
#      recalculate stats or send notifications for every copied round/event.
#   2. Realtime Database: prod -> dev (overwrites the whole dev database).
#   3. Firestore: export prod, import into dev, then delete push tokens in dev
#      so dev can never push to real users.
#   4. Auth users: prod -> dev (same uids and passwords). Needs the password
#      hash parameters from the prod console.
#   5. Storage: league logos prod -> dev.
#   6. Redeploys the functions to dev.
#
# The copy contains real user data (e-mails). Keep access to dev limited.

set -euo pipefail

PROD=dgputt-e5c4f
DEV=dgputt-dev
DEV_NUMBER=124610436169
PROD_BUCKET=gs://dgputt-e5c4f.appspot.com
DEV_BUCKET=gs://dgputt-dev.firebasestorage.app
DB_TRIGGERS="updateStats updateJYLYRating updateStatsOnDelete sendLeagueEventNotification sendNewRoundNotification syncLeagueEventSummary syncDisplayNameClaim moveUserEmailToPrivate mirrorLeagueAdmins"

BLUE='\033[0;34m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'

step() { echo -e "\n${BLUE}== $1${NC}"; }
confirm() {
  read -r -p "$1 [Y/n] " r
  case "$r" in [nN]*) return 1 ;; *) return 0 ;; esac
}

for cmd in firebase gcloud; do
  command -v "$cmd" >/dev/null || { echo -e "${RED}$cmd mangler${NC}"; exit 1; }
done

TMP=$(mktemp -d)
TRIGGERS_REMOVED=false
REDEPLOYED=false
cleanup() {
  rm -rf "$TMP"
  if $TRIGGERS_REMOVED && ! $REDEPLOYED; then
    echo -e "\n${RED}Database-functions i dev er slettet og ikke deployet igjen.${NC}"
    echo "Kjør scriptet på nytt, eller: firebase deploy --only functions --project $DEV"
  fi
}
trap cleanup EXIT

echo -e "${YELLOW}Dette overskriver data i ${DEV} med data fra ${PROD}.${NC}"
read -r -p "Skriv '${DEV}' for å fortsette: " answer
[ "$answer" == "$DEV" ] || { echo "Avbrutt."; exit 1; }

step "1. Fjern database-functions i dev midlertidig"
if confirm "Slette $DB_TRIGGERS i $DEV?"; then
  # shellcheck disable=SC2086
  firebase functions:delete $DB_TRIGGERS --project "$DEV" --force || true
  TRIGGERS_REMOVED=true
else
  echo -e "${YELLOW}Uten dette regnes statistikk dobbelt og varsler sendes under importen.${NC}"
fi

step "2. Realtime Database"
if confirm "Kopiere hele RTDB fra prod til dev (sletter dev-RTDB først)?"; then
  firebase database:remove / --project "$DEV" --force
  python3 "$(dirname "$0")/rtdb_copy.py" "$PROD" "$DEV"
fi

step "3. Firestore"
if confirm "Kopiere Firestore fra prod til dev?"; then
  EXPORT="$PROD_BUCKET/firestore-copy-$(date +%Y%m%d-%H%M%S)"
  gcloud firestore export "$EXPORT" --project "$PROD"
  # Dev must be able to read the export. Depending on the project's age the
  # import runs as the Firestore service agent or the App Engine account.
  for member in "service-${DEV_NUMBER}@gcp-sa-firestore.iam.gserviceaccount.com" "${DEV}@appspot.gserviceaccount.com"; do
    for role in roles/storage.objectViewer roles/storage.legacyBucketReader; do
      gcloud storage buckets add-iam-policy-binding "$PROD_BUCKET" \
        --member="serviceAccount:$member" --role="$role" --quiet >/dev/null || true
    done
  done
  echo "Venter 30 sekunder på at tilgangene trer i kraft..."
  sleep 30
  gcloud firestore import "$EXPORT" --project "$DEV"
  gcloud storage rm -r "$EXPORT" --quiet
  echo "Sletter push-tokens i dev..."
  firebase firestore:delete fcm_tokens --recursive --project "$DEV" --force || true
  firebase firestore:delete users --recursive --project "$DEV" --force || true
  echo -e "${GREEN}Firestore kopiert (uten push-tokens).${NC}"
fi

step "4. Auth-brukere"
echo "Trenger hash-parametre fra prod: Authentication → Users → ⋮ → Password hash parameters."
if confirm "Kopiere brukere fra prod til dev?"; then
  read -r -p "base64_signer_key: " HASH_KEY
  read -r -p "base64_salt_separator: " SALT_SEP
  read -r -p "rounds: " ROUNDS
  read -r -p "mem_cost: " MEM_COST
  firebase auth:export "$TMP/users.json" --format=json --project "$PROD"
  firebase auth:import "$TMP/users.json" --project "$DEV" \
    --hash-algo=SCRYPT --hash-key="$HASH_KEY" --salt-separator="$SALT_SEP" \
    --rounds="$ROUNDS" --mem-cost="$MEM_COST"
  echo -e "${GREEN}Brukere kopiert. Brukere som finnes i dev med samme e-post og annen uid, feiler og må slettes i dev først.${NC}"
fi

step "5. Storage (ligalogoer)"
if confirm "Kopiere leagues/ fra prod til dev?"; then
  gcloud storage cp -r "$PROD_BUCKET/leagues" "$DEV_BUCKET/"
fi

step "6. Deploy functions til dev igjen"
if $TRIGGERS_REMOVED || confirm "Deploye functions til dev?"; then
  firebase deploy --only functions --project "$DEV" --force
  REDEPLOYED=true
fi

echo -e "\n${GREEN}Ferdig. Midlertidige filer er slettet.${NC}"
