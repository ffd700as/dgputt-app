/**
 * Rates one round of a field event (Stormputt, Stations), ported from
 * lib/services/compete/rating/field_rating_service.dart.
 *
 * Uses the same claim (fieldEvents/{ratingId}), audit
 * (fieldRatingResults/{ratingId}) and per-player ledger as the app, so a
 * round is never rated twice even when an older app version rates it too.
 */
const admin = require("../firebaseAdmin");
const { CONFIG, computeFieldRatingUpdate } = require("./ratingEngine");
const {
  asMap,
  toInt,
  isRealPlayer,
  playerFromRaw,
  updatedPlayerRatingMap,
  ledgerHolds,
  ledgerHasEntry,
  ledgerWithApplied,
  ledgerWithReversed,
} = require("./ratingStore");

const STALE_CLAIM_MS = 60 * 1000;
const RATING_ALGORITHM_VERSION = 1;
const APPLY_CHUNK_SIZE = 20;

const claimPath = (ratingId) => `_competeMatches/fieldEvents/${ratingId}`;
const auditPath = (ratingId) => `_competeMatches/fieldRatingResults/${ratingId}`;

/**
 * 32-bit FNV-1a over the sorted uid:score pairs plus the configuration.
 * Must match FieldRatingService.resultsHash in the app.
 */
function resultsHash({ entrants, putts, avgDistanceMeters, format }) {
  const parts = entrants.map((e) => `${e.uid}:${e.score}`).sort();
  const config =
    `v${RATING_ALGORITHM_VERSION}|${format}|putts=${putts}|` +
    `dist=${avgDistanceMeters.toFixed(4)}`;
  const input = `${parts.join("|")}#${config}`;
  let hash = 0x811c9dc5;
  for (let i = 0; i < input.length; i++) {
    hash = (hash ^ input.charCodeAt(i)) >>> 0;
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }
  return hash.toString(16).padStart(8, "0");
}

function claimState(claim) {
  const raw = asMap(claim);
  const applied = new Set();
  for (const [uid, value] of Object.entries(asMap(raw.players))) {
    if (asMap(value).applied === true) applied.add(uid);
  }
  return {
    status: String(raw.status ?? ""),
    resultsHash: String(raw.resultsHash ?? ""),
    summariesWritten: raw.summariesWritten === true,
    appliedUids: applied,
  };
}

const isNoOpFor = (s, hash) => s.status === "applied" && s.resultsHash === hash;
const isCorrectionFor = (s, hash) => s.resultsHash !== "" && s.resultsHash !== hash;
const isResumeFor = (s, hash) => !isCorrectionFor(s, hash) && s.resultsHash === hash;

/** Whether this player's rating still has to move for ratingId. */
function shouldMoveRating(raw, { ratingId, token, reversing, legacyApplied }) {
  const holds = ledgerHolds(raw, ratingId, token);
  if (!reversing) return !holds;
  if (holds) return true;
  return legacyApplied === true && !ledgerHasEntry(raw, ratingId);
}

async function loadAudit(db, ratingId) {
  const value = (await db.ref(auditPath(ratingId)).get()).val();
  return value && typeof value === "object" ? value : null;
}

async function claim(db, { ratingId, hash, meta, fieldSize, nowMs }) {
  const tx = await db.ref(claimPath(ratingId)).transaction(
    (value) => {
      const raw = asMap(value);
      const status = String(raw.status ?? "");
      const storedHash = String(raw.resultsHash ?? "");
      if (status === "applied" && storedHash === hash) return undefined;
      if (status === "applying") {
        const claimedAt = Number(raw.claimedAt) || 0;
        if (nowMs - claimedAt <= STALE_CLAIM_MS) return undefined;
      }
      const next = {
        status: "applying",
        eventId: meta.eventId,
        eventPath: meta.eventPath,
        roundIndex: meta.roundIndex,
        format: meta.format,
        fieldSize,
        resultsHash: hash,
        claimedAt: nowMs,
      };
      // A resume of the same result keeps the applied flags.
      if (storedHash === hash && raw.players != null) next.players = raw.players;
      return next;
    },
    undefined,
    false,
  );
  return tx.committed;
}

/** Moves one player's rating by delta, once and only once. */
async function applyDelta(db, {
  uid,
  delta,
  matchesDelta,
  nowMs,
  ratingId,
  token,
  reversing = false,
  legacyApplied = false,
}) {
  await db.ref(`_competeMatches/ratings/${uid}`).transaction(
    (value) => {
      const raw = asMap(value);
      if (!shouldMoveRating(raw, { ratingId, token, reversing, legacyApplied })) {
        return undefined;
      }
      const currentRating = toInt(raw.rating) ?? CONFIG.initialRating;
      const played = toInt(raw.ratedMatchesPlayed) ?? 0;
      const nextPlayed = played + matchesDelta;
      return updatedPlayerRatingMap({
        existing: raw,
        playerId: uid,
        resultRating: currentRating + delta,
        ratedMatchesPlayed: nextPlayed < 0 ? 0 : nextPlayed,
        nowMs,
        fieldEvents: reversing
          ? ledgerWithReversed(raw, ratingId, nowMs)
          : ledgerWithApplied(raw, ratingId, token, nowMs),
      });
    },
    undefined,
    false,
  );
}

