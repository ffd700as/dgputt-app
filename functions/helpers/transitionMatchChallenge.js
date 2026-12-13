const admin = require('./firebaseAdmin');
const functions = require('firebase-functions');
const sendMatchChallengeNotification = require('./sendMatchChallengeNotification');

const SERVER_TIMESTAMP = admin.database.ServerValue.TIMESTAMP;
const OPEN_CHALLENGE_BY_USER_PATH = '_competeMatches/openChallengeByUser';

const buildIndexEntry = ({
  matchId,
  challengeId,
  type,
  status,
  currentUid,
  challengerUid,
  challengerName,
  opponentUid,
  opponentName,
  started = false,
  finished = false,
  player1Score = 0,
  player2Score = 0,
  distanceIndex = null,
  player1DistanceIndex = null,
  player2DistanceIndex = null,
  rated = null,
  handicap = false,
}) => {
  const isChallenger = currentUid === challengerUid;
  const entry = {
    id: matchId,
    matchId,
    challengeId,
    type,
    status,
    role: isChallenger ? 'challenger' : 'opponent',
    challengerUid,
    challengerName,
    opponentUid,
    opponentName,
    otherPlayerUid: isChallenger ? opponentUid : challengerUid,
    otherPlayerName: isChallenger ? opponentName : challengerName,
    started,
    finished,
    player1Score,
    player2Score,
    distanceIndex,
    player1DistanceIndex,
    player2DistanceIndex,
    rated,
    updatedAt: SERVER_TIMESTAMP,
  };
  if (handicap) entry.handicap = true;
  return entry;
};

const buildIndexUpdates = ({
  matchId,
  challengeId,
  type,
  status,
  challengerUid,
  challengerName,
  opponentUid,
  opponentName,
  started = false,
  finished = false,
  player1Score = 0,
  player2Score = 0,
  distanceIndex = null,
  player1DistanceIndex = null,
  player2DistanceIndex = null,
  rated = null,
  handicap = false,
}) => ({
  [`_competeMatches/byUser/${challengerUid}/${matchId}`]: buildIndexEntry({
    matchId,
    challengeId,
    type,
    status,
    currentUid: challengerUid,
    challengerUid,
    challengerName,
    opponentUid,
    opponentName,
    started,
    finished,
    player1Score,
    player2Score,
    distanceIndex,
    player1DistanceIndex,
    player2DistanceIndex,
    rated,
    handicap,
  }),
  [`_competeMatches/byUser/${opponentUid}/${matchId}`]: buildIndexEntry({
    matchId,
    challengeId,
    type,
    status,
    currentUid: opponentUid,
    challengerUid,
    challengerName,
    opponentUid,
    opponentName,
    started,
    finished,
    player1Score,
    player2Score,
    distanceIndex,
    player1DistanceIndex,
    player2DistanceIndex,
    rated,
    handicap,
  }),
  [`_competeMatches/matchesData/${challengerUid}/${opponentUid}/${matchId}`]:
      buildIndexEntry({
        matchId,
        challengeId,
        type,
        status,
        currentUid: challengerUid,
        challengerUid,
        challengerName,
        opponentUid,
        opponentName,
        started,
        finished,
        player1Score,
        player2Score,
        distanceIndex,
        player1DistanceIndex,
        player2DistanceIndex,
        rated,
        handicap,
      }),
  [`_competeMatches/matchesData/${opponentUid}/${challengerUid}/${matchId}`]:
      buildIndexEntry({
        matchId,
        challengeId,
        type,
        status,
        currentUid: opponentUid,
        challengerUid,
        challengerName,
        opponentUid,
        opponentName,
        started,
        finished,
        player1Score,
        player2Score,
        distanceIndex,
        player1DistanceIndex,
        player2DistanceIndex,
        rated,
        handicap,
      }),
});

const ensureString = (value) => (value || '').toString();

const clampNumber = (value, min, max, fallback) => {
  const n = typeof value === 'number' ? value : fallback;
  return Math.max(min, Math.min(max, n));
};

const jylyDistanceMetersForIndex = (index, { isLong = false, isHandicap = false } = {}) => {
  if (isHandicap) return clampNumber(index, 0, 11, 5) + 4;
  return (isLong ? 10 : 5) + clampNumber(index, 0, 5, 5);
};

const buildOpenChallengeReservation = ({
  challengeId,
  matchId,
  otherUid,
  role,
  status,
  updatedAt,
}) => ({
  challengeId,
  matchId,
  otherUid,
  role,
  status,
  updatedAt,
});

