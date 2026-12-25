const admin = require("./firebaseAdmin");
const {
  isLowestBest,
  globalGameKey,
  countsInTotals,
} = require("./statsGameRules");

/**
 * Initialize or update statistics for a given category and key based on a round.
 * Supports aggregating hits, putts, scores, sequences, and wins.
 * Optionally tracks personal best (pb) for games.
 * 
 * @param {string} category - The category of stats (e.g., "game", "tag").
 * @param {string} key - The specific key within the category.
 * @param {Object} round - The round data to update stats from.
 * @param {Function} operation - The operation function (e.g., add or subtract).
 * @param {Object} statsObj - The stats object to update.
 * @param {boolean} includePB - Whether to include personal best tracking.
 */
function initOrUpdateStats(
  category,
  key,
  round,
  operation,
  statsObj,
  includePB = false
) {
  // Initialize stats object for the key if it doesn't exist
  if (!statsObj[key]) {
    const hitsPerSeqLength = round.hitsPerSequence
      ? round.hitsPerSequence.length
      : 0;
    const puttsPerSeqLength = round.puttsPerSequence
      ? round.puttsPerSequence.length
      : 0;
    statsObj[key] = {
      hits: 0,
      hitsPerDst: Array(12).fill(0),
      putts: 0,
      puttsPerDst: Array(12).fill(0),
      rounds: 0,
      score: 0,
      opponentScore: 0,
      hitsPerSequence: Array(hitsPerSeqLength).fill(0),
      puttsPerSequence: Array(puttsPerSeqLength).fill(0),
      wins: 0, // NEW: track wins for per-game buckets (used by cornhole*)
    };

    // Initialize personal best (pb) for game category if requested
    if (category === "game" && includePB) {
      if (round.tags && round.tags.includes("Incomplete")) {
        statsObj[key].pb = 0;
      } else if (
        (round.tags && !round.tags.includes("Incomplete")) ||
        !round.tags
      ) {
        statsObj[key].pb = round.score || 0;
        if (key.startsWith("streak")) {
          statsObj[key].pbFinishedEarly = round.finishedEarly || false;
        }
      }
    }
  }

  // Update hits and putts per sequence for game category with pb included
  if (
    category === "game" &&
    includePB &&
    round.hitsPerSequence &&
    round.puttsPerSequence
  ) {
    statsObj[key].hitsPerSequence =
      statsObj[key].hitsPerSequence ||
      Array(round.hitsPerSequence.length).fill(0);
    statsObj[key].puttsPerSequence =
      statsObj[key].puttsPerSequence ||
      Array(round.puttsPerSequence.length).fill(0);

    for (let i = 0; i < round.hitsPerSequence.length; i++) {
      statsObj[key].hitsPerSequence[i] = operation(
        statsObj[key].hitsPerSequence[i] || 0,
        round.hitsPerSequence[i] || 0
      );
      statsObj[key].puttsPerSequence[i] = operation(
        statsObj[key].puttsPerSequence[i] || 0,
        round.puttsPerSequence[i] || 0
      );
    }
  }

  // Update aggregate hits, putts, rounds, and score
  statsObj[key].hits = operation(statsObj[key].hits, round.hits);
  statsObj[key].putts = operation(statsObj[key].putts, round.putts);
  statsObj[key].rounds = operation(statsObj[key].rounds, 1);
  statsObj[key].score = operation(statsObj[key].score, round.score);

  // Update hits and putts per distance buckets
  for (let i = 0; i < statsObj[key].hitsPerDst.length; i++) {
    statsObj[key].hitsPerDst[i] = operation(
      statsObj[key].hitsPerDst[i],
      round.hitsPerDst[i] || 0
    );
    statsObj[key].puttsPerDst[i] = operation(
      statsObj[key].puttsPerDst[i],
      round.puttsPerDst[i] || 0
    );
  }

  // NEW: update wins and opponentScore for Cornhole/Charlotte game buckets (keys like 'cornhole*' or 'charlotte*')
  if (
    category === "game" &&
    (key.startsWith("cornhole") || key.startsWith("charlotte"))
  ) {
    // Safely update opponent score, avoiding NaN
    const prevOpp = Number.isFinite(Number(statsObj[key].opponentScore))
      ? Number(statsObj[key].opponentScore)
      : 0;
    const deltaOpp = Number.isFinite(Number(round.opponentScore))
      ? Number(round.opponentScore)
      : 0;
    statsObj[key].opponentScore = operation(prevOpp, deltaOpp);

    // Update wins count if explicit boolean win provided
    if (typeof round.win === "boolean") {
      if (round.win === true) {
        statsObj[key].wins = operation(statsObj[key].wins || 0, 1);
      } else {
        // loss or tie -> add 0 (safe for deletes)
        statsObj[key].wins = operation(statsObj[key].wins || 0, 0);
      }
    }
  }

  // Update personal best (pb) for game if applicable and round is not incomplete
  if (category === "game" && includePB) {
    if (round.tags && round.tags.includes("Incomplete")) {
      return;
    } else if (
      (round.tags && !round.tags.includes("Incomplete")) ||
      !round.tags
    ) {
      // For certain games, lower score is better (see statsGameRules)
      if (
        isLowestBest(round.game) &&
        round.score < (statsObj[round.game]?.pb || Infinity)
      ) {
        statsObj[round.game].pb = round.score;
      } else if (
        // For other games, higher score is better
        !isLowestBest(round.game) &&
        round.score > (statsObj[round.game]?.pb || 0)
      ) {
        statsObj[round.game].pb = round.score;
        if (round.game.startsWith("streak")) {
          statsObj[round.game].pbFinishedEarly = round.finishedEarly || false;
        }
      }
    }
  }
}

