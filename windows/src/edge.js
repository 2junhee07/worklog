const contains = (r, p) => p.x >= r.x && p.x < r.x + r.width && p.y >= r.y && p.y < r.y + r.height

export function edgeSide(p, screens) {
  for (const s of screens) {
    if (p.y < s.y + s.height * 0.1 || p.y > s.y + s.height * 0.9) continue
    let side, outside
    if (p.x >= s.x && p.x <= s.x + 1) {
      side = 'left'; outside = { x: p.x - 2, y: p.y }
    } else if (p.x <= s.x + s.width && p.x >= s.x + s.width - 1) {
      side = 'right'; outside = { x: p.x + 2, y: p.y }
    } else continue
    if (!screens.some((o) => o !== s && contains(o, outside))) return side
  }
  return null
}

export { contains }

export class EdgeTrigger {
  dwell = 0.3
  #side = null
  #since = 0
  #fired = false

  update(point, screens, buttonsDown, now) {
    const current = buttonsDown ? null : edgeSide(point, screens)
    if (!current) {
      this.#side = null; this.#fired = false
      return null
    }
    if (current !== this.#side) { this.#side = current; this.#since = now; this.#fired = false }
    if (!this.#fired && now - this.#since >= this.dwell) { this.#fired = true; return current }
    return null
  }
}

export class AutoHide {
  delay = 0.5
  #outsideSince = null

  reset() { this.#outsideSince = null }

  update(mouseInside, isTyping, now) {
    if (mouseInside || isTyping) { this.#outsideSince = null; return false }
    this.#outsideSince ??= now
    return now - this.#outsideSince >= this.delay
  }
}
