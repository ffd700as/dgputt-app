// Cuts the researched putter database down to what the app needs to let a
// player pick a putter: makers, molds and plastics.
//
//   node tool/build_putter_catalog.js <dgputt_putter_database.json>
//
// Writes tool/putter_catalog.json, the content of `_putterCatalog`. It does
// not touch Firebase.
//
// - Plastics are base plastics: swirl, sparkle and other looks of the same
//   plastic are one choice. Firmness is kept, it changes how a putter feels.
// - The glow version of a plastic is a choice of its own, called what the
//   maker calls it. Several glow looks of one plastic are one choice.
// - Molds made for catch are left out. Approach discs stay, people putt with
//   them.
// - Ids are saved with players' putters, so an id in use must never change.
const fs = require('fs');
const path = require('path');

/** The glow version of [base], from every glow look it comes in. */
function glowOf(base, looks) {
  const [shortest] = looks
    .map((p) => p.name)
    .sort((a, b) => a.length - b.length || a.localeCompare(b, 'en'));
  return {
    id: `${base.id}-glow`,
    // "DX Color Glow" and "DX Classic Glow" are both "DX Glow".
    name:
      looks.length > 1
        ? shortest.replace(/(Colored|Color|Classic) (?=Glow)/, '')
        : shortest,
  };
}

function buildCatalog(db) {
  const byName = (a, b) => a.name.localeCompare(b.name, 'en');
  const base = new Map(
    db.plastics
      .filter((p) => p.id === p.base_plastic_id)
      .map((p) => [p.id, p]),
  );
  const glowLooks = new Map();
  for (const p of db.plastics) {
    // A plastic that only comes in glow is its own base.
    if (p.finish !== 'glow' || base.get(p.base_plastic_id).finish === 'glow') {
      continue;
    }
    glowLooks.set(p.base_plastic_id, [
      ...(glowLooks.get(p.base_plastic_id) ?? []),
      p,
    ]);
  }
  const glow = new Map(
    [...glowLooks].map(([id, looks]) => [id, glowOf(base.get(id), looks)]),
  );
  const byId = new Map(db.plastics.map((p) => [p.id, p]));
  const choices = new Map(
    [...base.values(), ...glow.values()].map((p) => [p.id, p]),
  );
  const choiceFor = (id) => {
    const plastic = byId.get(id);
    if (!plastic) return undefined;
    return (
      (plastic.finish === 'glow' && glow.get(plastic.base_plastic_id)) ||
      base.get(plastic.base_plastic_id)
    );
  };
  const makerIds = new Set(db.manufacturers.map((m) => m.id));

  const molds = {};
  const usedPlastics = new Set();
  const usedMakers = new Set();
  for (const mold of [...db.molds].sort(byName)) {
    if (mold.primary_use === 'catch') continue;
    if (!makerIds.has(mold.manufacturer_id)) {
      throw new Error(`${mold.id}: unknown maker ${mold.manufacturer_id}`);
    }
    const plastics = [
      ...new Set(
        mold.plastic_ids.map((id) => {
          const plastic = choiceFor(id);
          if (!plastic) throw new Error(`${mold.id}: unknown plastic ${id}`);
          return plastic;
        }),
      ),
    ];
    if (plastics.length === 0) throw new Error(`${mold.id}: no plastics`);
    plastics.sort(byName);
    plastics.forEach((p) => usedPlastics.add(p.id));
    usedMakers.add(mold.manufacturer_id);
    molds[mold.id] = {
      maker: mold.manufacturer_id,
      name: mold.name,
      // A is most common, C least: decides what is suggested first.
      popularity: mold.popularity,
      plastics: plastics.map((p) => p.id),
    };
  }

  const names = (items, used) =>
    Object.fromEntries(
      items
        .filter((i) => used.has(i.id))
        .sort(byName)
        .map((i) => [i.id, i.name]),
    );
  return {
    makers: names(db.manufacturers, usedMakers),
    plastics: names([...choices.values()], usedPlastics),
    molds,
  };
}

module.exports = { buildCatalog };

if (require.main === module) {
  const source = process.argv[2];
  if (!source) {
    console.error('Usage: node tool/build_putter_catalog.js <database.json>');
    process.exit(1);
  }
  const catalog = buildCatalog(JSON.parse(fs.readFileSync(source, 'utf8')));
  const target = path.join(__dirname, 'putter_catalog.json');
  fs.writeFileSync(target, `${JSON.stringify(catalog, null, 2)}\n`);
  console.log(
    `${Object.keys(catalog.makers).length} makers, ` +
      `${Object.keys(catalog.molds).length} molds, ` +
      `${Object.keys(catalog.plastics).length} plastics`,
  );
}
