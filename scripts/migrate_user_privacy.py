#!/usr/bin/env python3
"""One-off migration for user privacy (e-mail out of _users, unique display names).

1. Copies e-mail from /_users/{uid}/email to /_usersPrivate/{uid}/email.
2. Builds /_displayNames/{key}: uid from existing display names. When several
   users have the same name, the one who registered first keeps it; the others
   are listed in the report.
3. Removes /_users/{uid}/email.

Dry run by default: prints what it would do and writes nothing. Safe to run
again: e-mails already moved and names already claimed are left as they are.

    python3 scripts/migrate_user_privacy.py dev            # dry run against dev
    python3 scripts/migrate_user_privacy.py dev --apply    # write to dev

Deploy the functions (syncDisplayNameClaim, moveUserEmailToPrivate) and the
database rules before running with --apply, so users who sign up or rename
during the migration are handled too.
"""
import json
import os
import re
import subprocess
import sys
import tempfile

PROJECTS = {"dev": "dgputt-dev", "prod": "dgputt-e5c4f"}
CHUNK = 2000
# Each removed /_users/{uid}/email fires the moveUserEmailToPrivate trigger,
# and a single write may not fire more than 1000 functions.
TRIGGERING_CHUNK = 500

if len(sys.argv) < 2 or sys.argv[1] not in PROJECTS:
    sys.exit("Bruk: python3 scripts/migrate_user_privacy.py dev|prod [--apply]")
project = PROJECTS[sys.argv[1]]
apply = "--apply" in sys.argv
tmp = tempfile.mkdtemp()


def display_name_key(name):
    """Must match displayNameKey (functions) and DisplayNameService.keyFor (app)."""
    if not isinstance(name, str):
        return None
    normalized = name.strip().lower()
    if not normalized:
        return None
    return re.sub(
        r"[\x00-\x1f\x7f%.#$\[\]/]",
        lambda m: "%{:02X}".format(ord(m.group(0))),
        normalized,
    )


def get(path):
    f = os.path.join(tmp, "get.json")
    res = subprocess.run(
        ["firebase", "database:get", path, "--project", project, "--output", f],
        capture_output=True, text=True,
    )
    if res.returncode != 0:
        sys.exit(f"Lesing av {path} feilet:\n{res.stderr}")
    with open(f) as fh:
        return json.load(fh)


def update(path, data, label, chunk=CHUNK):
    items = list(data.items())
    for i in range(0, len(items), chunk):
        f = os.path.join(tmp, "update.json")
        with open(f, "w") as fh:
            json.dump(dict(items[i:i + chunk]), fh)
        res = subprocess.run(
            ["firebase", "database:update", path, f, "--project", project, "--force"],
            capture_output=True, text=True,
        )
        if res.returncode != 0:
            sys.exit(f"Skriving til {path} feilet:\n{res.stdout}\n{res.stderr}")
        print(f"  {label}: {min(i + chunk, len(items))}/{len(items)}")


print(f"Leser /_users og /_displayNames fra {project} ...")
users = get("/_users") or {}
claims = get("/_displayNames") or {}

private, email_removals, new_claims, duplicates, unusable = {}, {}, {}, {}, []

# Earliest registration keeps a shared name.
ordered = sorted(users.items(), key=lambda kv: (str((kv[1] or {}).get("created") or "9999"), kv[0]))
for uid, user in ordered:
    if not isinstance(user, dict):
        continue
    email = user.get("email")
    if email:
        private[f"{uid}/email"] = email
        email_removals[f"{uid}/email"] = None

    name = user.get("displayName")
    key = display_name_key(name)
    if key is None:
        if name not in (None, ""):
            unusable.append(uid)
        continue
    owner = claims.get(key) or new_claims.get(key)
    if owner is None:
        new_claims[key] = uid
    elif owner != uid:
        duplicates.setdefault(key, [owner]).append(uid)

print()
print(f"Brukere:                       {len(users)}")
print(f"E-poster som flyttes:          {len(private)}")
print(f"Navn som allerede er claimet:  {len(claims)}")
print(f"Nye navne-claims:              {len(new_claims)}")
print(f"Navn delt av flere brukere:    {len(duplicates)}")
for key, uids in sorted(duplicates.items()):
    print(f"  '{key}': beholdes av {uids[0]}, også brukt av {', '.join(uids[1:])}")
if unusable:
    print(f"Navn som ikke kunne brukes:    {len(unusable)} ({', '.join(unusable[:10])})")

if not apply:
    print("\nTørrkjøring. Ingenting er skrevet. Kjør med --apply for å skrive.")
    sys.exit(0)

print(f"\nSkriver til {project} ...")
update("/_usersPrivate", private, "e-post kopiert")
update("/_displayNames", new_claims, "navn claimet")
update("/_users", email_removals, "e-post fjernet fra _users", chunk=TRIGGERING_CHUNK)
print("Ferdig.")