/**
 * Compute updated statistics based on a round and an operation.
 * Aggregates stats globally and per game/tag as needed.
 * 
 * @param {Object} round - The round data.
 * @param {Function} operation - Operation function (add or subtract).
 * @param {Object} stats - Existing stats to update.
 * @param {boolean} includePerGameTag - Whether to include per-game and per-tag stats.
 * @param {boolean} includePB - Whether to include personal best tracking.
 * @returns {Object} Updated stats object.
 */
function computeStats(
  round,
  operation,
  stats,
  includePerGameTag,
  includePB = false
) {
  // Initialize aggregate stats from existing or defaults
  let hits = stats.hits || 0;
  let hitsPerDst = stats.hitsPerDst || Array(12).fill(0);
  let putts = stats.putts || 0;
  let puttsPerDst = stats.puttsPerDst || Array(12).fill(0);
  let score = stats.score || 0;
  let rounds = stats.rounds || 0;
  let statsPerGame = stats.statsPerGame || {};
  let statsPerTag = stats.statsPerTag || {};

  // Update aggregate stats using the operation
  hits = operation(hits, round.hits);
  putts = operation(putts, round.putts);
  score = operation(score, round.score);
  rounds = operation(rounds, 1);

  // Update per-game stats if game is specified
  if (round.game) {
    initOrUpdateStats(
      "game",
      round.game,
      round,
      operation,
      statsPerGame,
      includePB
    );
  }

  // Update per-tag stats for each tag in the round
  if (round.tags && Array.isArray(round.tags)) {
    for (const tag of round.tags) {
      initOrUpdateStats("tag", tag, round, operation, statsPerTag);
    }
  }

  // Update hits and putts per distance buckets
  for (let i = 0; i < hitsPerDst.length; i++) {
    hitsPerDst[i] = operation(hitsPerDst[i], round.hitsPerDst[i] || 0);
    puttsPerDst[i] = operation(puttsPerDst[i], round.puttsPerDst[i] || 0);
  }

  // Return updated stats object, including per-game/tag if requested
  return includePerGameTag
    ? {
        hits,
        hitsPerDst,
        putts,
        puttsPerDst,
        score,
        rounds,
        statsPerGame,
        statsPerTag,
      }
    : {
        hits,
        hitsPerDst,
        putts,
        puttsPerDst,
        score,
        rounds,
      };
}

/**
 * Update statistics at a specific database path.
 * Reads existing stats, computes new values, and writes updates.
 * Also updates per-game and per-tag stats unless at day-level.
 * 
 * @param {string} root - Root database path.
 * @param {string} path - Specific path under root to update.
 * @param {Object} round - Round data to apply.
 * @param {Function} operation - Operation function (add or subtract).
 * @param {boolean} includePB - Whether to include personal best tracking.
 * @returns {Promise} Resolves when update is complete.
 */
