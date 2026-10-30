// Checks every clip in clips/ against the format: the player's own parser (lab/rig.js parseClip) and the JSON Schema
// (clips/clip.schema.json, with the small validator below), then plays each one through the player to catch runtime errors.
//   node examples/character-parts-lab/tools/clip_check.js [clip.json ...]
// Exit status 1 on any problem. Pure Node, no packages.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
let timers = [];

// The JSON Schema keywords clip.schema.json uses: type, enum, const, properties, required, additionalProperties, items,
// minItems, maxItems, minProperties, minimum, maximum, exclusiveMinimum, pattern, patternProperties, oneOf, allOf, $ref (#/$defs/...)
function validate(schema, value, root, at, errs) {
  root = root || schema; at = at || '$'; errs = errs || [];
  if (schema.$ref) return validate(schema.$ref.split('/').slice(1).reduce((o, k) => o[k], root), value, root, at, errs);
  if (schema.allOf) for (const s of schema.allOf) validate(s, value, root, at, errs);
  if (schema.oneOf) {
    const ok = schema.oneOf.filter(s => !validate(s, value, root, at, []).length);
    if (ok.length !== 1) errs.push(`${at}: matches ${ok.length} of the oneOf alternatives (needs exactly one)`);
    return errs;
  }
  const type = Array.isArray(value) ? 'array' : value === null ? 'null' : Number.isInteger(value) ? 'integer' : typeof value;
  if (schema.type) {
    const types = [].concat(schema.type);
    if (!types.some(t => t === type || (t === 'number' && type === 'integer'))) { errs.push(`${at}: is ${type}, expected ${types.join(' or ')}`); return errs; }
  }
  if ('const' in schema && value !== schema.const) errs.push(`${at}: must be ${JSON.stringify(schema.const)}`);
  if (schema.enum && !schema.enum.includes(value)) errs.push(`${at}: ${JSON.stringify(value)} is not one of ${schema.enum.join(', ')}`);
  if (typeof value === 'number') {
    if (schema.minimum !== undefined && value < schema.minimum) errs.push(`${at}: below ${schema.minimum}`);
    if (schema.maximum !== undefined && value > schema.maximum) errs.push(`${at}: above ${schema.maximum}`);
    if (schema.exclusiveMinimum !== undefined && value <= schema.exclusiveMinimum) errs.push(`${at}: must be above ${schema.exclusiveMinimum}`);
  }
  if (typeof value === 'string' && schema.pattern && !new RegExp(schema.pattern).test(value)) errs.push(`${at}: does not match ${schema.pattern}`);
  if (type === 'array') {
    if (schema.minItems !== undefined && value.length < schema.minItems) errs.push(`${at}: fewer than ${schema.minItems} items`);
    if (schema.maxItems !== undefined && value.length > schema.maxItems) errs.push(`${at}: more than ${schema.maxItems} items`);
    if (schema.items) value.forEach((v, i) => validate(schema.items, v, root, `${at}[${i}]`, errs));
  }
  if (type === 'object') {
    for (const k of schema.required || []) if (!(k in value)) errs.push(`${at}: missing "${k}"`);
    if (schema.minProperties !== undefined && Object.keys(value).length < schema.minProperties) errs.push(`${at}: needs at least ${schema.minProperties} keys`);
    for (const [k, v] of Object.entries(value)) {
      if (schema.properties && schema.properties[k]) validate(schema.properties[k], v, root, `${at}.${k}`, errs);
      else if (schema.patternProperties && Object.keys(schema.patternProperties).some(p => new RegExp(p).test(k))) {
        const p = Object.keys(schema.patternProperties).find(q => new RegExp(q).test(k));
        validate(schema.patternProperties[p], v, root, `${at}.${k}`, errs);
      } else if (schema.additionalProperties === false) errs.push(`${at}: unknown key "${k}"`);
      else if (schema.additionalProperties && typeof schema.additionalProperties === 'object') validate(schema.additionalProperties, v, root, `${at}.${k}`, errs);
    }
  }
  return errs;
}

function load() {
  const parts = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'parts.json'), 'utf8')).parts;
  const landmarks = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8'));
  const walks = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  return { ART: { parts, landmarks }, WALKS: walks };
}

if (require.main === module) {
  const schemaPath = path.join(ROOT, 'clips', 'clip.schema.json');
  const schema = fs.existsSync(schemaPath) ? JSON.parse(fs.readFileSync(schemaPath, 'utf8')) : null;
  const files = process.argv.slice(2).length ? process.argv.slice(2)
    : fs.readdirSync(path.join(ROOT, 'clips')).filter(f => f.endsWith('.json') && f !== 'clip.schema.json' && f !== 'states.json').map(f => path.join(ROOT, 'clips', f));
  const { ART, WALKS } = load();
  let bad = 0;
  const clips = {};
  for (const f of files) {
    const raw = JSON.parse(fs.readFileSync(f, 'utf8'));
    const errs = schema ? validate(schema, raw) : [];
    try { clips[raw.name] = R.parseClip(raw); } catch (e) { errs.push(e.message); }
    if (path.basename(f, '.json') !== raw.name) errs.push(`file name ${path.basename(f)} does not match name "${raw.name}"`);
    console.log(`${errs.length ? 'FAIL' : 'ok  '} ${path.basename(f)}${errs.length ? '\n  ' + errs.join('\n  ') : ''}`);
    bad += errs.length ? 1 : 0;
  }
  // Every clip through the player: from a stand, with its chain (exit.next) and loop releases, until the actions finish
  for (const [name, c] of Object.entries(clips)) {
    for (const n of [c.exit.next].filter(Boolean)) if (!clips[n]) { console.log(`FAIL ${name}: exit.next "${n}" is not a clip`); bad++; }
    try {
      const p = R.createActionPlayer(ART, WALKS, { slope: c.stage.slope, clips });
      p.startStanding(0); p.play(name);
      let t = 0, released = false, worstMiss = 0;
      while (t < 30) {
        const F = p.update(1 / 30); t += 1 / 30;
        for (const e of F.events) if (e.name === 'clipStart' && clips[e.source].loop) { released = false; setTimeoutLike(() => { p.release(); released = true; }); }
        tickTimers();
        worstMiss = Math.max(worstMiss, ...F.J.leg.map(l => l.miss));
        if (!p.busy() && t > 0.5) break;
      }
      if (p.busy()) { console.log(`FAIL ${name}: still playing after 30 s`); bad++; }
      else console.log(`ok   ${name} plays to the end in ${t.toFixed(2)} s (worst foot miss ${(worstMiss * 240).toFixed(1)} px)`);
    } catch (e) { console.log(`FAIL ${name}: ${e.stack}`); bad++; }
  }
  process.exit(bad ? 1 : 0);
}
// A held loop is released 2 s after it starts (frame-counted, so the check is deterministic)
function setTimeoutLike(fn) { timers.push({ n: 60, fn }); }
function tickTimers() { timers = timers.filter(x => { if (--x.n <= 0) { x.fn(); return false; } return true; }); }
module.exports = { validate };
