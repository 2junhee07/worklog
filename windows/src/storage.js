import fs from 'node:fs'
import { decodeFile, emptyData } from './core.js'

const pad = (n) => String(n).padStart(2, '0')
const localStamp = (d) =>
  `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}-${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`

export function loadData(file, now = new Date()) {
  if (!fs.existsSync(file)) return { data: emptyData(), recovered: null, readOnly: false }
  try {
    return { data: decodeFile(fs.readFileSync(file, 'utf8')), recovered: null, readOnly: false }
  } catch {
    const base = `${file}.broken-${localStamp(now)}`
    let dest = base
    for (let n = 1; fs.existsSync(dest); n++) dest = `${base}-${n}`
    try {
      fs.renameSync(file, dest)
      return { data: emptyData(), recovered: dest, readOnly: false }
    } catch {
      return { data: emptyData(), recovered: null, readOnly: true }
    }
  }
}

export function saveData(file, json) {
  const tmp = `${file}.tmp`
  fs.writeFileSync(tmp, json)
  fs.renameSync(tmp, file)
}
