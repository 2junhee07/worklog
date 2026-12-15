import { test } from 'node:test'
import assert from 'node:assert/strict'
import { edgeSide, EdgeTrigger, AutoHide } from '../src/edge.js'

const main = { x: 0, y: 0, width: 1440, height: 900 }
const side = { x: 1440, y: 0, width: 1920, height: 1080 }
const at = (x, y) => ({ x, y })

test('single screen edges', () => {
  assert.equal(edgeSide(at(0, 450), [main]), 'left')
  assert.equal(edgeSide(at(1439, 450), [main]), 'right')
  assert.equal(edgeSide(at(0, 30), [main]), null)
  assert.equal(edgeSide(at(0, 880), [main]), null)
  assert.equal(edgeSide(at(700, 450), [main]), null)
})

test('two monitors: only outer edges', () => {
  assert.equal(edgeSide(at(1439, 450), [main, side]), null)
  assert.equal(edgeSide(at(3359, 500), [main, side]), 'right')
  assert.equal(edgeSide(at(0, 450), [main, side]), 'left')
})

test('dwell fires once per visit and never with a button down', () => {
  const t = new EdgeTrigger(), p = at(0, 450), away = at(700, 450)
  const seq = [[p, 0, null], [p, 0.29, null], [p, 0.3, 'left'], [p, 0.5, null], [away, 0.6, null], [p, 0.7, null], [p, 1.0, 'left']]
  for (const [pt, now, want] of seq) assert.equal(t.update(pt, [main], false, now), want)
  const held = new EdgeTrigger()
  for (let i = 0; i <= 20; i++) assert.equal(held.update(p, [main], true, i * 0.05), null)
})

test('auto hide', () => {
  const h = new AutoHide()
  assert.equal(h.update(true, false, 0), false)
  assert.equal(h.update(false, false, 0), false)
  assert.equal(h.update(false, false, 0.49), false)
  assert.equal(h.update(false, false, 0.5), true)
  const typing = new AutoHide()
  assert.equal(typing.update(false, true, 0), false)
  assert.equal(typing.update(false, true, 5), false)
  const back = new AutoHide()
  assert.equal(back.update(false, false, 0), false)
  assert.equal(back.update(true, false, 0.3), false)
  assert.equal(back.update(false, false, 0.4), false)
  assert.equal(back.update(false, false, 0.6), false)
  h.reset()
  assert.equal(h.update(false, false, 10), false)
  assert.equal(h.update(false, false, 10.5), true)
})