const buildOpenChallengeReleaseUpdates = ({
  challengerUid,
  opponentUid,
}) => ({
  [`${OPEN_CHALLENGE_BY_USER_PATH}/${challengerUid}`]: null,
  [`${OPEN_CHALLENGE_BY_USER_PATH}/${opponentUid}`]: null,
});

const buildMatchPayloadFromChallenge = ({
  raw,
  challengeId,
  matchId,
  type,
  challengerUid,
  challengerName,
  opponentUid,
  opponentName,
}) => {
  if (type === 'cornhole') {
    const isHandicap = raw.handicap === true;
    const sharedIdx = typeof raw.distanceIndex === 'number' ? raw.distanceIndex : 0;
    const payload = {
      id: matchId,
      challengeId,
      type: 'cornhole',
      context: 'standalone',
      createdBy: challengerUid,
      createdAt: SERVER_TIMESTAMP,
      updatedAt: SERVER_TIMESTAMP,
      status: 'active',
      rated: isHandicap ? false : raw.rated === true,
      starterUid: ensureString(raw.starterUid) || challengerUid,
      distanceIndex: sharedIdx,
      player1DistanceIndex:
        typeof raw.player1DistanceIndex === 'number'
          ? raw.player1DistanceIndex
          : sharedIdx,
      player2DistanceIndex:
        typeof raw.player2DistanceIndex === 'number'
          ? raw.player2DistanceIndex
          : sharedIdx,
      pointsToWin: typeof raw.pointsToWin === 'number' ? raw.pointsToWin : 11,
      started: true,
      finished: false,
      player1: {
        uid: challengerUid,
        displayName: challengerName,
        sequences: [],
        score: 0,
        winner: false,
      },
      player2: {
        uid: opponentUid,
        displayName: opponentName,
        sequences: [],
        score: 0,
        winner: false,
      },
    };
    if (isHandicap) {
      payload.handicap = true;
    }
    return payload;
  }

  if (type === 'sevens') {
    const isHandicap = raw.handicap === true;
    const sharedIdx =
      typeof raw.distanceIndex === 'number' ? raw.distanceIndex : 4;
    const player1DistanceIndex =
      typeof raw.player1DistanceIndex === 'number'
        ? raw.player1DistanceIndex
        : sharedIdx;
    const player2DistanceIndex =
      typeof raw.player2DistanceIndex === 'number'
        ? raw.player2DistanceIndex
        : sharedIdx;
    const starterUid =
      ensureString(raw.starterUid) ||
      (Math.random() < 0.5 ? challengerUid : opponentUid);
    const payload = {
      id: matchId,
      challengeId,
      type: 'sevens',
      context: 'standalone',
      createdBy: challengerUid,
      createdAt: SERVER_TIMESTAMP,
      updatedAt: SERVER_TIMESTAMP,
      status: 'active',
      rated: isHandicap ? false : raw.rated === true,
      losingScore: typeof raw.losingScore === 'number' ? raw.losingScore : 7,
      distanceIndex: player1DistanceIndex,
      player1DistanceIndex,
      player2DistanceIndex,
      starterUid,
      currentTurn: starterUid,
      board: 0,
      started: true,
      finished: false,
      player1: {
        uid: challengerUid,
        displayName: challengerName,
        score: 0,
      },
      player2: {
        uid: opponentUid,
        displayName: opponentName,
        score: 0,
      },
      putts: [],
    };
    if (isHandicap) {
      payload.handicap = true;
    }
    return payload;
  }

  const isHandicap =
    raw.handicap === true || ensureString(raw.gameMode) === 'handicap';
  const isLong =
    !isHandicap && (type === 'jylylong' || ensureString(raw.gameMode) === 'long');
  const player1MaxDistanceIndex = clampNumber(
    raw.player1DistanceIndex,
    5,
    11,
    11,
  );
  const player2MaxDistanceIndex = clampNumber(
    raw.player2DistanceIndex,
    5,
    11,
    11,
  );
  const player1StartingDistanceIndex = isHandicap ? player1MaxDistanceIndex : 5;
  const player2StartingDistanceIndex = isHandicap ? player2MaxDistanceIndex : 5;
  const player1StartingDistanceMeters = jylyDistanceMetersForIndex(
    player1StartingDistanceIndex,
    { isLong, isHandicap },
  );
  const player2StartingDistanceMeters = jylyDistanceMetersForIndex(
    player2StartingDistanceIndex,
    { isLong, isHandicap },
  );

  return {
    id: matchId,
    challengeId,
    type: isHandicap ? 'jyly' : type,
    context: 'standalone',
    createdBy: challengerUid,
    createdAt: SERVER_TIMESTAMP,
    updatedAt: SERVER_TIMESTAMP,
    status: 'active',
    rated: isHandicap ? false : raw.rated === true,
    ...(isHandicap ? { handicap: true } : {}),
    starterUid: ensureString(raw.starterUid) || challengerUid,
    gameMode: isHandicap ? 'handicap' : (isLong ? 'long' : 'normal'),
    distanceIndex: player1StartingDistanceIndex,
    ...(isHandicap
      ? {
          player1DistanceIndex: player1MaxDistanceIndex,
          player2DistanceIndex: player2MaxDistanceIndex,
        }
      : {}),
    distanceMeters: (player1StartingDistanceMeters + player2StartingDistanceMeters) / 2,
    started: true,
    finished: false,
    totalRounds: 20,
    roundIndex: 0,
    player1: {
      uid: challengerUid,
      displayName: challengerName,
      score: 0,
      distanceIndex: player1StartingDistanceIndex,
      ...(isHandicap ? { maxDistanceIndex: player1MaxDistanceIndex } : {}),
      distanceMeters: player1StartingDistanceMeters,
    },
    player2: {
      uid: opponentUid,
      displayName: opponentName,
      score: 0,
      distanceIndex: player2StartingDistanceIndex,
      ...(isHandicap ? { maxDistanceIndex: player2MaxDistanceIndex } : {}),
      distanceMeters: player2StartingDistanceMeters,
    },
    history: [],
    draftRound: null,
  };
};

