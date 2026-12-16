import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import * as c from '../src/core.js'
import { loadData, saveData } from '../src/storage.js'

const d = (dd) => c.dayOf(2026, 12, dd)
const clock = () => { let t = 1_800_000_000_000; return () => new Date((t += 1000)) }
const code = (fn) => { try { fn() } catch (e) { return e.code } }
const tempFile = () => path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'worklog-')), 'data.json')
const reload = (data) => c.decodeFile(c.encodeFile(data))

test('add and reload round trip', () => {
  let data = c.emptyData(), p, e
  ;[data, p] = c.addProject(data, 'A사업')
  ;[data, e] = c.addEntry(data, { projectId: p.id, title: '견적서 작성', body: '거래처 3곳 단가 비교\n최종본 메일 발송', requester: '김부장', dates: [d(15)] })
  assert.deepEqual(reload(data), data)
  assert.equal(reload(data).entries[0].body, '거래처 3곳 단가 비교\n최종본 메일 발송')
  assert.match(e.id, /^[0-9A-F-]{36}$/)
  assert.match(e.createdAt, /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/)
})

test('legacy content field loads as title and is written as title', () => {
  const legacy = JSON.stringify({
    entries: [
      { content: '견적서 작성', createdAt: '2026-12-15T01:00:00Z', date: '2026-12-15', id: '11111111-1111-1111-1111-111111111111', projectId: '22222222-2222-2222-2222-222222222222', requester: '김부장' },
      { content: '회의', createdAt: '2026-12-14T01:00:00Z', date: '2026-12-14', id: '33333333-3333-3333-3333-333333333333', projectId: '22222222-2222-2222-2222-222222222222' },
    ],
    projects: [{ createdAt: '2026-12-01T00:00:00Z', id: '22222222-2222-2222-2222-222222222222', name: 'A사업' }],
    version: 1,
  })
  const data = c.decodeFile(legacy)
  assert.deepEqual(data.entries.map((e) => e.title), ['견적서 작성', '회의'])
  assert.deepEqual(data.entries.map((e) => e.body), ['', ''])
  assert.deepEqual(data.entries.map((e) => e.requester), ['김부장', null])
  assert.deepEqual(data.projects.map((p) => p.status), ['active'])
  const raw = c.encodeFile(data)
  assert.ok(raw.includes('"title"') && raw.includes('"body"') && !raw.includes('"content"'))
})

test('reads what the mac app writes', () => {
  const mac = `{
  "entries" : [
    {
      "body" : "",
      "createdAt" : "2026-12-15T01:00:00Z",
      "date" : "2026-12-14",
      "dates" : [
        "2026-12-14",
        "2026-12-15"
      ],
      "id" : "e621e1f8-c36c-495a-93fc-0c247a3e6e5f",
      "projectId" : "22222222-2222-2222-2222-222222222222",
      "title" : "점검"
    }
  ],
  "projects" : [
    {
      "createdAt" : "2026-12-01T09:00:00+09:00",
      "id" : "22222222-2222-2222-2222-222222222222",
      "name" : "A\\/B",
      "status" : "waiting"
    }
  ],
  "version" : 1
}`
  const data = c.decodeFile(mac)
  assert.deepEqual(data.entries[0].dates, [d(14), d(15)])
  assert.equal(data.entries[0].id, 'E621E1F8-C36C-495A-93FC-0C247A3E6E5F')
  assert.equal(data.projects[0].createdAt, '2026-12-01T00:00:00Z')
  assert.equal(data.projects[0].name, 'A/B')
  assert.equal(data.projects[0].status, 'waiting')
})

test('body keeps inner lines and drops trailing whitespace', () => {
  let [data, p] = c.addProject(c.emptyData(), 'A')
  let e
  ;[data, e] = c.addEntry(data, { projectId: p.id, title: 't', body: '  첫 줄\n\n둘째 줄 \n \n', dates: [d(14)] })
  assert.equal(e.body, '  첫 줄\n\n둘째 줄')
  data = c.updateEntry(data, { ...e, body: ' \n\n' })
  assert.equal(data.entries[0].body, '')
})

test('project name validation', () => {
  let [data, a] = c.addProject(c.emptyData(), 'A사업')
  assert.equal(code(() => c.addProject(data, '  ')), 'emptyName')
  assert.equal(code(() => c.addProject(data, ' A사업 ')), 'duplicateName')
  data = c.renameProject(data, a.id, 'A사업')
  let b
  ;[data, b] = c.addProject(data, 'B사업')
  assert.equal(code(() => c.renameProject(data, b.id, 'A사업')), 'duplicateName')
  assert.equal(code(() => c.renameProject(data, b.id, ' ')), 'emptyName')
})

