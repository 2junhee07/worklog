import { test } from 'node:test'
import assert from 'node:assert/strict'
import * as c from '../src/core.js'

const d = (m, dd, y = 2026) => c.dayOf(y, m, dd)

test('week starts on monday', () => {
  assert.equal(c.weekStart(d(12, 14)), d(12, 14))
  assert.equal(c.weekStart(d(12, 20)), d(12, 14))
  assert.equal(c.weekStart(d(1, 3, 2027)), d(12, 28))
})

test('adding crosses month and year', () => {
  assert.equal(c.addDays(d(12, 28), 6), d(1, 3, 2027))
  assert.equal(c.addDays(d(3, 1), -1), d(2, 28))
  assert.equal(c.addMonths(d(12, 1), 1), d(1, 1, 2027))
  assert.equal(c.addMonths(d(1, 1, 2027), -1), d(12, 1))
  assert.equal(c.addMonths(d(1, 31), 1), d(2, 28))
})

test('parse rejects invalid days', () => {
  assert.equal(c.parseDay('2026-02-30'), null)
  assert.equal(c.parseDay('2026-2-3'), null)
  assert.equal(c.parseDay('abc'), null)
  assert.equal(c.parseDay('2026-13-01'), null)
  assert.equal(c.parseDay('2026-12-14'), '2026-12-14')
})

test('labels', () => {
  assert.equal(c.shortLabel(d(1, 5)), '1/5')
  assert.equal(c.weekdayLabel(d(1, 5)), '월')
  assert.equal(c.monthDayLabel(d(12, 18)), '12월 18일')
  assert.equal(c.longLabel(d(12, 18)), '12월 18일 금요일')
  assert.equal(c.dayLabel(d(12, 14)), '14일 (월)')
  assert.equal(c.dayLabel(d(1, 3, 2027)), '3일 (일)')
  assert.equal(c.yearMonthLabel(d(12, 1)), '2026년 12월')
  assert.equal(c.relativeLabel(d(12, 18), d(12, 18)), '오늘')
  assert.equal(c.relativeLabel(d(12, 18), d(12, 17)), '12월 18일')
  assert.equal(c.weekRangeLabel(d(12, 14)), '12월 14일 – 20일')
  assert.equal(c.weekRangeLabel(d(12, 18)), '12월 14일 – 20일')
  assert.equal(c.weekRangeLabel(d(12, 29, 2025)), '12월 29일 – 1월 4일')
  assert.equal(c.weekRangeLabel(d(3, 30)), '3월 30일 – 4월 5일')
})

test('ranges and their labels', () => {
  assert.deepEqual(c.through(d(12, 30), d(1, 2, 2027)), [d(12, 30), d(12, 31), d(1, 1, 2027), d(1, 2, 2027)])
  assert.deepEqual(c.through(d(12, 5), d(12, 4)), [])
  assert.deepEqual(c.dayRuns([d(12, 3), d(11, 30), d(12, 1), d(12, 5), d(12, 2)]), [[d(11, 30), d(12, 3)], [d(12, 5), d(12, 5)]])
  const today = d(12, 15)
  assert.equal(c.datesLabel([today], today), '오늘')
  assert.equal(c.datesLabel([d(12, 3)], today), '12월 3일')
  assert.equal(c.datesLabel(c.through(d(12, 1), d(12, 5)), today), '12월 1일 – 5일')
  assert.equal(c.datesLabel([d(12, 30), d(12, 31), d(1, 1, 2027)], today), '12월 30일 – 1월 1일')
  assert.equal(c.datesLabel([d(12, 1), d(12, 3), d(12, 8)], today), '12월 1일 외 2일')
  assert.equal(c.shortDatesLabel([d(12, 3), d(12, 1), d(12, 2), d(12, 5)]), '12/1–12/3, 12/5')
  assert.equal(c.compactDaysLabel([d(12, 14)]), '14일 (월)')
  assert.equal(c.compactDaysLabel([d(12, 14), d(12, 15)]), '14–15일')
  assert.equal(c.compactDaysLabel([d(12, 31), d(1, 1, 2027)]), '12/31–1/1')
  assert.equal(c.compactDaysLabel([d(12, 14), d(12, 16), d(12, 18)]), '14일 외 2일')
})

test('month grid covers whole weeks, monday first', () => {
  const grid = c.monthGrid(d(12, 15))
  assert.equal(grid.length % 7, 0)
  assert.equal(grid[0], d(11, 30))
  assert.equal(grid.filter((x) => c.monthOf(x) === 12).length, 31)
  assert.equal(c.monthGrid(d(2, 1, 2027)).length, 28)
})
