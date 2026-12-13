/**
 * Applies the rating change for one two-player match, ported from
 * lib/services/compete/rating/player_rating_service.dart.
 *
 * Uses the same claim (matches/{id}/ratingUpdate) and player locks
 * (ratingLocks/{uid}) as the app, so a match is never rated twice even when
 * an older app version rates it at the same time.
 */
const admin = require("../firebaseAdmin");
const { computeRatingUpdate } = require("./ratingEngine");
const { asMap, isRealPlayer, playerFromRaw, updatedPlayerRatingMap } =
  require("./ratingStore");

const STALE_APPLY_CLAIM_MS = 15 * 1000;
const STALE_PLAYER_LOCK_MS = 15 * 1000;
const LOCK_RETRY_COUNT = 5;

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function loadExistingAudit(db, matchId) {
  const snap = await db.ref(`_competeMatches/ratingResults/${matchId}`).get();
  const value = snap.val();
  return value && typeof value === "object" ? value : null;
}

async function claimRatingUpdate(matchRef, playerAId, playerBId, nowMs) {
  const tx = await matchRef.child("ratingUpdate").transaction(
    (value) => {
      const raw = asMap(value);
      const status = String(raw.status ?? "");
      if (status === "applied") return undefined;
      if (status === "applying") {
        const claimedAt = Number(raw.claimedAt) || 0;
        if (nowMs - claimedAt <= STALE_APPLY_CLAIM_MS) return undefined;
      }
      return { status: "applying", playerAId, playerBId, claimedAt: nowMs };
    },
    undefined,
    false,
  );
  return tx.committed;
}

async function acquirePlayerLock(db, uid, matchId, nowMs) {
  const tx = await db.ref(`_competeMatches/ratingLocks/${uid}`).transaction(
    (value) => {
      const raw = asMap(value);
      if (Object.keys(raw).length > 0) {
        const existingMatchId = String(raw.matchId ?? "");
        const claimedAt = Number(raw.claimedAt) || 0;
        const isStale = nowMs - claimedAt > STALE_PLAYER_LOCK_MS;
        if (!isStale && existingMatchId !== matchId) return undefined;
      }
      return { matchId, claimedAt: nowMs };
    },
    undefined,
    false,
  );
  return tx.committed;
}

async function releaseLocks(db, uids) {
  if (uids.length === 0) return;
  const updates = {};
  for (const uid of uids) updates[`_competeMatches/ratingLocks/${uid}`] = null;
  await db.ref().update(updates);
}

async function acquirePlayerLocks(db, matchId, uids, nowMs) {
  for (let attempt = 0; attempt < LOCK_RETRY_COUNT; attempt++) {
    const acquired = [];
    let failed = false;
    for (const uid of uids) {
      if (!(await acquirePlayerLock(db, uid, matchId, nowMs))) {
        failed = true;
        break;
      }
      acquired.push(uid);
    }
    if (!failed) return true;
    await releaseLocks(db, acquired);
    await sleep(120 * (attempt + 1));
  }
  return false;
}

/**
 * @return {Promise<object|null>} the match rating audit (as stored in
 *   ratingResults/{matchId}), or null when nothing was rated.
 */
async function applyMatchRatingUpdate({
  matchId,
  playerAId,
  playerBId,
  outcomeForA,
  putts,
  avgDistanceMeters,
}) {
  if (!isRealPlayer(playerAId) || !isRealPlayer(playerBId)) return null;

  const db = admin.database();
  const matchRef = db.ref(`_competeMatches/matches/${matchId}`);
  const matchSnap = await matchRef.get();
  if (!matchSnap.exists()) return null;
  if (String(matchSnap.child("ratingUpdate/status").val() ?? "") === "applied") {
    return loadExistingAudit(db, matchId);
  }

  if (!(await claimRatingUpdate(matchRef, playerAId, playerBId, Date.now()))) {
    return loadExistingAudit(db, matchId);
  }

  const lockUids = [playerAId, playerBId].sort();
  if (!(await acquirePlayerLocks(db, matchId, lockUids, Date.now()))) {
    await matchRef.child("ratingUpdate").remove();
    return loadExistingAudit(db, matchId);
  }

  try {
    const [aSnap, bSnap] = await Promise.all([
      db.ref(`_competeMatches/ratings/${playerAId}`).get(),
      db.ref(`_competeMatches/ratings/${playerBId}`).get(),
    ]);
    const aRaw = asMap(aSnap.val());
    const bRaw = asMap(bSnap.val());
    const playerA = playerFromRaw(aRaw);
    const playerB = playerFromRaw(bRaw);
    const result = computeRatingUpdate({
      ratingA: playerA.rating,
      ratingB: playerB.rating,
      ratedMatchesPlayedA: playerA.ratedMatchesPlayed,
      ratedMatchesPlayedB: playerB.ratedMatchesPlayed,
      outcomeForA,
      putts,
      avgDistanceMeters,
    });

    const nowMs = Date.now();
    const audit = {
      matchId,
      playerAId,
      playerBId,
      ratingAOld: playerA.rating,
      ratingBOld: playerB.rating,
      ratingANew: result.newRatingA,
      ratingBNew: result.newRatingB,
      expectedA: result.expectedA,
      expectedB: result.expectedB,
      actualA: result.actualA,
      actualB: result.actualB,
      putts: result.putts,
      avgDistanceMeters: result.avgDistanceMeters,
      puttFactor: result.puttFactor,
      distanceFactor: result.distanceFactor,
      effectiveK: result.effectiveK,
      confidenceA: result.confidenceA,
      confidenceB: result.confidenceB,
      rawDeltaA: result.rawDeltaA,
      rawDeltaB: result.rawDeltaB,
      roundedDeltaA: result.roundedDeltaA,
      roundedDeltaB: result.roundedDeltaB,
      createdAt: new Date(nowMs).toISOString(),
    };

    const updates = {
      [`_competeMatches/ratings/${playerAId}`]: updatedPlayerRatingMap({
        existing: aRaw,
        playerId: playerAId,
        resultRating: result.newRatingA,
        ratedMatchesPlayed: playerA.ratedMatchesPlayed + 1,
        nowMs,
      }),
      [`_competeMatches/ratings/${playerBId}`]: updatedPlayerRatingMap({
        existing: bRaw,
        playerId: playerBId,
        resultRating: result.newRatingB,
        ratedMatchesPlayed: playerB.ratedMatchesPlayed + 1,
        nowMs,
      }),
      [`_competeMatches/matches/${matchId}/ratingUpdate`]: {
        status: "applied",
        roundedDeltaA: audit.roundedDeltaA,
        roundedDeltaB: audit.roundedDeltaB,
        playerAId,
        playerBId,
        appliedAt: admin.database.ServerValue.TIMESTAMP,
      },
      [`_competeMatches/ratingResults/${matchId}`]: audit,
    };
    for (const uid of lockUids) updates[`_competeMatches/ratingLocks/${uid}`] = null;
    await db.ref().update(updates);
    return audit;
  } catch (error) {
    console.error(`Rating match ${matchId} failed`, error);
    await releaseLocks(db, lockUids);
    await matchRef.child("ratingUpdate").remove();
    return loadExistingAudit(db, matchId);
  }
}

module.exports = { applyMatchRatingUpdate };
