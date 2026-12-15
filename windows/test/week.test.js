import { test } from 'node:test'
import assert from 'node:assert/strict'
import * as c from '../src/core.js'

const d = (m, dd, y = 2026) => c.dayOf(y, m, dd)
let seq = 0
const p = (name) => ({ id: `P${seq++}`, name, createdAt: '1970-01-01T00:00:00Z', status: 'active' })
const at = (t) => new Date(t * 1000).toISOString().replace(/\.\d+Z$/, 'Z')
const e = (pr, title, requester, dates, t = 0, body = '') =>
  ({ id: `E${seq++}`, projectId: pr.id, title, body, requester, dates: [].concat(dates), createdAt: at(t) })

test('summary text', () => {
  const a = p('A사업'), b = p('B사업'), cc = p('C사업')
  const es = [e(a, '미팅자료 준비', '박과장', d(12, 17)), e(cc, '지난주', null, d(12, 8)),
    e(b, '계약서 검토', '김부장', d(12, 16)), e(a, '견적서 작성', '김부장', d(12, 15))]
  assert.equal(c.weekSummaryText(c.weekGroups(d(12, 14), [a, b, cc], es)),
    '[A사업]\n- 12/15 견적서 작성 (김부장)\n- 12/17 미팅자료 준비 (박과장)\n\n[B사업]\n- 12/16 계약서 검토 (김부장)')
})

test('no requester omits parens; body lines follow indented', () => {
  const a = p('A사업')
  const x = e(a, '견적서 작성', '김부장', d(12, 15), 0, '  거래처 3곳 단가 비교 \n\n   \n최종본 메일 발송\t')
  assert.equal(c.weekSummaryText(c.weekGroups(d(12, 14), [a], [x, e(a, '회의', null, d(12, 16))])),
    '[A사업]\n- 12/15 견적서 작성 (김부장)\n  거래처 3곳 단가 비교\n  최종본 메일 발송\n- 12/16 회의')
})

test('same day ordered by creation; sunday and year boundary', () => {
  const a = p('A')
  assert.deepEqual(c.weekGroups(d(12, 14), [a], [e(a, '둘째', null, d(12, 15), 2), e(a, '첫째', null, d(12, 15), 1)])[0].entries.map((x) => x.title), ['첫째', '둘째'])
  const sunday = e(a, '일요일', null, d(12, 20))
  assert.equal(c.weekGroups(d(12, 14), [a], [sunday]).length, 1)
  assert.equal(c.weekGroups(d(12, 21), [a], [sunday]).length, 0)
  const es = [e(a, 'in', null, d(1, 3, 2027)), e(a, 'out', null, d(1, 4, 2027))]
  assert.deepEqual(c.weekGroups(d(12, 28), [a], es)[0].entries.map((x) => x.title), ['in'])
  assert.equal(c.weekSummaryText([]), '')
})

test('grouped by last day, newest first, order kept within a day', () => {
  const a = p('A')
  const groups = c.groupedByDay([e(a, '16-1', null, d(12, 16)), e(a, '14', null, d(12, 14)), e(a, '16-2', null, d(12, 16)), e(a, '15', null, d(12, 15))])
  assert.deepEqual(groups.map((g) => g.day), [d(12, 16), d(12, 15), d(12, 14)])
  assert.deepEqual(groups[0].entries.map((x) => x.title), ['16-1', '16-2'])
  assert.deepEqual(c.groupedByDay([]), [])
})

test('several days on one line; a range from last week still shows', () => {
  const a = p('A')
  const x = e(a, '출장', '김부장', [d(12, 15), d(12, 16), d(12, 18)], 5, '현장 점검')
  assert.equal(c.weekSummaryText(c.weekGroups(d(12, 14), [a], [e(a, '회의', null, d(12, 17)), x])),
    '[A]\n- 12/15–12/16, 12/18 출장 (김부장)\n  현장 점검\n- 12/17 회의')
  const y = e(a, '점검', null, c.through(d(12, 11), d(12, 15)))
  assert.equal(c.weekSummaryText(c.weekGroups(d(12, 14), [a], [y])), '[A]\n- 12/11–12/15 점검')
})
