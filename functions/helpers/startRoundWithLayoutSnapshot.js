const admin = require("./firebaseAdmin");
const functions = require("firebase-functions");
const { requireAuth } = require("./authGuards");

async function startRoundWithLayoutSnapshot(data, context) {
  const callerUid = requireAuth(context);
  const uid = data.uid;
  if (uid && uid !== callerUid) {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Rounds can only be started for the signed-in user."
    );
  }
  const layoutId = data.layoutId;
  const startHole = data.startHole || 1;
  const type = data.type;
  const customTypeId = data.customTypeId || null;
  const aimPointX = typeof data.aimPointX === "number" ? data.aimPointX : null;
  const aimPointY = typeof data.aimPointY === "number" ? data.aimPointY : null;
  const roundId = data.roundId;

  if (!uid || !layoutId || !roundId) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "uid, layoutId and roundId are required"
    );
  }

  const layoutRef = admin.firestore().collection("courseLayouts").doc(layoutId);
  const layoutSnap = await layoutRef.get();
  if (!layoutSnap.exists) {
    throw new functions.https.HttpsError("not-found", "Layout not found");
  }

  const layout = layoutSnap.data();
  const courseId = layout.courseId;
  const courseRef = admin.firestore().collection("courses").doc(courseId);
  const courseSnap = await courseRef.get();
  if (!courseSnap.exists) {
    throw new functions.https.HttpsError("not-found", "Course not found");
  }
  const course = courseSnap.data();
  const holes = layout.holes || {};
  const holeParsSnapshot = {};
  let totalPar = 0;
  let holeCount = 0;
  Object.keys(holes).forEach((key) => {
    const par = holes[key].par || 0;
    holeParsSnapshot[key] = par;
    totalPar += par;
    holeCount += 1;
  });
  if (layout.holeCount) holeCount = layout.holeCount;
  if (layout.parTotal) totalPar = layout.parTotal;

  const roundsRef = admin.database().ref(`/_rounds/${uid}`);
  const newRoundRef = roundsRef.child(roundId);
  const existingSnap = await newRoundRef.get();
  if (existingSnap.exists()) {
    throw new functions.https.HttpsError(
      "already-exists",
      "Round already exists"
    );
  }
  const nowMs = Date.now();

  const roundRecord = {
    id: roundId,
    uid: uid,
    courseId: courseId,
    layoutId: layoutId,
    courseNameSnapshot: course.name,
    layoutNameSnapshot: layout.name,
    holeParsSnapshot,
    totalParSnapshot: totalPar,
    holeCountSnapshot: holeCount,
    ...(aimPointX !== null && aimPointY !== null
      ? { aimPointX: aimPointX, aimPointY: aimPointY }
      : {}),
    type: typeof type === "number" ? type : null,
    customTypeId: customTypeId,
    startTime: nowMs,
    totalPutts: 0,
    totalHits: 0,
    isFinished: false,
  };
  await newRoundRef.set(roundRecord);

  await admin.firestore().runTransaction(async (tx) => {
    const courseRef = admin.firestore().collection("courses").doc(courseId);
    const layoutRef = admin
      .firestore()
      .collection("courseLayouts")
      .doc(layoutId);

    // Read both docs before writing
    const [courseSnap, layoutSnap2] = await Promise.all([
      tx.get(courseRef),
      tx.get(layoutRef),
    ]);

    const courseStats = courseSnap.data()?.stats || {};
    const layoutStats = layoutSnap2.data()?.stats || {};

    const courseRounds = (courseStats.rounds || 0) + 1;
    const layoutRounds = (layoutStats.rounds || 0) + 1;

    // Now perform writes
    tx.update(courseRef, { "stats.rounds": courseRounds });
    tx.update(layoutRef, { "stats.rounds": layoutRounds });
  });

  return null;
}

module.exports = startRoundWithLayoutSnapshot;
