# Regeltester

Tester `database.rules.json`, `firestore.rules` og `storage.rules` mot Firebase-emulatoren.
Hver test beskriver hvem som skal kunne gjøre hva. Se `docs/FIREBASE_SECURITY_PLAN.md`.

Første gang:

```bash
cd rules-tests && npm install && cd ..
```

Kjør fra rotmappen (krever Java):

```bash
firebase emulators:exec --only database,firestore,storage --project demo-dgputt "npm --prefix rules-tests test"
```

`demo-dgputt` er et lokalt demoprosjekt. Ingenting sendes til dev eller prod.
