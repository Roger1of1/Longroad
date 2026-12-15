const assert = require('node:assert/strict')
const {coastalMotion: M} = require('./motion.js')
const table = require('../../../App/DrawnHome/drawn-home.json')
const moves = require('../../../tools/drawn-moves/moves.json')
const path = require('node:path'), fs = require('node:fs')
assert.deepEqual(moves, table.moves)
const bytes = new Map()
for (const age of M.order) {
  for (const enabled of [true, false]) {
    const seq = M.compose(table, age, enabled)
    const labels = []
    let last = -1
    for (let i = 0; i <= M.duration * 120; i++) {
      const frame = M.at(seq, i / 120)
      assert.ok(frame.camera >= last - 1e-8)
      assert.ok(frame.clip.startsWith(age + '.'))
      if (['stretch', 'cane'].includes(frame.label)) assert.equal(frame.advance, 0)
      last = frame.camera
      if (labels.at(-1) !== frame.label) labels.push(frame.label)
      const clip = table.clips[frame.clip]
      if (!bytes.has(clip.file)) bytes.set(clip.file, fs.readFileSync(path.join(__dirname, '../../../App/DrawnHome', clip.file)))
      const buffer = bytes.get(clip.file)
      const [offset,length] = clip.frames[frame.index]
      assert.ok(offset >= 0 && offset + length <= buffer.length)
      assert.equal(buffer.toString('ascii', offset, offset + 4), 'RIFF')
      assert.equal(buffer.toString('ascii', offset+8, offset+12), 'WEBP')
    }
    const targets = {child: ['approach','stretch','depart','walk'],middle:['walk','run','walk'],old:['walk','cane','walk']}
    assert.deepEqual(labels, enabled ? targets[age] : ['walk'])
    console.log(age, enabled ? 'cue' : 'baseline', labels.join(' > '))
  }
}
console.log('PASS', bytes.size, 'existing clips, 8646 samples. No new drawings.')