test('entry validation', () => {
  let [data, p] = c.addProject(c.emptyData(), 'A')
  assert.equal(code(() => c.addEntry(data, { projectId: p.id, title: '   ', dates: [d(14)] })), 'emptyTitle')
  assert.equal(code(() => c.addEntry(data, { projectId: 'X', title: 'x', dates: [d(14)] })), 'unknownProject')
  assert.equal(code(() => c.addEntry(data, { projectId: p.id, title: 'x', dates: [] })), 'noDates')
  let e
  ;[data, e] = c.addEntry(data, { projectId: p.id, title: ' 회의 ', requester: '  ', dates: [d(14)] })
  assert.equal(e.requester, null)
  assert.equal(e.title, '회의')
  assert.equal(code(() => c.updateEntry(data, { ...e, title: '  ' })), 'emptyTitle')
  data = c.updateEntry(data, { ...e, title: ' 수정 ', requester: ' 박과장 ' })
  assert.equal(data.entries[0].title, '수정')
  assert.equal(data.entries[0].requester, '박과장')
  const gone = c.deleteEntry(data, e.id)
  assert.equal(code(() => c.updateEntry(gone, e)), 'unknownEntry')
})

test('deleting a project deletes its entries', () => {
  let data = c.emptyData(), a, b
  ;[data, a] = c.addProject(data, 'A')
  ;[data, b] = c.addProject(data, 'B')
  ;[data] = c.addEntry(data, { projectId: a.id, title: '1', dates: [d(14)] })
  ;[data] = c.addEntry(data, { projectId: a.id, title: '2', dates: [d(14)] })
  ;[data] = c.addEntry(data, { projectId: b.id, title: '3', dates: [d(14)] })
  assert.equal(c.entryCount(data, a.id), 2)
  data = c.deleteProject(data, a.id)
  assert.equal(data.entries.length, 1)
})

test('orderings', () => {
  const now = clock()
  let data = c.emptyData(), a, b, cc
  ;[data, a] = c.addProject(data, 'A', now())
  ;[data, b] = c.addProject(data, 'B', now())
  ;[data, cc] = c.addProject(data, 'C', now())
  ;[data] = c.addEntry(data, { projectId: a.id, title: '1', requester: '김부장', dates: [d(14)] }, now())
  ;[data] = c.addEntry(data, { projectId: b.id, title: '2', requester: '박과장', dates: [d(16)] }, now())
  ;[data] = c.addEntry(data, { projectId: a.id, title: '3', requester: '김부장', dates: [d(15)] }, now())
  assert.deepEqual(c.entriesInProject(data, null).map((e) => e.dates[0]), [d(16), d(15), d(14)])
  assert.equal(c.entriesInProject(data, a.id).length, 2)
  assert.deepEqual(c.projectsByRecentUse(data).map((p) => p.name), ['A', 'B', 'C'])
  ;[data] = c.addEntry(data, { projectId: b.id, title: '4', dates: [d(14)] }, now())
  assert.deepEqual(c.projectsByRecentUse(data).map((p) => p.id), [b.id, a.id, cc.id])
  assert.deepEqual(c.entriesOn(data, d(14)).map((e) => e.title), ['1', '4'])
})

test('status and picker order', () => {
  const now = clock()
  let data = c.emptyData(), a, b, cc, z
  ;[data, a] = c.addProject(data, 'A', now())
  ;[data, b] = c.addProject(data, 'B', now())
  ;[data, cc] = c.addProject(data, 'C', now())
  ;[data, z] = c.addProject(data, 'D', now())
  ;[data] = c.addEntry(data, { projectId: a.id, title: '1', dates: [d(14)] }, now())
  ;[data] = c.addEntry(data, { projectId: z.id, title: '2', dates: [d(14)] }, now())
  data = c.setStatus(data, 'waiting', b.id)
  data = c.setStatus(data, 'done', cc.id)
  assert.equal(code(() => c.setStatus(data, 'done', 'X')), 'unknownProject')
  assert.deepEqual(c.pickerProjects(data, null).map((p) => p.name), ['D', 'A', 'B'])
  assert.deepEqual(c.pickerProjects(data, a.id).map((p) => p.name), ['D', 'A', 'B'])
  assert.deepEqual(c.pickerProjects(data, cc.id).map((p) => p.name), ['D', 'A', 'B', 'C'])
  assert.deepEqual(reload(data).projects.map((p) => p.status), ['active', 'waiting', 'done', 'active'])
})

