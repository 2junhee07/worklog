const WEEKDAYS = ['일', '월', '화', '수', '목', '금', '토']

const pad = (n, w = 2) => String(n).padStart(w, '0')
const parts = (s) => s.split('-').map(Number)
const utc = (s) => { const [y, m, d] = parts(s); return new Date(Date.UTC(y, m - 1, d)) }
const fromUTC = (t) => dayOf(t.getUTCFullYear(), t.getUTCMonth() + 1, t.getUTCDate())
const sortedSet = (days) => [...new Set(days)].sort()

export const dayOf = (y, m, d) => `${pad(y, 4)}-${pad(m)}-${pad(d)}`
export const yearOf = (s) => parts(s)[0]
export const monthOf = (s) => parts(s)[1]
export const dateOf = (s) => parts(s)[2]

export function parseDay(s) {
  if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return null
  return fromUTC(utc(s)) === s ? s : null
}

export const today = (now = new Date()) => dayOf(now.getFullYear(), now.getMonth() + 1, now.getDate())

export function addDays(s, n) {
  const t = utc(s)
  t.setUTCDate(t.getUTCDate() + n)
  return fromUTC(t)
}

export function addMonths(s, n) {
  const [y, m, d] = parts(s)
  const i = y * 12 + m - 1 + n
  const ny = Math.floor(i / 12), nm = i - ny * 12 + 1
  return dayOf(ny, nm, Math.min(d, new Date(Date.UTC(ny, nm, 0)).getUTCDate()))
}

export const weekdayLabel = (s) => WEEKDAYS[utc(s).getUTCDay()]
export const shortLabel = (s) => `${monthOf(s)}/${dateOf(s)}`
export const monthDayLabel = (s) => `${monthOf(s)}월 ${dateOf(s)}일`
export const longLabel = (s) => `${monthDayLabel(s)} ${weekdayLabel(s)}요일`
export const dayLabel = (s) => `${dateOf(s)}일 (${weekdayLabel(s)})`
export const yearMonthLabel = (s) => `${yearOf(s)}년 ${monthOf(s)}월`
export const relativeLabel = (s, t = today()) => (s === t ? '오늘' : monthDayLabel(s))
export const weekStart = (s) => addDays(s, -((utc(s).getUTCDay() + 6) % 7))
export const firstOfMonth = (s) => s.slice(0, 8) + '01'

const spanLabel = (a, b) => `${monthDayLabel(a)} – ${monthOf(b) === monthOf(a) ? '' : `${monthOf(b)}월 `}${dateOf(b)}일`

export const weekRangeLabel = (s) => spanLabel(weekStart(s), addDays(weekStart(s), 6))

export function monthGrid(s) {
  const month = monthOf(s), days = []
  let d = weekStart(firstOfMonth(s))
  do {
    for (let i = 0; i < 7; i++) { days.push(d); d = addDays(d, 1) }
  } while (monthOf(d) === month)
  return days
}

export function through(a, b) {
  const days = []
  for (let d = a; d <= b; d = addDays(d, 1)) days.push(d)
  return days
}

export function dayRuns(days) {
  const runs = []
  for (const d of sortedSet(days)) {
    const last = runs.at(-1)
    if (last && addDays(last[1], 1) === d) last[1] = d
    else runs.push([d, d])
  }
  return runs
}

export function datesLabel(days, t = today()) {
  const runs = dayRuns(days)
  if (!runs.length) return ''
  const [a, b] = runs[0]
  if (runs.length > 1) return `${monthDayLabel(a)} 외 ${new Set(days).size - 1}일`
  return a === b ? relativeLabel(a, t) : spanLabel(a, b)
}

export const shortDatesLabel = (days) =>
  dayRuns(days).map(([a, b]) => (a === b ? shortLabel(a) : `${shortLabel(a)}–${shortLabel(b)}`)).join(', ')

export function compactDaysLabel(days) {
  const runs = dayRuns(days)
  if (!runs.length) return ''
  const [a, b] = runs[0]
  if (runs.length > 1) return `${dateOf(a)}일 외 ${new Set(days).size - 1}일`
  if (a === b) return dayLabel(a)
  return monthOf(a) === monthOf(b) ? `${dateOf(a)}–${dateOf(b)}일` : `${shortLabel(a)}–${shortLabel(b)}`
}

export const STATUSES = ['active', 'waiting', 'done']
export const STATUS_LABEL = { active: '진행중', waiting: '대기', done: '종료' }

