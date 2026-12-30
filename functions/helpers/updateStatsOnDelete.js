/**
 * updateStatsOnDelete.js
 *
 * This Cloud Function listens for the soft-deletion of a user's round in the dgputt app (isDeleted: true).
 * When a round is marked as deleted, it updates user stats at different levels (total, year, month, day),
 * handles advanced game stats for 'jyly', recalculates personal bests, and finally removes the round from the database.
 *
 * Main logic:
 * - On soft-delete, decrement relevant stats at multiple granularities.
 * - For certain games (like 'jyly'), remove the round from advanced game stats.
 * - Recalculate PBs if needed.
 * - Safely handles missing or malformed data.
 * - Removes the round node after stat updates.
 */

const admin = require("./firebaseAdmin");
const {
  isLowestBest,
  countsForGame,
  countsInTotals,
} = require("./statsGameRules");


const num = (v) => {
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
};

const GAME = Object.freeze({
  AIM: 'aim',
  CORNHOLE: 'cornhole',
  CHARLOTTE: 'charlotte',
  JYLY: 'jyly',
});

const statsGameKey = (g) =>
  typeof g === 'string' && g.startsWith(GAME.AIM) ? GAME.AIM : g;

const isCornholeOrCharlotte = (g) =>
  typeof g === 'string' &&
  (g.startsWith(GAME.CORNHOLE) || g.startsWith(GAME.CHARLOTTE));

const roundDateString = (round) => {
  if (!round || !round.dateTime) {
    return '';
  }
  const date = new Date(round.dateTime);
  if (Number.isNaN(date.getTime())) {
    return '';
  }
  return date.toISOString().substring(0, 10);
};

const removeAimPuttsForRound = async (uid, roundId, round) => {
  const aimPuttsRef = admin.database().ref(`_aimPutts/${uid}`);
  const snapshot = await aimPuttsRef
    .orderByChild("roundId")
    .equalTo(roundId)
    .once("value");
  const updates = {};

  snapshot.forEach((child) => {
    updates[child.key] = null;
  });

  if (Object.keys(updates).length > 0) {
    await aimPuttsRef.update(updates);
    return;
  }

  await removeLegacyAimPuttsForRound(uid, roundId, round);
};

const removeLegacyAimPuttsForRound = async (uid, roundId, round) => {
  const dateString = roundDateString(round);
  const expectedPutts = num(round?.putts);
  if (!dateString || expectedPutts <= 0) {
    return;
  }

  const roundsRef = admin.database().ref(`_dgputt2/${uid}`);
  const sameDateRoundsSnapshot = await roundsRef
    .orderByChild("game")
    .startAt(GAME.AIM)
    .endAt(`${GAME.AIM}\uf8ff`)
    .once("value");
  let otherAimRoundOnSameDate = false;
  sameDateRoundsSnapshot.forEach((child) => {
    if (child.key === roundId) {
      return;
    }
    const value = child.val() || {};
    if (value.isDeleted === true) {
      return;
    }
    if (roundDateString(value) === dateString) {
      otherAimRoundOnSameDate = true;
    }
  });
  if (otherAimRoundOnSameDate) {
    return;
  }

  const legacySnapshot = await admin
    .database()
    .ref(`_aimPutts/${uid}`)
    .orderByChild("date")
    .equalTo(dateString)
    .once("value");
  const legacyUpdates = {};
  legacySnapshot.forEach((child) => {
    const value = child.val() || {};
    if (value.roundId) {
      return;
    }
    legacyUpdates[child.key] = null;
  });

  if (Object.keys(legacyUpdates).length !== expectedPutts) {
    return;
  }

  await admin.database().ref(`_aimPutts/${uid}`).update(legacyUpdates);
};

/**
 * Calculates the new personal best (PB) after a round is deleted.
 * Filters out the excluded round by its key and any round tagged as 'Incomplete'.
 * @param {string} uid - User ID
 * @param {string} gameType - Game type
 * @param {string} excludedKey - Round ID of the deleted round
 * @returns {number|null} - New PB or null if none
 */
