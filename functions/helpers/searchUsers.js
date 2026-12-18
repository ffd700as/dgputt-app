const admin = require('./firebaseAdmin');
const functions = require('firebase-functions');

const searchUsers = async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Authentication required.',
    );
  }

  const searchTerm = (data.searchTerm || '').toString().trim().toLowerCase();

  if (!searchTerm || searchTerm.length < 3) {
    return { users: [] };
  }

  const db = admin.database();
  const [usersSnapshot, privateSnapshot, ratingsSnapshot] = await Promise.all([
    db.ref('_users').once('value'),
    db.ref('_usersPrivate').once('value'),
    db.ref('_competeMatches/ratings').once('value'),
  ]);

  const usersData = usersSnapshot.val() || {};
  const privateData = privateSnapshot.val() || {};
  const ratingsData = ratingsSnapshot.val() || {};
  const matchingUsers = [];

  for (const userId of Object.keys(usersData)) {
    const user = usersData[userId] || {};
    const displayNameRaw = user.displayName || '';
    const displayName = displayNameRaw.toString().toLowerCase();
    // E-mail only matches in full, so the search cannot be used to guess
    // other users' addresses one fragment at a time.
    const emailRaw = (privateData[userId] || {}).email || user.email || '';
    const emailMatches = emailRaw.toString().toLowerCase() === searchTerm;

    if (!displayName.includes(searchTerm) && !emailMatches) {
      continue;
    }

    const rating = Number(ratingsData[userId]?.rating) || 1500;
    const startsWithDisplayName = displayName.startsWith(searchTerm);

    matchingUsers.push({
      id: userId,
      displayName: displayNameRaw,
      rating,
      sortBucket: startsWithDisplayName || emailMatches ? 0 : 1,
    });
  }

  matchingUsers.sort((a, b) => {
    if (a.sortBucket !== b.sortBucket) {
      return a.sortBucket - b.sortBucket;
    }
    return a.displayName.toLowerCase().localeCompare(b.displayName.toLowerCase());
  });

  return {
    users: matchingUsers.slice(0, 20).map(({ sortBucket, ...user }) => user),
  };
};

module.exports = searchUsers;
