const admin = require('./firebaseAdmin');
const mathjs = require('mathjs');

const updateJYLYRating = async (totalStatsPath, snapshot, context) => {
    const userId = context.params.uid;
    const now = Date.now();
    let previousLiveRating;

    // Get the current value of liveRating and store it in previousLiveRating
    await admin.database().ref(`/_totalStats/user/${userId}/advancedGameStats/jyly/liveRating`).once('value')
        .then((snapshot) => {
            previousLiveRating = snapshot.val();
            if (previousLiveRating === null) {
                previousLiveRating = 0; // Set to 0 or any other default value
            }
        });

    return admin.database().ref(`/_totalStats/user/${userId}/advancedGameStats/jyly/rounds`).once('value')
        .then(async (snapshot) => {
            let rounds = [];

            snapshot.forEach((childSnapshot) => {
                let round = childSnapshot.val();
                round.key = childSnapshot.key;
                rounds.push(round);
            });

            // Sort rounds by date from newest to oldest
            rounds.sort((a, b) => new Date(b.dateTime) - new Date(a.dateTime));


            // Identify rounds to remove before mutating the array.
            const standaloneKeys = [];
            const expiredKeys = [];
            for (const round of rounds) {
                const isStandaloneMatchRound =
                    round.source === 'standalone_jyly' ||
                    (round.matchId &&
                        typeof round.source === 'string' &&
                        round.source.startsWith('standalone_'));
                if (isStandaloneMatchRound) {
                    standaloneKeys.push(round.key);
                } else if ((now - new Date(round.dateTime).getTime()) > 31536000000) {
                    expiredKeys.push(round.key);
                }
            }

            // Delete standalone rounds from the database.
            await Promise.all(standaloneKeys.map((key) =>
                admin.database().ref(`/_totalStats/user/${userId}/advancedGameStats/jyly/rounds/${key}`).remove()
            ));

            // Delete expired rounds from the database.
            await Promise.all(expiredKeys.map((key) =>
                admin.database().ref(`/_totalStats/user/${userId}/advancedGameStats/jyly/rounds/${key}`).remove()
            ));

            // Now filter the in-memory array in one pass.
            const removeSet = new Set([...standaloneKeys, ...expiredKeys]);
            rounds = rounds.filter((r) => !removeSet.has(r.key));

            // If there are still more than 20 rounds, remove the oldest ones
            while (rounds.length > 20) {
                const roundToRemove = rounds.pop();

                await admin.database().ref(`/_totalStats/user/${userId}/advancedGameStats/jyly/rounds/${roundToRemove.key}`).remove();
            }


            return rounds;
        })
        .then((rounds) => {
            // Calculate JYLY rating
            let scores = rounds.map((round) => round.score);

            const average = mathjs.mean(scores);
            const stdDev = mathjs.std(scores);

            const stdDevLimit = average - 2.5 * stdDev;
            const hundredPointLimit = average - 100;

            // Filter rounds that meet the criteria
            scores = scores.filter((score) => {
                return score >= stdDevLimit && score >= hundredPointLimit;
            });

            // If there are 9 or more rounds, double the scores of the most recent 25%
            // Pre-double scores
            if (scores.length >= 9) {
                const numOfScoresToDouble = Math.floor(scores.length * 0.25);  // calculate the number of scores to double

                let tempScores = [];
                for (let i = 0; i < numOfScoresToDouble; i++) {
                    tempScores.push(scores[i], scores[i]);  // push the score twice into tempScores
                }

                scores = [...tempScores, ...scores.slice(numOfScoresToDouble)];  // Merge tempScores with remaining scores
            }

            // Calculate new average (JYLY rating)
            const newAverage = Math.ceil(mathjs.mean(scores));


            // Save new liveRating and previousLiveRating
            return admin.database().ref(`/_totalStats/user/${userId}/advancedGameStats/jyly`).update({
                liveRating: newAverage,
                previousLiveRating: previousLiveRating
            });
        })
        .catch(error => {
            console.error("Error updating JYLY rating: ", error);
            return null;  // return null to indicate that the function has completed with an error
        });
};

module.exports = updateJYLYRating;