const findNewPB = async (uid, gameType, excludedKey) => {
  const roundsRef = admin.database().ref(`_dgputt2/${uid}`);
  const normalizedGame = statsGameKey(gameType);
  const roundsQuery =
    normalizedGame === GAME.AIM
      ? roundsRef.orderByChild("game").startAt(GAME.AIM).endAt(`${GAME.AIM}\uf8ff`)
      : roundsRef.orderByChild("game").equalTo(gameType);
  const roundsSnapshot = await roundsQuery.once("value");
  const rounds = roundsSnapshot.val();
  if (!rounds) {
    return null;
  }

  // List game types where lowest score is PB, otherwise highest is PB
  const isLowestScoreGame = isLowestBest(gameType);

  const filteredScores = Object.entries(rounds)
    .filter(([key, round]) => {
      const tags = Array.isArray(round.tags) ? round.tags : [];
      return (
        key !== excludedKey &&
        round.isDeleted !== true &&
        countsInTotals(round) &&
        !tags.includes("Incomplete") &&
        Number.isFinite(Number(round.score))
      );
    })
    .map(([key, round]) => Number(round.score));

  if (filteredScores.length === 0) {
    return null;
  }
  const pb = isLowestScoreGame
    ? Math.min(...filteredScores)
    : Math.max(...filteredScores);
  return pb;
};

/**
 * Returns all stat refs to update: total, year, month, day.
 */
const getStatsRefs = (statsRef, year, month, day) => {
  return [
    statsRef,
    statsRef.child(year),
    statsRef.child(`${year}/${month}`),
    statsRef.child(`${year}/${month}/${day}`),
  ];
};

/**
 * Updates the stats at a given reference, decrementing values for the deleted round.
 * Handles advanced 'jyly' game round deletion and PB recalculation.
 * @param {import("firebase-admin/database").Reference} ref - Firebase ref to update
 * @param {object} roundData - Deleted round data
 * @param {string} uid - User ID
 * @param {string} roundId - Round ID
 */
