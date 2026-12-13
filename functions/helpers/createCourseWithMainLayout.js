const admin = require('./firebaseAdmin');
const functions = require('firebase-functions');
const { requireAuth } = require('./authGuards');


async function createCourseWithMainLayout(data, context) {
  const callerUid = requireAuth(context);
  const { name, country, city, holes, createdBy } = data;

  if (createdBy && createdBy !== callerUid) {
    throw new functions.https.HttpsError(
      'permission-denied',
      'createdBy must be the signed-in user.'
    );
  }

  if (!name || !createdBy || !Array.isArray(holes) || holes.length === 0) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Missing required fields.'
    );
  }

  const nameLc = name.trim().toLowerCase();

  const dupSnap = await admin
    .firestore()
    .collection('courses')
    .where('nameLc', '==', nameLc)
    .get();
  if (!dupSnap.empty) {
    throw new functions.https.HttpsError('already-exists', 'Duplicate course', {
      duplicateCourseId: dupSnap.docs[0].id,
    });
  }

  const now = new Date();

  const courseData = {
    name,
    nameLc,
    status: 'active',
    createdBy,
    createdAt: now.toISOString(),
  };
  if (country) courseData.country = country;
  if (city) courseData.city = city;

  const courseRef = await admin.firestore().collection('courses').add(courseData);
  const courseId = courseRef.id;

  const holeCount = holes.length;
  const parTotal = holes.reduce((s, h) => s + (h.par || 0), 0);
  const holesMap = {};
  holes.forEach((h) => {
    holesMap[h.no] = { par: h.par };
  });

  const layoutData = {
    courseId,
    name: 'Main',
    status: 'active',
    version: 1,
    validFrom: now.toISOString(),
    holeCount,
    parTotal,
    holes: holesMap,
    createdBy,
    createdAt: now.toISOString(),
  };

  const layoutRef = await admin.firestore().collection('courseLayouts').add(layoutData);

  const layoutId = layoutRef.id;
  await courseRef.update({ defaultLayoutId: layoutId });

  return { courseId, layoutId };
}

module.exports = createCourseWithMainLayout;
