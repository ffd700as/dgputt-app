const admin = require('./firebaseAdmin');
const functions = require('firebase-functions');

async function updateLayoutStatus(data, context) {
  const { layoutId, status, allowMultipleActive = false } = data;

  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required.');
  }

  if (!layoutId || !status) {
    throw new functions.https.HttpsError('invalid-argument', 'layoutId and status are required');
  }

  if (!['active', 'deprecated', 'draft'].includes(status)) {
    throw new functions.https.HttpsError('invalid-argument', 'Invalid status');
  }

  const layoutRef = admin.firestore().collection('courseLayouts').doc(layoutId);
  const snap = await layoutRef.get();
  if (!snap.exists) {
    throw new functions.https.HttpsError('not-found', 'Layout not found');
  }
  const layout = snap.data();
  const nowIso = new Date().toISOString();

  const batch = admin.firestore().batch();
  const updates = { status };
  if (status === 'deprecated' && !layout.validTo) {
    updates.validTo = nowIso;
  }
  if (status === 'active') {
    updates.validTo = null;
    const activeSnap = await admin
      .firestore()
      .collection('courseLayouts')
      .where('courseId', '==', layout.courseId)
      .where('status', '==', 'active')
      .get();
    if (!allowMultipleActive) {
      activeSnap.forEach(doc => {
        if (doc.id !== layoutId) {
          const data = doc.data();
          const dep = { status: 'deprecated' };
          if (!data.validTo) dep.validTo = nowIso;
          batch.update(doc.ref, dep);
        }
      });
    }
  }

  batch.update(layoutRef, updates);

  await batch.commit();

  return { status };
}

module.exports = updateLayoutStatus;