const updateStats = async (ref, roundData, uid, roundId) => {
  try {
    const snapshot = await ref.once("value");
    let stats = snapshot.val();
    const statsSize = stats ? JSON.stringify(stats).length : 0;
    // console.log('updateStats: ref', ref.toString(), 'snapshot size:', statsSize, 'bytes');

    if (!stats) {
      console.warn('No stats found for', ref.toString());
      return;
    }

    // Handle advanced jyly round removal (parallelized)
    if (roundData.game === "jyly") {
      const advancedStatsRef = admin
        .database()
        .ref(`/_totalStats/user/${uid}/advancedGameStats/jyly/rounds`);
      const advancedStatsSnapshot = await advancedStatsRef.once("value");
      const rounds = advancedStatsSnapshot.val() || {};
      const removalPromises = [];
      for (const key of Object.keys(rounds)) {
        const r = rounds[key];
        if (r.dateTime === roundData.dateTime && r.score === roundData.score) {
          removalPromises.push(advancedStatsRef.child(key).remove());
        }
      }
      if (removalPromises.length > 0) {
        await Promise.all(removalPromises);
      }
    }

    // Decrement and update stats at this ref
    const prevRounds = stats.rounds || 0;
    stats.rounds = num(prevRounds) - 1;
    console.log(`updateStats: [${ref.toString()}] rounds updated from ${prevRounds} to ${stats.rounds}`);
    if (stats.rounds === 0) {
      await ref.remove();
      return;
    }
    stats.hits = num(stats.hits) - num(roundData.hits);
    stats.putts = num(stats.putts) - num(roundData.putts);
    stats.score = num(stats.score) - num(roundData.score);

    // Handle array stats, fallback to empty arrays if missing
    stats.hitsPerDst = (stats.hitsPerDst ?? []).map(
      (hits, i) => num(hits) - num(roundData.hitsPerDst?.[i])
    );
    stats.puttsPerDst = (stats.puttsPerDst ?? []).map(
      (putts, i) => num(putts) - num(roundData.puttsPerDst?.[i])
    );

    // Update statsPerGame. Incomplete rounds were never added there.
    const gameKey = statsGameKey(roundData.game);
    if (
      gameKey &&
      countsForGame(roundData) &&
      stats.statsPerGame &&
      stats.statsPerGame[gameKey]
    ) {
      let gameStats = stats.statsPerGame[gameKey];
      gameStats.rounds = num(gameStats.rounds) - 1;
      if (gameStats.rounds === 0) {
        delete stats.statsPerGame[gameKey];
      } else {
        gameStats.hits = num(gameStats.hits) - num(roundData.hits);
        gameStats.putts = num(gameStats.putts) - num(roundData.putts);
        gameStats.score = num(gameStats.score) - num(roundData.score);
        gameStats.hitsPerDst = (gameStats.hitsPerDst ?? []).map(
          (hits, i) => num(hits) - num(roundData.hitsPerDst?.[i])
        );
        gameStats.puttsPerDst = (gameStats.puttsPerDst ?? []).map(
          (putts, i) => num(putts) - num(roundData.puttsPerDst?.[i])
        );
        gameStats.hitsPerSequence = (gameStats.hitsPerSequence ?? []).map(
          (hits, i) => num(hits) - num(roundData.hitsPerSequence?.[i])
        );
        gameStats.puttsPerSequence = (gameStats.puttsPerSequence ?? []).map(
          (putts, i) => num(putts) - num(roundData.puttsPerSequence?.[i])
        );
        // Cornhole-specific fields
        if (isCornholeOrCharlotte(roundData.game)) {
          // Opponent total score
          gameStats.opponentScore = num(gameStats.opponentScore) - num(roundData.opponentScore);
          // Wins: only decrement if this round had win=true
          if (typeof roundData.win === 'boolean') {
            gameStats.wins = num(gameStats.wins) - (roundData.win === true ? 1 : 0);
          }
        }
        // If deleted round was PB, recalculate
        if (roundData.score === gameStats.pb) {
          const newPB = await findNewPB(uid, gameKey, roundId);
          gameStats.pb = newPB;
        }
        stats.statsPerGame[gameKey] = gameStats;
      }
    }

    // Update statsPerTag for all tags in this round
    if (Array.isArray(roundData.tags) && roundData.tags.length > 0) {
      stats.statsPerTag = stats.statsPerTag || {};
      roundData.tags.forEach((tag) => {
        if (!stats.statsPerTag[tag]) {
          return;
        }
        let tagStats = stats.statsPerTag[tag];
        tagStats.rounds = num(tagStats.rounds) - 1;
        if (tagStats.rounds === 0) {
          delete stats.statsPerTag[tag];
        } else {
          tagStats.hits = num(tagStats.hits) - num(roundData.hits);
          tagStats.putts = num(tagStats.putts) - num(roundData.putts);
          tagStats.score = num(tagStats.score) - num(roundData.score);
          tagStats.hitsPerDst = (tagStats.hitsPerDst ?? []).map(
            (hits, i) => num(hits) - num(roundData.hitsPerDst?.[i])
          );
          tagStats.puttsPerDst = (tagStats.puttsPerDst ?? []).map(
            (putts, i) => num(putts) - num(roundData.puttsPerDst?.[i])
          );
          tagStats.hitsPerSequence = (tagStats.hitsPerSequence ?? []).map(
            (hits, i) => num(hits) - num(roundData.hitsPerSequence?.[i])
          );
          tagStats.puttsPerSequence = (tagStats.puttsPerSequence ?? []).map(
            (putts, i) => num(putts) - num(roundData.puttsPerSequence?.[i])
          );
          stats.statsPerTag[tag] = tagStats;
        }
      });
    }

    await ref.update(stats);
    console.log('[updateStats] DB update sent:', ref.toString(), stats.rounds);
  } catch (e) {
    console.error('Error in updateStats for ref', ref.toString(), e.stack || e);
    throw e;
  }
};

/**
 * Cloud Function: updateStatsOnDelete
 * Listens for round soft-deletes, updates all user stats, and removes the round.
 */
const updateStatsOnDelete = async (change, context) => {
  const round = change.after.val();
  const { uid, roundId } = context.params;

  if (!round) {
    return;
  }

  // Only process if round was marked as deleted
  if (round.isDeleted) {
    const statsRef = admin.database().ref(`/_totalStats/user/${uid}`);
    const dateTime = new Date(round.dateTime);
    const year = dateTime.getFullYear().toString();
    const month = (dateTime.getMonth() + 1).toString();
    const day = dateTime.getDate().toString();

    // Update stats at all levels (day, month, year, total) in order (child to parent)
    const refs = getStatsRefs(statsRef, year, month, day);
    refs.forEach((ref) => {
      console.log('Calling updateStats for ref:', ref.toString());
    });
    // Run in order: day -> month -> year -> total
    // A round that never counted has nothing to take back.
    if (countsInTotals(round)) {
      for (const ref of refs.slice().reverse()) {
        await updateStats(ref, round, uid, roundId);
      }
    }

    if (statsGameKey(round.game) === GAME.AIM) {
      await removeAimPuttsForRound(uid, roundId, round);
    }

    // Only remove if isDeleted
    await admin.database().ref(`_dgputt2/${uid}/${roundId}`).remove();
  }
};

module.exports = updateStatsOnDelete;
