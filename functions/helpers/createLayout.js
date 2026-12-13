const admin = require("./firebaseAdmin");
const functions = require("firebase-functions");

async function createLayout(data, context) {
  const { courseId, name, holes, status = "active" } = data;

  if (!context.auth) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "Authentication required."
    );
  }

  if (!courseId || !name || !Array.isArray(holes) || holes.length === 0) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "Missing required fields."
    );
  }

  const courseRef = admin.firestore().collection("courses").doc(courseId);
  const courseSnap = await courseRef.get();
  if (!courseSnap.exists) {
    throw new functions.https.HttpsError("not-found", "Course does not exist.");
  }

  const layoutsRef = admin.firestore().collection("courseLayouts");
  const version = 1;

  const now = new Date();

  const holesMap = {};
  let parTotal = 0;
  holes.forEach((h) => {
    holesMap[h.no] = { par: h.par };
    parTotal += h.par;
  });

  const layoutData = {
    courseId,
    name,
    holes: holesMap,
    holeCount: holes.length,
    parTotal,
    validFrom: now.toISOString(),
    status,
    version,
    createdBy: context.auth.uid,
    createdAt: now.toISOString(),
  };

  const newLayoutRef = await layoutsRef.add(layoutData);

  return { layoutId: newLayoutRef.id, version };
}

module.exports = createLayout;
