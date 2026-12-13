#!/usr/bin/env python3
"""One-off backfill of Firestore leagueAdmins/{leagueId} (league logos: only league admins may change them).

The mirrorLeagueAdmins function keeps leagueAdmins in step with
/_leagues/{leagueId}/admins from the moment it is deployed. This script writes
the same document for every league that already exists, so storage.rules can
check league admins for old leagues too.

Dry run by default: prints what it would do and writes nothing. Safe to run
again: it writes the same documents as the function.

    python3 scripts/backfill_league_admins.py dev            # dry run against dev
    python3 scripts/backfill_league_admins.py dev --apply    # write to dev

Needs the firebase CLI (reads the Realtime Database) and gcloud logged in with
access to the project (writes Firestore through its REST API). Deploy the
mirrorLeagueAdmins function before running with --apply.
"""
import json
import os
import subprocess
import sys
import tempfile
import re
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

PROJECTS = {"dev": "dgputt-dev", "prod": "dgputt-e5c4f"}
BATCH = 400
RESERVED_ID = re.compile(r"^__.*__$")

if len(sys.argv) < 2 or sys.argv[1] not in PROJECTS:
    sys.exit("Bruk: python3 scripts/backfill_league_admins.py dev|prod [--apply]")
project = PROJECTS[sys.argv[1]]
apply = "--apply" in sys.argv
tmp = tempfile.mkdtemp()


def get(path, shallow=False):
    f = os.path.join(tmp, path.strip("/").replace("/", "_") + ".json")
    cmd = ["firebase", "database:get", path, "--project", project, "--output", f]
    if shallow:
        cmd.append("--shallow")
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        sys.exit(f"Lesing av {path} feilet:\n{res.stderr}")
    with open(f) as fh:
        return json.load(fh)


def admin_map(value):
    """Must match adminMap in functions/helpers/mirrorLeagueAdmins.js."""
    if isinstance(value, list):
        items = value
    elif isinstance(value, dict):
        items = list(value.values())
    else:
        items = []
    return {uid: True for uid in items if isinstance(uid, str) and uid.strip()}


def commit(writes, token):
    url = (f"https://firestore.googleapis.com/v1/projects/{project}"
           f"/databases/(default)/documents:commit")
    req = urllib.request.Request(
        url,
        data=json.dumps({"writes": writes}).encode(),
        method="POST",
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "x-goog-user-project": project,
        },
    )
    try:
        with urllib.request.urlopen(req) as res:
            res.read()
    except urllib.error.HTTPError as e:
        sys.exit(f"Skriving til Firestore feilet ({e.code}):\n{e.read().decode()}")


print(f"Leser liga-id-er fra {project} ...")
all_ids = sorted((get("/_leagues", shallow=True) or {}).keys())
# Firestore does not allow document ids like __name__. The app uses
# __single_events__ as a placeholder id, and it is not a real league.
skipped = [lid for lid in all_ids if RESERVED_ID.match(lid)]
league_ids = [lid for lid in all_ids if not RESERVED_ID.match(lid)]
if skipped:
    print(f"Hopper over (ikke gyldig dokument-id i Firestore): {', '.join(skipped)}")
print(f"Ligaer: {len(league_ids)}. Leser admins ...")

with ThreadPoolExecutor(max_workers=8) as pool:
    admins = dict(zip(
        league_ids,
        pool.map(lambda lid: admin_map(get(f"/_leagues/{lid}/admins")), league_ids),
    ))

without = [lid for lid, uids in admins.items() if not uids]
print(f"Ligaer med admins:    {len(league_ids) - len(without)}")
print(f"Ligaer uten admins:   {len(without)}" + (f" ({', '.join(without[:10])})" if without else ""))

if not apply:
    print("\nTørrkjøring. Ingenting er skrevet. Kjør med --apply for å skrive.")
    sys.exit(0)

token = subprocess.run(
    ["gcloud", "auth", "print-access-token"], capture_output=True, text=True, check=True,
).stdout.strip()

doc_root = f"projects/{project}/databases/(default)/documents/leagueAdmins"
writes = [
    {
        "update": {
            "name": f"{doc_root}/{lid}",
            "fields": {
                "uids": {"mapValue": {"fields": {uid: {"booleanValue": True} for uid in uids}}},
            },
        }
    }
    for lid, uids in admins.items()
]

print(f"\nSkriver {len(writes)} dokumenter til Firestore i {project} ...")
for i in range(0, len(writes), BATCH):
    commit(writes[i:i + BATCH], token)
    print(f"  {min(i + BATCH, len(writes))}/{len(writes)}")
print("Ferdig.")