async function updateStatsAtPath(
  root,
  path,
  round,
  operation,
  includePB = false
) {
  const statsRef = admin.database().ref(`/${root}/${path}`);

  // Keys that are always updated at this node.
  const aggregateKeys = [
    "hits",
    "hitsPerDst",
    "putts",
    "puttsPerDst",
    "rounds",
    "score",
  ];

  // Read aggregate keys from database
  const stats = {};
  await Promise.all(
    aggregateKeys.map(async (key) => {
      const snap = await statsRef.child(key).once("value");
      stats[key] = snap.val();
      // console.log(`Read ${key} from ${path}:`, stats[key]);
    })
  );

  // Set default values if needed
  stats.hits = stats.hits || 0;
  stats.putts = stats.putts || 0;
  stats.rounds = stats.rounds || 0;
  stats.score = stats.score || 0;
  stats.hitsPerDst = stats.hitsPerDst || Array(12).fill(0);
  stats.puttsPerDst = stats.puttsPerDst || Array(12).fill(0);

  // Read the entire statsPerGame and statsPerTag nodes
  const gameSnap = await statsRef.child("statsPerGame").once("value");
  stats.statsPerGame = gameSnap.val() || {};

  const tagSnap = await statsRef.child("statsPerTag").once("value");
  stats.statsPerTag = tagSnap.val() || {};

  // Compute new stats based on path depth
  const splitPath = path ? path.split("/") : [];
  let newStats;
  // For day-level nodes (splitPath.length === 3) exclude per-game/tag data
  if (splitPath.length === 3) {
    newStats = computeStats(round, operation, stats, false, false);
  } else {
    newStats = computeStats(round, operation, stats, true, true);
  }

  // Build an update object for database write
  const updateData = {
    hits: newStats.hits,
    putts: newStats.putts,
    rounds: newStats.rounds,
    score: newStats.score,
    hitsPerDst: newStats.hitsPerDst,
    puttsPerDst: newStats.puttsPerDst,
  };

  // Only update statsPerGame and statsPerTag if not at day-level
  if (splitPath.length < 3) {
    // Skip game-level updates for incomplete rounds
    if (round.game && !(round.tags && round.tags.includes("Incomplete"))) {
      updateData[`statsPerGame/${round.game}`] =
        newStats.statsPerGame[round.game];
    }
    if (round.tags && Array.isArray(round.tags)) {
      for (const tag of round.tags) {
        updateData[`statsPerTag/${tag}`] = newStats.statsPerTag[tag];
      }
    }
  }

  // Update lastUpdated timestamp only for root level of user stats
  if (root === `_totalStats/user/${round.uid}` && path === "") {
    updateData.lastUpdated = round.dateTime;
  }

  // Perform database update and log result
  return statsRef
    .update(updateData)
    .then(() => {
      console.log(`Stats updated for ${path}`);
    })
    .catch((error) => {
      console.error(`Error updating stats for ${path}:`, error);
      throw error;
    });
}

/**
 * Main function to update stats for a new round.
 * Updates global and user stats at multiple time resolutions.
 * Also updates user lists under stats paths.
 * 
 * @param {string} root - Root path in database.
 * @param {Object} snapshot - Database snapshot of the round.
 * @param {Object} context - Context containing parameters like uid.
 * @param {Function} operation - Operation function (add or subtract).
 * @returns {Promise<null>} Resolves when all updates complete.
 */
async function updateStats(root, snapshot, context, operation) {
  const uid = context.params.uid;
  if (uid === "_rounds") {
    console.log("_rounds is not updated in stats. Ignoring.");
    return null;
  }

  const round = snapshot.val();

  if (!round || !round.putts) {
    console.log("Round not found or putts not found. Ignoring.");
    return null;
  }

  if (!countsInTotals(round)) {
    return null;
  }

  // Use UTC for global stats timestamps
  const dateUtc = new Date(round.dateTimeUtc);
  const yearUtc = dateUtc.getUTCFullYear().toString();
  const monthUtc = (dateUtc.getUTCMonth() + 1).toString();
  const dayUtc = dateUtc.getUTCDate().toString();

  // Use local time for user stats timestamps
  const dateLocal = new Date(round.dateTime);
  const yearLocal = dateLocal.getFullYear().toString();
  const monthLocal = (dateLocal.getMonth() + 1).toString();
  const dayLocal = dateLocal.getDate().toString();

  const globalStatsRoot = "_totalStats/global";
  const userStatsRoot = `_totalStats/user/${uid}`;

  const globalRound = { ...round, game: globalGameKey(round.game) };

  // Update global stats at multiple levels: root, year, month, day
  await updateStatsAtPath(globalStatsRoot, "", globalRound, operation, true);
  await updateStatsAtPath(
    globalStatsRoot,
    yearUtc,
    globalRound,
    operation,
    true
  );
  await updateStatsAtPath(
    globalStatsRoot,
    `${yearUtc}/${monthUtc}`,
    globalRound,
    operation,
    true
  );
  await updateStatsAtPath(
    globalStatsRoot,
    `${yearUtc}/${monthUtc}/${dayUtc}`,
    globalRound,
    operation,
    false
  );

  // Update user stats at multiple levels: root, year, month, day
  await updateStatsAtPath(userStatsRoot, "", round, operation, true);
  await updateStatsAtPath(userStatsRoot, yearLocal, round, operation, true);
  await updateStatsAtPath(
    userStatsRoot,
    `${yearLocal}/${monthLocal}`,
    round,
    operation,
    true
  );
  await updateStatsAtPath(
    userStatsRoot,
    `${yearLocal}/${monthLocal}/${dayLocal}`,
    round,
    operation,
    false
  );

  // Helper function to update users list under a given path
  const updateUsers = async (path) => {
    const usersRef = admin.database().ref(`/${path}/users`);
    const usersSnapshot = await usersRef.once("value");
    const users = usersSnapshot.val() || [];
    if (!users.includes(uid)) {
      users.push(uid);
      await usersRef.set(users);
    }
  };

  // Update users lists for global stats at various levels
  await updateUsers(globalStatsRoot);
  await updateUsers(`${globalStatsRoot}/${yearUtc}`);
  await updateUsers(`${globalStatsRoot}/${yearUtc}/${monthUtc}`);
  await updateUsers(`${globalStatsRoot}/${yearUtc}/${monthUtc}/${dayUtc}`);

  return null;
}

module.exports = updateStats;
