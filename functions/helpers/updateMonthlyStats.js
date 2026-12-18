const admin = require('./firebaseAdmin');

// Update monthly jyly stats
const updateMonthlyStats = async (context) => {
    const db = admin.database();
    const usersRef = db.ref('_totalStats/user');
    const globalStatsRef = db.ref('_totalStats/global/statsPerGame/jyly/ratingList');

    // Initial checks and setup
    const ratingListExists = (await globalStatsRef.once('value')).exists();
    if (!ratingListExists) {
        await globalStatsRef.set({ current: {} });
    }
    const currentData = await globalStatsRef.child('current').once('value');
    if (currentData.exists()) {
        await globalStatsRef.child('previous').set(currentData.val());
    }
    await globalStatsRef.child('current').set({});

    const chunkSize = 100;
    let lastKey = null;
    let hasMore = true;
    let skipFirst = false;

    while (hasMore) {
        let query = usersRef.orderByKey().limitToFirst(chunkSize);
        if (lastKey) {
            query = query.startAt(lastKey);
        }
        const chunkSnapshot = await query.once('value');
        const chunkData = chunkSnapshot.val();
        if (!chunkData) {
            break;
        }

        const updates = {};
        const keys = Object.keys(chunkData).sort();
        for (const uid of keys) {
            if (skipFirst && uid === lastKey) {
                continue;
            }
            const userData = chunkData[uid];
            if (userData && userData.advancedGameStats && userData.advancedGameStats.jyly) {
                const liveRating = userData.advancedGameStats.jyly.liveRating || 0;
                const roundsLength = Object.keys(userData.advancedGameStats.jyly.rounds || {}).length;
                if (roundsLength >= 2) {
                    updates[`current/${uid}`] = {
                        rating: liveRating,
                        rounds: roundsLength
                    };
                }
            }
        }

        if (Object.keys(updates).length > 0) {
            await globalStatsRef.update(updates);
        }

        if (keys.length < chunkSize) {
            hasMore = false;
        } else {
            lastKey = keys[keys.length - 1];
            skipFirst = true;
        }
    }

    return null;
};

module.exports = updateMonthlyStats;
