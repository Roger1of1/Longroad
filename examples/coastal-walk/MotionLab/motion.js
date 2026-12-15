// Review-only choreography. The production movement table owns the gesture and its hold.
(function (scope) {
  'use strict'
  const identity = x => x
  const smooth = u => u * u * (3 - 2 * u)
  const clamp = x => Math.min(1, Math.max(0, x))
  const duration = 12
  const order = ['child', 'middle', 'old']
  const settings = {
    child:  { scale: .86 / 600, phase: 43 },
    middle: { scale: 1 / 700, phase: 205 },
    old:    { scale: .96 / 591, phase: 314 }
  }

  // Distance and pose use the same clock. Pixel distances refer to the unscaled source.
  function compose(table, age, events = true) {
    const frames = [], factor = settings[age].scale
    let clock = 0, distance = 0
    function add(clip, index, step, label, seconds, scale = 1) {
      const c = table.clips[clip]
      if (!clip.startsWith(age + '.') || !c || !c.frames[index]) throw Error('Invalid frame ' + clip + ' ' + index)
      const dt = seconds || 1 / c.fps
      frames.push({ clip, index, start: clock, dt, label, distance, advance: step * factor, scale: scale * factor })
      distance += step * factor
      clock += dt
    }
    function walk(clip, first, count, stride, speed = identity) {
      const c = table.clips[clip]
      for (let i = 0; i < count; i++) {
        const rate = speed === identity ? 1 : speed(i, count)
        add(clip, (first + i) % c.frames.length, stride, 'walk', 1 / (c.fps * rate))
      }
    }
    if (age === 'child') {
      const move = table.moves.moves['child.stretch']
      const [first, last] = move.frames
      const c = table.clips[move.clip]
      const hold = (move.hold.seconds[0] + move.hold.seconds[1]) / 2
      if (events) {
        // Reuse the approach, real foot plant, hold and takeoff that surround the packed stretch.
        const decel = [40, 33, 24, 12, 6, 2, 0, 0, 0, 0]
        for (let i = 24; i < first; i++) add(move.clip, i, i < 34 ? 44 : decel[i - 34], 'approach')
        for (let i = first; i <= last; i++) {
          add(move.clip, i, 0, 'stretch', 1 / c.fps + (i === move.hold.frame ? hold : 0))
        }
        const start = [0, 0, 2, 7, 16, 28, 37]
        for (let i = last + 1; i < c.frames.length; i++) add(move.clip, i, start[i-last-1] ?? 44, 'depart')
      }
      // Only stride frames repeat. A second stretch requires a new cue.
      for (let i = 0; clock < duration; i++) add(move.clip, 11 + i % 22, 45, 'walk')
    } else if (age === 'middle') {
      if (events) {
        walk('middle.walk', 0, 75, 36, (i, n) => 1 + .16 * smooth(clamp((i - n + 8) / 7)))
        for (let i = 0; i < 60; i++) {
          const rate = .85 + .15 * smooth(clamp(Math.min(i, 59 - i) / 6))
          add('middle.run', i % 30, 90, 'run', 1 / (15 * rate), 700 / 745)
        }
      }
      walk('middle.walk', 0, 185, 36)
    } else if (age === 'old') {
      if (events) {
        walk('old.walk', 0, 114, 15, (i, n) => 1 - .40 * smooth(clamp((i - n + 8) / 7)))
        for (let i = 0; i < 30; i++) add('old.stand', i, 0, 'cane', 1 / 15, 591 / 577)
      }
      walk('old.walk', events ? 24 : 0, 193, 15, i => events ? .63 + .37 * smooth(clamp(i / 9)) : 1)
    } else { throw Error('Unsupported age') }
    return frames
  }

  function at(frames, time) {
    const t = Math.max(0, Math.min(duration, time))
    let low = 0, high = frames.length
    while (low + 1 < high) {
      const mid = (low + high) >> 1
      if (frames[mid].start <= t) low = mid
      else high = mid
    }
    const frame = frames[low], progress = clamp((t - frame.start) / frame.dt)
    const world = frame.distance + progress * frame.advance
    const lead = .28 * (1 - Math.exp(-world / .28))
    return { ...frame, world, camera: world - lead, lead }
  }

  function paint(ctx, width, height, age, state, table, art, actor) {
    const size = height * .477
    const distance = state.camera * size
    const floor = height * .825
    const x = .425 * width + (state.lead - .28) * size
    const origin = settings[age].phase
    ctx.save()
    ctx.beginPath()
    ctx.rect(0, 0, width, height)
    ctx.clip()
    const h = height * .89
    // The distant landmark stays in the forward third of the small review window.
    const tower = .80 * width - distance * .035
    ctx.drawImage(art.bay, tower - 1522 / 724 * h, 0, h * 3, h)
    function stripe(image, length, depth, edge, speed) {
      const unit = size / 280
      let left = -((distance * speed + origin * unit) % (length * unit))
      while (left < width) {
        ctx.drawImage(image, left, floor + edge * unit, length * unit + .35, depth * unit)
        left += length * unit
      }
    }
    stripe(art.dunes, 967, 148, -168, .29)
    stripe(art.path, 1380, 132, -61, 1)
    ctx.beginPath()
    ctx.ellipse(x + .024 * size, floor + 1, size * .22, size * .023, 0, 0, 2 * Math.PI)
    ctx.fillStyle = 'rgba(100,65,32,0.17)'
    ctx.fill()
    const c = table.clips[state.clip], k = state.scale * size
    ctx.drawImage(actor, x - c.originPx[0] * k, floor - c.originPx[1] * k, c.size[0] * k, c.size[1] * k)
    stripe(art.bank, 1547, 300, -14, 1.18)
    ctx.restore()
  }

  scope.coastalMotion = { at, order, compose, paint, duration }
})(typeof module === 'undefined' ? window : module.exports)