const logTransition = (event, details) => {
  console.log(JSON.stringify({
    event,
    ...details,
  }));
};

const transitionMatchChallenge = async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Authentication required.',
    );
  }

  const action = ensureString(data.action);
  const requestedChallengeId = ensureString(data.challengeId);
  logTransition('request', {
    action,
    challengeId: requestedChallengeId,
    uid: ensureString(context.auth.uid),
  });
  if (action !== 'create' && !requestedChallengeId) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'challengeId is required.',
    );
  }
  if (action !== 'create' && action !== 'accept') {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'action must be create or accept.',
    );
  }

  const db = admin.database();
  const currentUid = ensureString(context.auth.uid);

  if (action === 'create') {
    const type = ensureString(data.type);
    const challengerUid = ensureString(data.challengerUid);
    const challengerName = ensureString(data.challengerName);
    const opponentUid = ensureString(data.opponentUid);
    const opponentName = ensureString(data.opponentName);
    const extraData =
      data.extraData && typeof data.extraData === 'object'
        ? { ...data.extraData }
        : {};

    if (currentUid !== challengerUid) {
      throw new functions.https.HttpsError(
        'permission-denied',
        'Only the challenger can create a challenge.',
      );
    }
    if (
      !type ||
      !challengerUid ||
      !challengerName ||
      !opponentUid ||
      !opponentName
    ) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'Missing required challenge fields.',
      );
    }
    if (challengerUid === opponentUid) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'A player cannot challenge themselves.',
      );
    }

    const challengeId = ensureString(db.ref('_matchChallenges').push().key);
    const matchId = ensureString(
      db.ref('_competeMatches/matches').push().key || challengeId,
    );
    const reservationUpdatedAt = Date.now();
    const reservationRef = db.ref(OPEN_CHALLENGE_BY_USER_PATH);
    const reservationResult = await reservationRef.transaction((current) => {
      const openChallenges =
        current && typeof current === 'object' ? { ...current } : {};
      if (openChallenges[challengerUid] || openChallenges[opponentUid]) {
        return;
      }
      openChallenges[challengerUid] = buildOpenChallengeReservation({
        challengeId,
        matchId,
        otherUid: opponentUid,
        role: 'challenger',
        status: 'pending',
        updatedAt: reservationUpdatedAt,
      });
      openChallenges[opponentUid] = buildOpenChallengeReservation({
        challengeId,
        matchId,
        otherUid: challengerUid,
        role: 'opponent',
        status: 'pending',
        updatedAt: reservationUpdatedAt,
      });
      return openChallenges;
    });

    if (!reservationResult.committed) {
      logTransition('create_blocked_open_challenge', {
        challengerUid,
        opponentUid,
      });
      return { ok: false, reason: 'unresolved_challenge_exists' };
    }

    try {
      await db.ref().update({
        [`_matchChallenges/${challengeId}`]: {
          id: challengeId,
          matchId,
          type,
          challengerUid,
          challengerName,
          opponentUid,
          opponentName,
          status: 'pending',
          starterUid: challengerUid,
          createdAt: SERVER_TIMESTAMP,
          updatedAt: SERVER_TIMESTAMP,
          ...extraData,
        },
        ...buildIndexUpdates({
          matchId,
          challengeId,
          type,
          status: 'pending',
          challengerUid,
          challengerName,
          opponentUid,
          opponentName,
          started: false,
          finished: false,
          player1Score: 0,
          player2Score: 0,
          distanceIndex:
            typeof extraData.distanceIndex === 'number'
              ? extraData.distanceIndex
              : null,
          player1DistanceIndex:
            typeof extraData.player1DistanceIndex === 'number'
              ? extraData.player1DistanceIndex
              : null,
          player2DistanceIndex:
            typeof extraData.player2DistanceIndex === 'number'
              ? extraData.player2DistanceIndex
              : null,
          rated: extraData.rated === true,
          handicap: extraData.handicap === true,
        }),
      });
      try {
        await sendMatchChallengeNotification({
          targetUid: opponentUid,
          challengeId,
          matchId,
          challengerUid,
          challengerName,
          type,
        });
      } catch (error) {
        console.error('create_notification_failed', error);
      }
      logTransition('create_success', {
        challengeId,
        matchId,
        challengerUid,
        opponentUid,
      });
      return { ok: true, challengeId, matchId };
    } catch (error) {
      console.error('create_failed', error);
      await db.ref().update(
        buildOpenChallengeReleaseUpdates({
          challengerUid,
          opponentUid,
        }),
      );
      throw new functions.https.HttpsError(
        'internal',
        error?.message || 'Failed to create challenge.',
      );
    }
  }

  const challengeId = requestedChallengeId;
  const challengeRef = db.ref(`_matchChallenges/${challengeId}`);
  const challengeSnapshot = await challengeRef.once('value');
  const raw = challengeSnapshot.val();
  if (!raw || typeof raw !== 'object') {
    logTransition('missing', { action, challengeId });
    return { ok: false, reason: 'missing' };
  }

  const challengerUid = ensureString(raw.challengerUid);
  const challengerName = ensureString(raw.challengerName);
  const opponentUid = ensureString(raw.opponentUid);
  const opponentName = ensureString(raw.opponentName);
  const matchId = ensureString(raw.matchId);
  const type = ensureString(raw.type);
  const distanceIndex =
    typeof raw.distanceIndex === 'number' ? raw.distanceIndex : null;
  const player1DistanceIndex =
    typeof raw.player1DistanceIndex === 'number'
      ? raw.player1DistanceIndex
      : null;
  const player2DistanceIndex =
    typeof raw.player2DistanceIndex === 'number'
      ? raw.player2DistanceIndex
      : null;
  const rated = raw.rated === true;

  if (!challengerUid || !opponentUid || !matchId || !type) {
    logTransition('invalid_challenge', {
      action,
      challengeId,
      challengerUid,
      opponentUid,
      matchId,
      type,
    });
    return { ok: false, reason: 'invalid_challenge' };
  }

  if (action === 'accept') {
    if (currentUid !== opponentUid) {
      throw new functions.https.HttpsError(
        'permission-denied',
        'Only the challenged player can accept.',
      );
    }
    if (ensureString(raw.status) !== 'pending') {
      logTransition('accept_unavailable', {
        challengeId,
        status: ensureString(raw.status),
      });
      return { ok: false, reason: 'unavailable' };
    }

    const matchPayload = buildMatchPayloadFromChallenge({
      raw,
      challengeId,
      matchId,
      type,
      challengerUid,
      challengerName,
      opponentUid,
      opponentName,
    });

    try {
      await db.ref().update({
        [`_matchChallenges/${challengeId}/status`]: 'active',
        [`_matchChallenges/${challengeId}/updatedAt`]: SERVER_TIMESTAMP,
        [`_matchChallenges/${challengeId}/started`]: true,
        [`_matchChallenges/${challengeId}/startedAt`]: SERVER_TIMESTAMP,
        [`_competeMatches/matches/${matchId}`]: matchPayload,
        ...buildOpenChallengeReleaseUpdates({
          challengerUid,
          opponentUid,
        }),
        ...buildIndexUpdates({
          matchId,
          challengeId,
          type,
          status: 'active',
          challengerUid,
          challengerName,
          opponentUid,
          opponentName,
          started: true,
          finished: false,
          player1Score: 0,
          player2Score: 0,
          distanceIndex,
          player1DistanceIndex,
          player2DistanceIndex,
          rated,
          handicap: raw.handicap === true,
        }),
      });
      logTransition('accept_success', {
        challengeId,
        matchId,
      });
      return { ok: true, matchId };
    } catch (error) {
      console.error('accept_failed', error);
      await challengeRef.update({
        status: 'pending',
        updatedAt: SERVER_TIMESTAMP,
        started: null,
        startedAt: null,
      });
      throw new functions.https.HttpsError(
        'internal',
        error?.message || 'Failed to accept challenge.',
      );
    }
  }
};

module.exports = transitionMatchChallenge;