test('one entry holds several days', () => {
  let [data, p] = c.addProject(c.emptyData(), 'A사업')
  let e
  ;[data, e] = c.addEntry(data, { projectId: p.id, title: '출장', dates: [d(17), d(15), d(16), d(15)] })
  assert.equal(data.entries.length, 1)
  assert.deepEqual(e.dates, [d(15), d(16), d(17)])
  assert.deepEqual(reload(data).entries, [e])
  assert.deepEqual(c.entriesOn(data, d(16)), [e])
  assert.deepEqual(c.entriesOn(data, d(18)), [])
  const raw = JSON.parse(c.encodeFile(data)).entries[0]
  assert.equal(raw.date, d(15))
  data = c.updateEntry(data, { ...e, dates: [d(16), d(14), d(15)] })
  assert.deepEqual(reload(data).entries[0].dates, [d(14), d(15), d(16)])
})

test('copies saved together are merged on load', () => {
  const pid = '22222222-2222-2222-2222-222222222222'
  const entry = (id, day, at) => ({ id, projectId: pid, title: '크롤링', body: '내역', date: day, createdAt: at })
  const json = JSON.stringify({ version: 1, projects: [{ id: pid, name: 'Office', createdAt: '2026-12-01T00:00:00Z' }], entries: [
    entry('11111111-1111-1111-1111-111111111111', '2026-12-15', '2026-12-15T01:00:00Z'),
    entry('33333333-3333-3333-3333-333333333333', '2026-12-14', '2026-12-15T01:00:00Z'),
    entry('44444444-4444-4444-4444-444444444444', '2026-12-16', '2026-12-15T02:00:00Z'),
  ] })
  assert.deepEqual(c.decodeFile(json).entries.map((e) => e.dates), [[d(14), d(15)], [d(16)]])
})

test('broken file is moved aside and never overwrites an older backup', () => {
  const file = tempFile()
  const fixed = new Date(2026, 11, 15, 9, 0, 0)
  fs.writeFileSync(file, '{not json')
  const first = loadData(file, fixed)
  assert.deepEqual(first.data, c.emptyData())
  assert.ok(path.basename(first.recovered).startsWith('data.json.broken-20261215-090000'))
  assert.equal(fs.readFileSync(first.recovered, 'utf8'), '{not json')
  fs.writeFileSync(file, '{"projects": 3}')
  const second = loadData(file, fixed)
  assert.notEqual(second.recovered, first.recovered)
  assert.equal(fs.readFileSync(second.recovered, 'utf8'), '{"projects": 3}')
  saveData(file, c.encodeFile(c.emptyData()))
  assert.deepEqual(loadData(file).data, c.emptyData())
})

test('missing file loads empty', () => {
  assert.deepEqual(loadData(tempFile()), { data: c.emptyData(), recovered: null, readOnly: false })
})

test('search matches title, body, requester and project name', () => {
  const now = clock()
  let data = c.emptyData(), a, b, e1, e2, e3
  ;[data, a] = c.addProject(data, 'A사업', now())
  ;[data, b] = c.addProject(data, '사내 시스템', now())
  ;[data, e1] = c.addEntry(data, { projectId: a.id, title: '견적서 작성', body: '거래처 3곳 단가 비교', requester: '김부장', dates: [d(10)] }, now())
  ;[data, e2] = c.addEntry(data, { projectId: b.id, title: 'Server 점검', dates: [d(14)] }, now())
  ;[data, e3] = c.addEntry(data, { projectId: a.id, title: '회의', body: '견적 검토', requester: '박과장', dates: [d(15)] }, now())
  const ids = (q) => c.search(data, q).map((e) => e.id)
  assert.deepEqual(ids('견적'), [e3.id, e1.id])
  assert.deepEqual(ids('단가'), [e1.id])
  assert.deepEqual(ids('박과장'), [e3.id])
  assert.deepEqual(ids('사내'), [e2.id])
  assert.deepEqual(ids('server'), [e2.id])
  assert.deepEqual(ids('견적 김부장'), [e1.id])
  assert.deepEqual(ids('  '), [])
  assert.deepEqual(ids('없는말'), [])
})

test('pinned entry persists and only pinned entries write the key', () => {
  let [data, p] = c.addProject(c.emptyData(), 'A')
  let a
  ;[data, a] = c.addEntry(data, { projectId: p.id, title: '계정 정보', dates: [d(10)] })
  ;[data] = c.addEntry(data, { projectId: p.id, title: '회의', dates: [d(15)] })
  assert.equal(a.pinned, false)
  data = c.setPinned(data, true, a.id)
  assert.deepEqual(reload(data), data)
  assert.deepEqual(JSON.parse(c.encodeFile(data)).entries.map((e) => e.pinned), [true, undefined])
  data = c.updateEntry(data, { ...data.entries[0], title: '계정 정보 수정' })
  assert.equal(data.entries[0].pinned, true)
  data = c.setPinned(data, false, a.id)
  assert.deepEqual(reload(data).entries.map((e) => e.pinned), [false, false])
  assert.equal(code(() => c.setPinned(data, true, 'X')), 'unknownEntry')
})