export class WorklogError extends Error {
  constructor(code, detail = '') {
    super(detail || code)
    this.code = code
    this.detail = detail
  }
}

const fail = (code, detail) => { throw new WorklogError(code, detail) }

export const stamp = (date) => date.toISOString().replace(/\.\d+Z$/, 'Z')
const newId = () => crypto.randomUUID().toUpperCase()
const lastDate = (e) => e.dates[e.dates.length - 1]
const cmp = (a, b) => (a < b ? -1 : a > b ? 1 : 0)
const isMissing = (v) => v === undefined || v === null

const text = (v) => (typeof v === 'string' ? v : fail('corrupt', 'text'))
const uuid = (v) => (typeof v === 'string' && /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v) ? v.toUpperCase() : fail('corrupt', 'id'))
const day = (v) => parseDay(v) ?? fail('corrupt', 'date')
const instant = (v) =>
  typeof v === 'string' && /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:?\d{2})$/.test(v) && !isNaN(Date.parse(v))
    ? stamp(new Date(v))
    : fail('corrupt', 'createdAt')

export const emptyData = () => ({ projects: [], entries: [] })

export function decodeFile(json) {
  const raw = JSON.parse(json)
  if (!raw || !Array.isArray(raw.projects) || !Array.isArray(raw.entries)) fail('corrupt', 'shape')
  const projects = raw.projects.map((p) => ({
    id: uuid(p?.id),
    name: text(p.name),
    createdAt: instant(p.createdAt),
    status: isMissing(p.status) ? 'active' : STATUSES.includes(p.status) ? p.status : fail('corrupt', 'status'),
  }))
  const entries = raw.entries.map((e) => {
    const first = day(e?.date)
    const more = isMissing(e.dates) ? [] : Array.isArray(e.dates) ? e.dates.map(day) : fail('corrupt', 'dates')
    return {
      id: uuid(e.id),
      projectId: uuid(e.projectId),
      title: isMissing(e.title) ? text(e.content) : text(e.title),
      body: isMissing(e.body) ? '' : text(e.body),
      requester: isMissing(e.requester) ? null : text(e.requester),
      dates: sortedSet([...more, first]),
      createdAt: instant(e.createdAt),
      pinned: e.pinned === true,
    }
  })
  return { projects: projects.sort((a, b) => cmp(a.createdAt, b.createdAt)), entries: mergedBatches(entries) }
}

export function encodeFile({ projects, entries }) {
  return JSON.stringify({
    entries: entries.map((e) => ({
      body: e.body,
      createdAt: e.createdAt,
      date: e.dates[0],
      ...(e.dates.length > 1 && { dates: e.dates }),
      id: e.id,
      ...(e.pinned && { pinned: true }),
      projectId: e.projectId,
      ...(e.requester !== null && { requester: e.requester }),
      title: e.title,
    })),
    projects: projects.map((p) => ({ createdAt: p.createdAt, id: p.id, name: p.name, status: p.status })),
    version: 1,
  }, null, 2)
}

export function mergedBatches(entries) {
  const out = []
  for (const e of entries) {
    const twin = out.find((o) => o.projectId === e.projectId && o.createdAt === e.createdAt && o.title === e.title
      && o.body === e.body && o.requester === e.requester)
    if (twin) twin.dates = sortedSet([...twin.dates, ...e.dates])
    else out.push({ ...e, dates: [...e.dates] })
  }
  return out
}

export const bodyLines = (body) =>
  body.split(/\r\n|[\n\r\v\f\x85\u2028\u2029]/).map((l) => l.trim()).filter(Boolean)

function validName(data, raw, excluding) {
  const name = raw.trim()
  if (!name) fail('emptyName')
  if (data.projects.some((p) => p.name === name && p.id !== excluding)) fail('duplicateName')
  return name
}

function validated(data, e) {
  const title = e.title.trim()
  if (!title) fail('emptyTitle')
  const dates = sortedSet(e.dates)
  if (!dates.length) fail('noDates')
  const body = e.body.replace(/\s+$/, '')
  if (!data.projects.some((p) => p.id === e.projectId)) fail('unknownProject')
  const requester = e.requester?.trim() || null
  return { ...e, title, dates, body, requester }
}

const indexOrFail = (list, id, code) => {
  const i = list.findIndex((x) => x.id === id)
  return i < 0 ? fail(code) : i
}
const replaced = (list, i, item) => list.map((x, j) => (j === i ? item : x))