async function reverse(db, audit, legacyApplied) {
  const nowMs = Date.now();
  for (const player of Object.values(asMap(audit.players))) {
    await applyDelta(db, {
      uid: player.uid,
      delta: -(toInt(player.roundedDelta) ?? 0),
      matchesDelta: -1,
      nowMs,
      ratingId: audit.ratingId,
      token: audit.resultsHash,
      reversing: true,
      legacyApplied: legacyApplied.has(player.uid),
    });
  }
}

async function readRatings(db, uids) {
  const out = {};
  for (let i = 0; i < uids.length; i += 20) {
    const chunk = uids.slice(i, i + 20);
    const snaps = await Promise.all(
      chunk.map((uid) => db.ref(`_competeMatches/ratings/${uid}`).get()),
    );
    chunk.forEach((uid, j) => {
      out[uid] = asMap(snaps[j].val());
    });
  }
  return out;
}

/**
 * @param {{ratingId: string, entrants: {uid: string, score: number}[],
 *   putts: number, avgDistanceMeters: number,
 *   meta: {eventId: string, eventPath: string, roundIndex: number,
 *   format: string}}} input
 * @return {Promise<{status: "applied"|"unchanged"|"skipped",
 *   audit: object|null}>}
 */
async function applyFieldRatingUpdate({
  ratingId,
  entrants,
  putts,
  avgDistanceMeters,
  meta,
}) {
  const realEntrants = entrants.filter((e) => isRealPlayer(e.uid));
  if (realEntrants.length < CONFIG.fieldMinEntrants) {
    return { status: "skipped", audit: null };
  }

  const db = admin.database();
  const hash = resultsHash({
    entrants: realEntrants,
    putts,
    avgDistanceMeters,
    format: meta.format,
  });
  const claimRef = db.ref(claimPath(ratingId));
  const pre = claimState((await claimRef.get()).val());

  // A re-finish with no score edits.
  if (isNoOpFor(pre, hash)) {
    return {
      status: "unchanged",
      audit: pre.summariesWritten ? null : await loadAudit(db, ratingId),
    };
  }

  const preAudit = await loadAudit(db, ratingId);
  const nowMs = Date.now();
  const claimed = await claim(db, {
    ratingId,
    hash,
    meta,
    fieldSize: realEntrants.length,
    nowMs,
  });
  if (!claimed) return { status: "skipped", audit: null };

  if (isCorrectionFor(pre, hash) && preAudit) {
    await reverse(db, preAudit, pre.appliedUids);
  }

  const resuming = isResumeFor(pre, hash) && preAudit != null;
  const alreadyApplied = resuming ? pre.appliedUids : new Set();

  let audit;
  if (resuming) {
    audit = preAudit;
  } else {
    const raw = await readRatings(db, realEntrants.map((e) => e.uid));
    const result = computeFieldRatingUpdate({
      entrants: realEntrants.map((e) => {
        const rating = playerFromRaw(raw[e.uid]);
        return {
          uid: e.uid,
          rating: rating.rating,
          ratedMatchesPlayed: rating.ratedMatchesPlayed,
          score: e.score,
        };
      }),
      putts,
      avgDistanceMeters,
    });
    const players = {};
    for (const p of result.players) players[p.uid] = p;
    audit = {
      ratingId,
      eventId: meta.eventId,
      eventPath: meta.eventPath,
      roundIndex: meta.roundIndex,
      format: meta.format,
      fieldSize: result.fieldSize,
      resultsHash: hash,
      putts: result.putts,
      avgDistanceMeters: result.avgDistanceMeters,
      puttFactor: result.puttFactor,
      distanceFactor: result.distanceFactor,
      effectiveK: result.effectiveK,
      players,
      createdAt: new Date(nowMs).toISOString(),
    };
    await db.ref(auditPath(ratingId)).set(audit);
  }

  const pending = Object.values(asMap(audit.players)).filter(
    (p) => !alreadyApplied.has(p.uid),
  );
  for (let i = 0; i < pending.length; i += APPLY_CHUNK_SIZE) {
    await Promise.all(
      pending.slice(i, i + APPLY_CHUNK_SIZE).map(async (p) => {
        // A zero delta still counts as a rated round played.
        await applyDelta(db, {
          uid: p.uid,
          delta: toInt(p.roundedDelta) ?? 0,
          matchesDelta: 1,
          nowMs,
          ratingId,
          token: hash,
        });
        await claimRef.child(`players/${p.uid}/applied`).set(true);
      }),
    );
  }

  await claimRef.update({
    status: "applied",
    appliedAt: admin.database.ServerValue.TIMESTAMP,
  });
  return { status: "applied", audit };
}

module.exports = { applyFieldRatingUpdate, resultsHash, shouldMoveRating };
