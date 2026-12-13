const admin = require('./firebaseAdmin');
const functions = require('firebase-functions');

async function updateLayout(data, context) {
  const { layoutId, name, holes } = data;

  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required.');
  }

  if (!layoutId) {
    throw new functions.https.HttpsError('invalid-argument', 'layoutId is required');
  }

  const layoutRef = admin.firestore().collection('courseLayouts').doc(layoutId);
  const snap = await layoutRef.get();
  if (!snap.exists) {
    throw new functions.https.HttpsError('not-found', 'Layout not found');
  }

  const layout = snap.data();
  const updateData = {};
  let changed = false;

  if (name && name !== layout.name) {
    updateData.name = name;
    changed = true;
  }

  if (Array.isArray(holes)) {
    const holesMap = {};
    let parTotal = 0;
    holes.forEach(h => {
      holesMap[h.no] = { par: h.par };
      parTotal += h.par;
    });
    const currentMap = layout.holes || {};
    if (JSON.stringify(holesMap) !== JSON.stringify(currentMap)) {
      updateData.holes = holesMap;
      updateData.holeCount = holes.length;
      updateData.parTotal = parTotal;
      changed = true;
    }
  }

  if (!changed) {
    return { layoutId, version: layout.version };
  }

  const version = (layout.version || 0) + 1;
  updateData.version = version;
  updateData.validFrom = new Date().toISOString();

  await layoutRef.update(updateData);

  return { layoutId, version };
}

module.exports = updateLayout;