export function addProject(data, name, now = new Date()) {
  const project = { id: newId(), name: validName(data, name), createdAt: stamp(now), status: 'active' }
  return [{ ...data, projects: [...data.projects, project] }, project]
}

export function renameProject(data, id, name) {
  const i = indexOrFail(data.projects, id, 'unknownProject')
  return { ...data, projects: replaced(data.projects, i, { ...data.projects[i], name: validName(data, name, id) }) }
}

export function setStatus(data, status, id) {
  const i = indexOrFail(data.projects, id, 'unknownProject')
  return { ...data, projects: replaced(data.projects, i, { ...data.projects[i], status }) }
}

export const deleteProject = (data, id) => ({
  projects: data.projects.filter((p) => p.id !== id),
  entries: data.entries.filter((e) => e.projectId !== id),
})

export const entryCount = (data, id) => data.entries.filter((e) => e.projectId === id).length

export function addEntry(data, { projectId, title, body = '', requester = null, dates }, now = new Date()) {
  const entry = validated(data, { id: newId(), projectId, title, body, requester, dates: [...dates], createdAt: stamp(now), pinned: false })
  return [{ ...data, entries: [...data.entries, entry] }, entry]
}

export function updateEntry(data, entry) {
  const i = indexOrFail(data.entries, entry.id, 'unknownEntry')
  return { ...data, entries: replaced(data.entries, i, validated(data, entry)) }
}

export function setPinned(data, pinned, id) {
  const i = indexOrFail(data.entries, id, 'unknownEntry')
  return { ...data, entries: replaced(data.entries, i, { ...data.entries[i], pinned }) }
}

export const deleteEntry = (data, id) => ({ ...data, entries: data.entries.filter((e) => e.id !== id) })

export const entriesInProject = (data, id) =>
  data.entries.filter((e) => id === null || e.projectId === id)
    .sort((a, b) => cmp(lastDate(b), lastDate(a)) || cmp(b.createdAt, a.createdAt))

const fold = (s) => s.normalize('NFKC').toLocaleLowerCase()

export function search(data, query) {
  const terms = fold(query).split(/\s+/).filter(Boolean)
  if (!terms.length) return []
  const names = new Map(data.projects.map((p) => [p.id, p.name]))
  return entriesInProject(data, null).filter((e) => {
    const text = fold([e.title, e.body, e.requester ?? '', names.get(e.projectId) ?? ''].join('\n'))
    return terms.every((t) => text.includes(t))
  })
}

export const entriesOn = (data, d) =>
  data.entries.filter((e) => e.dates.includes(d)).sort((a, b) => cmp(a.createdAt, b.createdAt))

export function projectsByRecentUse(data) {
  const last = new Map()
  for (const e of data.entries) if (!(last.get(e.projectId) >= e.createdAt)) last.set(e.projectId, e.createdAt)
  const used = data.projects.filter((p) => last.has(p.id)).sort((a, b) => cmp(last.get(b.id), last.get(a.id)))
  return [...used, ...data.projects.filter((p) => !last.has(p.id))]
}

export function pickerProjects(data, selected) {
  const recent = projectsByRecentUse(data)
  return [
    ...recent.filter((p) => p.status === 'active'),
    ...recent.filter((p) => p.status === 'waiting'),
    ...recent.filter((p) => p.status === 'done' && p.id === selected),
  ]
}

export function groupedByDay(entries) {
  const groups = new Map()
  for (const e of entries) {
    const d = lastDate(e)
    groups.set(d, [...(groups.get(d) ?? []), e])
  }
  return [...groups].map(([d, list]) => ({ day: d, entries: list })).sort((a, b) => cmp(b.day, a.day))
}

export function weekGroups(start, projects, entries) {
  const end = addDays(start, 6)
  const firstIn = (e) => e.dates.find((d) => d >= start && d <= end)
  return projects.flatMap((project) => {
    const mine = entries.filter((e) => e.projectId === project.id && firstIn(e))
      .sort((a, b) => cmp(firstIn(a), firstIn(b)) || cmp(a.createdAt, b.createdAt))
    return mine.length ? [{ project, entries: mine }] : []
  })
}

export const weekSummaryText = (groups) =>
  groups.map((g) => [
    `[${g.project.name}]`,
    ...g.entries.flatMap((e) => [
      `- ${shortDatesLabel(e.dates)} ${e.title}${e.requester === null ? '' : ` (${e.requester})`}`,
      ...bodyLines(e.body).map((l) => '  ' + l),
    ]),
  ].join('\n')).join('\n\n')
