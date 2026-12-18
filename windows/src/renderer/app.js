import { render, createContext } from 'preact'
import { useContext, useState, useEffect, useLayoutEffect, useRef } from 'preact/hooks'
import { html } from './html.js'
import * as c from '../core.js'
import { Icon } from './icons.js'

const api = window.api
const Ctx = createContext()
const PALETTE = ['#0a84ff', '#ff9f0a', '#30d158', '#bf5af2', '#ff375f', '#64d2ff']
const TABS = [['list', '목록'], ['calendar', '캘린더'], ['week', '주간']]
const MODES = [['single', '하루'], ['several', '여러 날'], ['range', '기간']]
const WEEK_HEAD = ['월', '화', '수', '목', '금', '토', '일']
const MESSAGES = {
  emptyTitle: '제목을 입력하세요',
  noDates: '날짜를 고르세요',
  emptyName: '사업 이름을 입력하세요',
  duplicateName: '같은 이름의 사업이 이미 있습니다',
  unknownProject: '사업을 선택하세요',
  unknownEntry: '기록을 찾을 수 없습니다',
}

const cls = (...names) => names.filter(Boolean).join(' ')
const projectColor = (id, projects) => PALETTE[Math.max(0, projects.findIndex((p) => p.id === id)) % PALETTE.length]
const messageFor = (e) => (e.code === 'saveFailed' ? `저장하지 못했습니다: ${e.detail}` : MESSAGES[e.code] ?? String(e.message ?? e))
const sameDays = (a, b) => a.length === b.length && a.every((d, i) => d === b[i])
const sorted = (days) => [...new Set(days)].sort()

function glideEasing() {
  const zeta = 0.8, omega = (2 * Math.PI) / 0.35, damped = omega * Math.sqrt(1 - zeta * zeta), steps = 40
  const points = Array.from({ length: steps + 1 }, (_, i) => {
    const t = (0.5 * i) / steps
    const x = 1 - Math.exp(-zeta * omega * t) * (Math.cos(damped * t) + ((zeta * omega) / damped) * Math.sin(damped * t))
    return i === steps ? '1' : x.toFixed(4)
  })
  return `linear(${points.join(', ')})`
}
document.documentElement.style.setProperty('--glide', glideEasing())

function useEnter(fn) {
  const state = useRef({}).current
  state.fn = fn
  return {
    onKeyDown: (e) => {
      if (e.ctrlKey || e.metaKey || (e.key !== 'Enter' && e.code !== 'Enter' && e.code !== 'NumpadEnter')) return
      if (e.isComposing || e.keyCode === 229) { state.pending = true; return }
      if (e.key !== 'Enter' || performance.now() < (state.until ?? 0)) return
      e.preventDefault()
      state.fn()
    },
    oncompositionend: () => {
      if (!state.pending) return
      state.pending = false
      state.until = performance.now() + 150
      setTimeout(() => state.fn())
    },
  }
}

function rectIn(container, el) {
  const a = container.getBoundingClientRect(), b = el.getBoundingClientRect()
  return { left: b.left - a.left, top: b.top - a.top, right: b.right - a.left, bottom: b.bottom - a.top, width: b.width }
}

function Slide({ value, rank = (v) => v, clip = false, class: extra, children: draw }) {
  const state = useRef({ items: [{ value, key: 0, motion: '' }], last: value, next: 1 }).current
  const [, redraw] = useState(0)
  if (value !== state.last) {
    const forward = rank(value) > rank(state.last)
    state.items = [
      { ...state.items.at(-1), motion: forward ? 'out-left' : 'out-right' },
      { value, key: state.next++, motion: forward ? 'in-right' : 'in-left' },
    ]
    state.last = value
  }
  const settle = (key) => {
    if (state.items.length < 2 || state.items[0].key !== key) return
    state.items = [{ ...state.items[1], motion: '' }]
    redraw((n) => n + 1)
  }
  return html`<div class=${cls('slide', clip && 'clip', extra)}>
    ${state.items.map((item) => html`<div key=${item.key} class=${cls('slide-item', item.motion)}
      onAnimationEnd=${(e) => e.target === e.currentTarget && settle(item.key)}>${draw(item.value)}</div>`)}
  </div>`
}

function SlidingTabs({ value, options, onChange, label }) {
  const index = options.findIndex(([v]) => v === value)
  return html`<div class="tabs" role="tablist" aria-label=${label} style=${`--n:${options.length};--i:${index}`}>
    <div class="tabs-pill" />
    ${options.map(([v, title]) => html`<button key=${v} class=${cls('tab', v === value && 'on')} role="tab"
      aria-selected=${v === value} onClick=${() => onChange(v)}>${title}</button>`)}
  </div>`
}

function CircleButton({ icon, label, on = false, onClick }) {
  return html`<button class=${cls('circle', on && 'on')} aria-label=${label} title=${label} onClick=${onClick}>
    <${Icon} name=${icon} size=${14} weight=${1.9} />
  </button>`
}

function StepButtons({ previous, next, step }) {
  return html`<div class="steps">
    <${CircleButton} icon="chevronLeft" label=${previous} onClick=${() => step(-1)} />
    <${CircleButton} icon="chevronRight" label=${next} onClick=${() => step(1)} />
  </div>`
}

function RowGroup({ inset = 12, children }) {
  return html`<div class="group rows" style=${`--inset:${inset}px`}>${children}</div>`
}

function SectionHeader({ children }) {
  return html`<div class="section-header">${children}</div>`
}

function Floating({ anchor, align = 'center', arrow = false, class: extra, children }) {
  const ref = useRef()
  const [place, setPlace] = useState(null)
  useLayoutEffect(() => {
    const el = ref.current, box = el.offsetParent
    const w = el.offsetWidth, h = el.offsetHeight, gap = arrow ? 11 : 4
    const below = anchor.bottom + gap + h <= box.clientHeight - 8 || anchor.top - gap - h < 8
    const raw = align === 'start' ? anchor.left : anchor.left + anchor.width / 2 - w / 2
    const left = Math.min(Math.max(raw, 8), box.clientWidth - 8 - w)
    const top = below ? anchor.bottom + gap : anchor.top - gap - h
    setPlace({ left, top: Math.max(8, top), below, arrow: anchor.left + anchor.width / 2 - left })
  }, [])
  const style = place ? `left:${place.left}px;top:${place.top}px;--arrow:${place.arrow}px` : 'visibility:hidden'
  return html`<div ref=${ref} class=${cls('floating', extra, arrow && 'arrow', place && (place.below ? 'below' : 'above'))}
    style=${style}>${children}</div>`
}

function MenuList({ items, close }) {
  const [sub, setSub] = useState(-1)
  const checks = items.some((i) => i.checked !== undefined)
  return html`<div class="menu-list" role="menu">
    ${items.map((item, i) => item.separator
      ? html`<div class="menu-separator" />`
      : html`<div class=${cls('menu-item', item.danger && 'danger', item.items && 'has-sub', sub === i && 'open')} role="menuitem"
          onMouseEnter=${() => setSub(item.items ? i : -1)}
          onClick=${(e) => { e.stopPropagation(); if (item.items) { setSub(i); return } close(); item.action?.() }}>
          ${checks && html`<span class="menu-check">${item.checked && html`<${Icon} name="check" size=${12} weight=${2} />`}</span>`}
          <span class="menu-label">${item.label}</span>
          ${item.items && html`<${Icon} name="chevronRight" size=${10} weight=${2} />`}
          ${item.items && sub === i && html`<${Submenu} items=${item.items} close=${close} />`}
        </div>`)}
  </div>`
}

function Submenu({ items, close }) {
  const ref = useRef()
  const [flip, setFlip] = useState(false)
  useLayoutEffect(() => {
    const panel = ref.current.closest('.scrim').getBoundingClientRect()
    setFlip(ref.current.getBoundingClientRect().right > panel.right - 8)
  }, [])
  return html`<div ref=${ref} class=${cls('menu', 'submenu', flip && 'flip')}><${MenuList} items=${items} close=${close} /></div>`
}

function Dialog({ title, message, field, buttons, close }) {
  const [text, setText] = useState(field?.value ?? '')
  const input = useRef()
  useEffect(() => { input.current?.select() }, [])
  const run = (b) => { close(); b.action?.(text) }
  const primary = buttons.find((b) => b.role !== 'cancel')
  const enter = useEnter(() => primary && run(primary))
  return html`<div class="dialog" role="alertdialog" aria-label=${title} ...${enter}>
    <div class="dialog-title">${title}</div>
    ${message && html`<div class="dialog-message">${message}</div>`}
    ${field && html`<input ref=${input} class="dialog-field" value=${text} placeholder=${field.placeholder}
      onInput=${(e) => setText(e.target.value)} />`}
    <div class=${cls('dialog-buttons', buttons.length > 2 && 'stacked')}>
      ${buttons.map((b) => html`<button class=${cls('dialog-button', b.role)} onClick=${() => run(b)}>${b.label}</button>`)}
    </div>
  </div>`
}

function Overlay({ overlay, close }) {
  const body = overlay.kind === 'dialog'
    ? html`<${Dialog} ...${overlay} close=${close} />`
    : overlay.kind === 'menu'
      ? html`<${Floating} anchor=${overlay.anchor} align="start" class="menu"><${MenuList} items=${overlay.items} close=${close} /><//>`
      : html`<${Floating} anchor=${overlay.anchor} arrow class="popover">${overlay.content(close)}<//>`
  return html`<div class=${cls('scrim', overlay.kind === 'dialog' && 'dim')}
    onMouseDown=${(e) => e.target === e.currentTarget && close()}
    onContextMenu=${(e) => { e.preventDefault(); if (e.target === e.currentTarget) close() }}>${body}</div>`
}

function DaysPicker({ days: initial, onChange, done }) {
  const [days, setDays] = useState(initial)
  const change = (next) => { setDays(next); onChange(next) }
  const [month, setMonth] = useState(c.firstOfMonth(days.at(-1) ?? c.today()))
  const [mode, setMode] = useState(days.length <= 1 ? 'single' : c.dayRuns(days).length === 1 ? 'range' : 'several')
  const [start, setStart] = useState(null)
  const today = c.today()
  const hint = mode === 'single' ? '누르면 바로 닫힙니다.' : mode === 'several' ? '누를 때마다 더하거나 뺍니다.'
    : start === null ? '시작일을 누르세요.' : '끝나는 날을 누르세요.'
  const pick = (d) => {
    if (mode === 'single') { change([d]); done(); return }
    if (mode === 'several') {
      if (!days.includes(d)) change(sorted([...days, d]))
      else if (days.length > 1) change(days.filter((x) => x !== d))
      return
    }
    if (start === null) { change([d]); setStart(d); return }
    change(c.through(start < d ? start : d, start < d ? d : start))
    setStart(null)
  }
  const modeRank = (m) => MODES.findIndex(([v]) => v === m)
  return html`<div class="days-picker">
    <${SlidingTabs} value=${mode} options=${MODES} label="고르는 방식" onChange=${(m) => { setMode(m); setStart(null) }} />
    <div class="picker-head">
      <${Slide} value=${month} clip class="grow">${(m) => html`<div class="picker-month">${c.yearMonthLabel(m)}</div>`}<//>
      <${StepButtons} previous="이전 달" next="다음 달" step=${(n) => setMonth(c.addMonths(month, n))} />
    </div>
    <div class="picker-grid picker-weekdays">${WEEK_HEAD.map((w) => html`<span>${w}</span>`)}</div>
    <${Slide} value=${month} clip class="picker-days">${(m) => html`<div class="picker-grid">
      ${c.monthGrid(m).map((d) => c.monthOf(d) !== c.monthOf(m) ? html`<span />` : html`<button
        class=${cls('picker-day', days.includes(d) && 'on', d === today && 'today')} aria-label=${c.longLabel(d)}
        aria-pressed=${days.includes(d)} onClick=${() => pick(d)}>${c.dateOf(d)}</button>`)}
    </div>`}<//>
    <div class="picker-foot">
      <${Slide} value=${mode} rank=${modeRank} clip class="grow">
        ${() => html`<div class="picker-hint">${hint}</div>`}<//>
      <button class=${cls('prominent', 'small', mode === 'single' && 'gone')} disabled=${mode === 'single'}
        onClick=${done}>완료</button>
    </div>
  </div>`
}

function Chip({ icon, class: extra, children }) {
  return html`<div class=${cls('chip', extra)}><${Icon} name=${icon} size=${13} weight=${1.5} />${children}</div>`
}

function EntryChips({ projectId, setProjectId, requester, setRequester, dates, setDates }) {
  const { data, attempt, openMenu, openPopover } = useContext(Ctx)
  const [newName, setNewName] = useState('')
  const enter = useEnter(() => addProject())
  const projects = c.pickerProjects(data, projectId)
  const selected = projects.find((p) => p.id === projectId) ?? projects[0]
  const addProject = async () => {
    const project = await attempt((d) => c.addProject(d, newName))
    if (project) { setProjectId(project.id); setNewName('') }
  }
  const projectMenu = (e) => openMenu(e.currentTarget, projects.map((p) => ({
    label: p.name, checked: p.id === selected?.id, action: () => setProjectId(p.id),
  })))
  const datePopover = (e) => openPopover(e.currentTarget, (close) => html`<${DaysPicker} days=${dates}
    onChange=${(next) => setDates(next)} done=${close} />`)
  return html`<div class="chips">
    ${projects.length === 0
      ? html`<${Chip} icon="folder" class="grow">
          <input class="bare" placeholder="새 사업 이름" value=${newName} onInput=${(e) => setNewName(e.target.value)} ...${enter} />
          <button class="link" onClick=${addProject}>추가</button>
        <//>`
      : html`<button class="chip-button grow" aria-label="사업" onClick=${projectMenu}>
          <${Chip} icon="folder"><span class="ellipsis">${selected?.name ?? ''}</span><//>
        </button>`}
    <${Chip} icon="person" class="requester">
      <input class="bare" placeholder="시킨 사람" value=${requester} onInput=${(e) => setRequester(e.target.value)} />
    <//>
    <button class="chip-button" aria-label="날짜" onClick=${datePopover}>
      <${Chip} icon="calendar"><span>${c.datesLabel(dates)}</span><//>
    </button>
  </div>`
}

function EntryForm({ draft, setDraft }) {
  const { data, attempt, error, setError, keys } = useContext(Ctx)
  const projects = c.pickerProjects(data, draft.projectId)
  const project = projects.find((p) => p.id === draft.projectId) ?? projects[0]
  const set = (patch) => setDraft((d) => ({ ...d, ...patch }))
  const save = async () => {
    if (!project) { setError('사업을 먼저 추가하세요'); return }
    const ok = await attempt((d) => c.addEntry(d, {
      projectId: project.id, title: draft.title, body: draft.body, requester: draft.requester, dates: draft.dates,
    }))
    if (ok) set({ title: '', body: '', requester: '' })
  }
  keys.formSave = save
  const enter = useEnter(() => keys.formSave())
  return html`<div class="form">
    <div class="title-field">
      <input id="title" class="bare" aria-label="제목" placeholder="방금 무엇을 했나요?" value=${draft.title}
        onInput=${(e) => set({ title: e.target.value })} ...${enter} />
      <button class="prominent round" aria-label="저장" onClick=${save}><${Icon} name="plus" size=${11} weight=${2.6} /></button>
    </div>
    <textarea class="body-field" aria-label="내용" placeholder="내용 (선택)" value=${draft.body}
      onInput=${(e) => set({ body: e.target.value })} />
    ${error && html`<div class="error">${error}</div>`}
    <${EntryChips} projectId=${draft.projectId} setProjectId=${(id) => set({ projectId: id })}
      requester=${draft.requester} setRequester=${(r) => set({ requester: r })}
      dates=${draft.dates} setDates=${(dates) => set({ dates })} />
  </div>`
}

function EntryRow({ entry, lead = 'none', pinnable = false }) {
  const { data, attempt, openMemo, openMenu } = useContext(Ctx)
  const first = c.bodyLines(entry.body)[0]
  const menu = (e) => {
    e.preventDefault()
    openMenu({ x: e.clientX, y: e.clientY }, [
      ...(pinnable ? [{ label: entry.pinned ? '고정 해제' : '상단 고정', action: () => attempt((d) => c.setPinned(d, !entry.pinned, entry.id)) }] : []),
      { label: '삭제', danger: true, action: () => attempt((d) => c.deleteEntry(d, entry.id)) },
    ])
  }
  return html`<button class="row entry" onClick=${() => openMemo(entry)} onContextMenu=${menu}>
    ${lead === 'project' && html`<span class="dot" style=${`background:${projectColor(entry.projectId, data.projects)}`} />`}
    ${lead === 'weekday' && html`<span class="lead-days">${c.compactDaysLabel(entry.dates)}</span>`}
    <span class="entry-text">
      <span class="entry-title">${entry.title}</span>
      ${entry.dates.length > 1 && lead !== 'weekday' && html`<span class="caption">${c.datesLabel(entry.dates)}</span>`}
      ${first && html`<span class="entry-sub">${first}</span>`}
    </span>
    ${entry.requester && html`<span class="requester-label">${entry.requester}</span>`}
  </button>`
}

function statusItems(project, attempt) {
  return c.STATUSES.map((s) => ({
    label: c.STATUS_LABEL[s], checked: project.status === s, action: () => attempt((d) => c.setStatus(d, s, project.id)),
  }))
}

function DayGroups({ entries, lead, pinnable = false }) {
  return c.groupedByDay(entries).map((g) => html`<section key=${g.day}>
    <${SectionHeader}>${c.longLabel(g.day)}<//>
    <${RowGroup}>${g.entries.map((e) => html`<${EntryRow} key=${e.id} entry=${e} lead=${lead} pinnable=${pinnable} />`)}<//>
  </section>`)
}

function FolderList({ setDraft, doneExpanded, setDoneExpanded, search, setSearch }) {
  const { data, attempt, openMenu, openDialog } = useContext(Ctx)
  const [folder, setFolder] = useState(null)
  const [dragging, setDragging] = useState(null)
  const [dropTarget, setDropTarget] = useState(null)
  const [newName, setNewName] = useState('')
  const enter = useEnter(() => addProject())
  const addProject = async () => { if (await attempt((d) => c.addProject(d, newName))) setNewName('') }

  if (folder !== null) {
    const projectId = folder === 'all' ? null : folder
    const project = data.projects.find((p) => p.id === projectId)
    const entries = c.entriesInProject(data, projectId)
    const pinned = projectId === null ? [] : entries.filter((e) => e.pinned)
    return html`<div class="folder" key="folder">
      <button class="back" onClick=${() => setFolder(null)}><${Icon} name="chevronLeft" size=${13} weight=${2.2} />사업</button>
      <div class="folder-head">
        <div class="folder-title-line">
          <span class="title2">${projectId === null ? '전체' : project?.name ?? ''}</span>
          ${project && html`<button class="status-menu" aria-label="상태" onClick=${(e) => openMenu(e.currentTarget, statusItems(project, attempt))}>
            ${c.STATUS_LABEL[project.status]}<${Icon} name="chevronUpDown" size=${9} weight=${2.2} />
          </button>`}
        </div>
        <div class="callout secondary">기록 ${entries.length}개</div>
      </div>
      ${entries.length === 0 && html`<div class="empty">위 입력칸에 첫 기록을 남겨보세요.</div>`}
      ${pinned.length > 0 && html`<section key="pinned">
        <${SectionHeader}>고정됨<//>
        <${RowGroup}>${pinned.map((e) => html`<${EntryRow} key=${e.id} entry=${e} pinnable />`)}<//>
      </section>`}
      <${DayGroups} entries=${projectId === null ? entries : entries.filter((e) => !e.pinned)}
        lead=${projectId === null ? 'project' : 'none'} pinnable=${projectId !== null} />
    </div>`
  }

  const projectMenu = (project) => (e) => {
    e.preventDefault()
    const remove = () => {
      const count = c.entryCount(data, project.id)
      if (count === 0) { attempt((d) => c.deleteProject(d, project.id)); return }
      openDialog({
        title: `‘${project.name}’ 사업을 삭제할까요?`, message: `기록 ${count}개도 함께 삭제됩니다`,
        buttons: [{ label: '취소', role: 'cancel' }, { label: '삭제', role: 'destructive', action: () => attempt((d) => c.deleteProject(d, project.id)) }],
      })
    }
    openMenu({ x: e.clientX, y: e.clientY }, [
      { label: '이름 변경', action: () => openDialog({
        title: '이름 변경', field: { value: project.name, placeholder: '사업 이름' },
        buttons: [{ label: '취소', role: 'cancel' }, { label: '변경', role: 'default', action: (name) => attempt((d) => c.renameProject(d, project.id, name)) }],
      }) },
      { label: '상태', items: statusItems(project, attempt) },
      { label: '삭제', danger: true, action: remove },
    ])
  }

  const endDrag = () => { setDragging(null); setDropTarget(null) }
  const dragProps = (project) => ({
    draggable: true,
    onDragStart: (e) => { e.dataTransfer.setData('text/plain', project.id); e.dataTransfer.effectAllowed = 'move'; setTimeout(() => setDragging(project)) },
    onDragEnd: endDrag,
  })
  const dropProps = (status) => {
    if (!dragging || dragging.status === status) return {}
    return {
      onDragOver: (e) => { e.preventDefault(); e.dataTransfer.dropEffect = 'move'; setDropTarget(status) },
      onDragLeave: (e) => { if (!e.currentTarget.contains(e.relatedTarget)) setDropTarget((t) => (t === status ? null : t)) },
      onDrop: (e) => { e.preventDefault(); const id = dragging.id; endDrag(); attempt((d) => c.setStatus(d, status, id)) },
    }
  }

  const row = (title, icon, color, count, open, onContextMenu, project) => html`<button class="row folder-row"
    onClick=${() => { setFolder(open); if (open !== 'all') setDraft((d) => ({ ...d, projectId: open })) }}
    onContextMenu=${onContextMenu} ...${project ? dragProps(project) : {}}>
    <span class="tile" style=${`background:${color}`}><${Icon} name=${icon} size=${12} weight=${1.9} /></span>
    <span class="grow ellipsis">${title}</span>
    <span class="count">${count}</span>
    <span class="tertiary"><${Icon} name="chevronRight" size=${11} weight=${2.2} /></span>
  </button>`

  const searchField = html`<label class="search-field" key="search-field">
    <${Icon} name="search" size=${13} weight=${1.8} />
    <input class="bare" aria-label="검색" placeholder="검색" value=${search} onInput=${(e) => setSearch(e.target.value)} />
    ${search && html`<button class="clear" aria-label="검색어 지우기" onClick=${() => setSearch('')}><${Icon} name="clear" size=${14} /></button>`}
  </label>`

  const results = search.trim() ? c.search(data, search) : null

  return html`<div class="folders" key="folders">
    ${searchField}
    ${results ? html`<div key="results">
      <div class="callout secondary result-count">기록 ${results.length}개</div>
      ${results.length === 0 && html`<div class="empty">찾는 기록이 없습니다.</div>`}
      <${DayGroups} entries=${results} lead="project" />
    </div>` : html`<div key="list">
    <${RowGroup} inset=${44}>${row('전체', 'tray', '#8e8e93', data.entries.length, 'all')}<//>
    ${c.STATUSES.map((status) => {
      const projects = data.projects.filter((p) => p.status === status)
      if (!projects.length && !dragging) return null
      const label = html`${c.STATUS_LABEL[status]}<span class="count tertiary">${projects.length}</span>`
      return html`<section key=${status} class=${cls('status-section', dropTarget === status && 'drop-target')} ...${dropProps(status)}>
        ${status === 'done'
          ? html`<button class="section-header toggle" aria-expanded=${doneExpanded} onClick=${() => setDoneExpanded(!doneExpanded)}>
              ${label}<span class="grow" /><span class=${cls('disclosure', doneExpanded && 'open')}><${Icon} name="chevronRight" size=${11} weight=${2.2} /></span>
            </button>`
          : html`<${SectionHeader}>${label}<//>`}
        ${!projects.length ? html`<div class="group drop-empty">여기로 옮기기</div>`
          : (status !== 'done' || doneExpanded) && html`<${RowGroup} inset=${44}>
          ${projects.map((p) => row(p.name, 'folder', projectColor(p.id, data.projects), c.entryCount(data, p.id), p.id, projectMenu(p), p))}
        <//>`}
      </section>`
    })}
    <div class="new-project">
      <${RowGroup}>
        <label class="row">
          <span class="plus-icon"><${Icon} name="plus" size=${13} weight=${2.2} /></span>
          <input class="bare blue-placeholder" placeholder="새 사업" value=${newName} onInput=${(e) => setNewName(e.target.value)} ...${enter} />
        </label>
      <//>
    </div>
    </div>`}
  </div>`
}

function CalendarView() {
  const { data } = useContext(Ctx)
  const today = c.today()
  const [month, setMonth] = useState(c.firstOfMonth(today))
  const [selected, setSelected] = useState(today)
  const byDay = new Map()
  for (const e of data.entries) for (const d of e.dates) byDay.set(d, [...(byDay.get(d) ?? []), e])

  return html`<div class="calendar">
    <div class="view-head">
      <${Slide} value=${month} clip class="grow">${(m) => html`<div class="title2">${c.yearMonthLabel(m)}</div>`}<//>
      <${StepButtons} previous="이전 달" next="다음 달" step=${(n) => setMonth(c.addMonths(month, n))} />
    </div>
    <${Slide} value=${month}>${(shown) => html`<div>
      <${MonthGrid} month=${shown} byDay=${byDay} today=${today} selected=${selected} select=${setSelected} />
      <${Slide} value=${selected}>${(d) => {
        const list = c.entriesOn(data, d)
        return html`<div>
          <${SectionHeader}>${c.longLabel(d)}<//>
          ${list.length === 0
            ? html`<div class="empty">이날은 기록이 없습니다.</div>`
            : html`<${RowGroup}>${list.map((e) => html`<${EntryRow} key=${e.id} entry=${e} lead="project" />`)}<//>`}
        </div>`
      }}<//>
    </div>`}<//>
  </div>`
}

function MonthGrid({ month, byDay, today, selected, select }) {
  const { data } = useContext(Ctx)
  const grid = useRef()
  const [mark, setMark] = useState(null)
  useLayoutEffect(() => {
    const el = grid.current.querySelector('.cal-day.selected .cal-num')
    if (!el) { setMark(null); return }
    const a = grid.current.getBoundingClientRect(), b = el.getBoundingClientRect()
    setMark({ x: b.left - a.left, y: b.top - a.top })
  }, [selected, month])
  return html`<div class="group cal-grid" ref=${grid}>
    ${mark && html`<span class="cal-mark" style=${`transform:translate(${mark.x}px,${mark.y}px)`} />`}
    ${WEEK_HEAD.map((w) => html`<span class="cal-weekday">${w}</span>`)}
    ${c.monthGrid(month).map((d) => {
      if (c.monthOf(d) !== c.monthOf(month)) return html`<span class="cal-blank" />`
      const list = byDay.get(d) ?? []
      return html`<button class=${cls('cal-day', d === selected && 'selected', d === today && 'today')}
        aria-label=${`${c.monthDayLabel(d)} 기록 ${list.length}개`} aria-pressed=${d === selected} onClick=${() => select(d)}>
        <span class="cal-num">${c.dateOf(d)}</span>
        <span class="cal-dots">${list.slice(0, 3).map((e) => html`<span style=${`background:${projectColor(e.projectId, data.projects)}`} />`)}</span>
      </button>`
    })}
  </div>`
}

function WeekView() {
  const { data } = useContext(Ctx)
  const [start, setStart] = useState(c.weekStart(c.today()))
  const [copied, setCopied] = useState(false)
  useEffect(() => {
    if (!copied) return
    const t = setTimeout(() => setCopied(false), 1500)
    return () => clearTimeout(t)
  }, [copied])
  return html`<div class="week">
    <div class="view-head">
      <${Slide} value=${start} clip class="grow">${(w) => html`<div>
        <div class="title2">${c.weekRangeLabel(w)}</div>
        <div class="callout secondary">${w === c.weekStart(c.today()) ? '이번 주' : '월요일부터 일요일까지'}</div>
      </div>`}<//>
      <${StepButtons} previous="이전 주" next="다음 주" step=${(n) => setStart(c.addDays(start, 7 * n))} />
    </div>
    <${Slide} value=${start}>${(w) => {
      const groups = c.weekGroups(w, data.projects, data.entries)
      return html`<div>
        ${groups.map((g) => html`<section key=${g.project.id}>
          <${SectionHeader}>
            <span class="dot" style=${`background:${projectColor(g.project.id, data.projects)}`} />
            <span class="ellipsis">${g.project.name}</span><span class="grow" /><span class="regular">${g.entries.length}건</span>
          <//>
          <${RowGroup}>${g.entries.map((e) => html`<${EntryRow} key=${e.id} entry=${e} lead="weekday" />`)}<//>
        </section>`)}
        ${groups.length === 0
          ? html`<div class="empty">이 주에는 기록이 없습니다.</div>`
          : html`<button class="prominent wide" onClick=${() => { api.copy(c.weekSummaryText(groups)); setCopied(true) }}>
              <${Icon} name="copy" size=${15} weight=${1.7} />${copied ? '복사됨' : '사업별 정리 복사'}
            </button>`}
      </div>`
    }}<//>
  </div>`
}

function MemoPage({ entry, leaving, close }) {
  const { data, attempt, error, openDialog, keys } = useContext(Ctx)
  const [title, setTitle] = useState(entry.title)
  const [body, setBody] = useState(entry.body)
  const [projectId, setProjectId] = useState(entry.projectId)
  const [requester, setRequester] = useState(entry.requester ?? '')
  const [dates, setDates] = useState(entry.dates)
  const [pinned, setPinned] = useState(entry.pinned)
  const bodyRef = useRef()
  useEffect(() => {
    const el = bodyRef.current
    el.focus()
    el.setSelectionRange(el.value.length, el.value.length)
  }, [])
  const changed = title !== entry.title || body !== entry.body || projectId !== entry.projectId
    || (requester || null) !== entry.requester || !sameDays(sorted(dates), entry.dates)
  const save = async () => {
    if (await attempt((d) => c.updateEntry(d, { ...entry, pinned, title, body, projectId, requester, dates: sorted(dates) }))) close()
  }
  const back = () => {
    if (!changed) { close(); return }
    openDialog({
      title: '변경 사항을 저장할까요?',
      buttons: [{ label: '저장', role: 'default', action: save }, { label: '버리기', role: 'destructive', action: close }, { label: '취소', role: 'cancel' }],
    })
  }
  const togglePin = async () => { if (await attempt((d) => c.setPinned(d, !pinned, entry.id))) setPinned(!pinned) }
  const remove = () => openDialog({
    title: '이 기록을 삭제할까요?',
    buttons: [{ label: '취소', role: 'cancel' }, { label: '삭제', role: 'destructive', action: async () => { if (await attempt((d) => c.deleteEntry(d, entry.id))) close() } }],
  })
  if (!leaving) Object.assign(keys, { memoSave: save, memoBack: back })
  useEffect(() => () => { delete keys.memoSave; delete keys.memoBack }, [])

  return html`<div class=${cls('memo', leaving ? 'leaving' : 'entering')}>
    <div class="memo-top">
      <button class="back" onClick=${back}><${Icon} name="chevronLeft" size=${13} weight=${2.2} />뒤로</button>
      <button class="pin-toggle" onClick=${togglePin}>${pinned ? '고정 해제' : '상단 고정'}</button>
    </div>
    <input class="bare memo-title" aria-label="제목" placeholder="제목" value=${title} onInput=${(e) => setTitle(e.target.value)} />
    <textarea ref=${bodyRef} class="memo-body" aria-label="내용" placeholder="내용" value=${body} onInput=${(e) => setBody(e.target.value)} />
    <${EntryChips} projectId=${projectId} setProjectId=${setProjectId} requester=${requester} setRequester=${setRequester}
      dates=${dates} setDates=${setDates} />
    ${error && html`<div class="error">${error}</div>`}
    <div class="memo-actions">
      <button class="plain-button danger-text" onClick=${remove}>삭제</button>
      <span class="grow" />
      <button class="prominent large" onClick=${save}>저장</button>
    </div>
  </div>`
}

function ResizeHandle({ side }) {
  const start = (e) => {
    const el = e.currentTarget, x0 = e.screenX, w0 = window.innerWidth
    el.setPointerCapture(e.pointerId)
    const move = (m) => api.resize(w0 + (side === 'right' ? x0 - m.screenX : m.screenX - x0))
    const end = () => { el.removeEventListener('pointermove', move); el.removeEventListener('pointerup', end); api.resized() }
    el.addEventListener('pointermove', move)
    el.addEventListener('pointerup', end)
  }
  return html`<div class=${cls('resize-handle', side)} onPointerDown=${start} />`
}

function App({ initial }) {
  const [data, setData] = useState(initial)
  const latest = useRef(initial)
  const [error, setError] = useState(null)
  const [draft, setDraft] = useState({ title: '', body: '', projectId: null, requester: '', dates: [c.today()] })
  const [tab, setTab] = useState('list')
  const [memo, setMemo] = useState(null)
  const [pinned, setPinned] = useState(false)
  const [doneExpanded, setDoneExpanded] = useState(false)
  const [search, setSearch] = useState('')
  const [reveal, setReveal] = useState({ count: 0, side: 'right', open: false })
  const [overlay, setOverlay] = useState(null)
  const panel = useRef()
  const keys = useRef({}).current

  const attempt = async (change) => {
    try {
      const result = change(latest.current)
      const next = Array.isArray(result) ? result[0] : result
      const failure = await api.save(c.encodeFile(next))
      if (failure) throw new c.WorklogError('saveFailed', failure)
      latest.current = next
      setData(next)
      setError(null)
      return Array.isArray(result) ? result[1] : true
    } catch (e) {
      setError(messageFor(e))
      return null
    }
  }
  const anchorOf = (target) => target instanceof Element ? rectIn(panel.current, target)
    : (() => { const a = panel.current.getBoundingClientRect(), x = target.x - a.left, y = target.y - a.top; return { left: x, right: x, top: y, bottom: y, width: 0 } })()
  const close = () => setOverlay(null)
  const ctx = {
    data, attempt, error, setError, keys,
    openMemo: (entry) => { setError(null); setMemo({ entry, leaving: false }) },
    openMenu: (target, items) => setOverlay({ kind: 'menu', anchor: anchorOf(target), items }),
    openPopover: (target, content) => setOverlay({ kind: 'popover', anchor: anchorOf(target), content }),
    openDialog: (spec) => setOverlay({ kind: 'dialog', ...spec }),
  }
  const closeMemo = () => { setError(null); setMemo((m) => m && { ...m, leaving: true }) }

  useEffect(() => {
    api.onReveal((side) => {
      setDraft((d) => ({ ...d, dates: [c.today()] }))
      setOverlay(null)
      setReveal((r) => ({ count: r.count + 1, side, open: true }))
      if (!document.querySelector('.memo')) document.getElementById('title')?.focus()
    })
    api.onConceal(() => setReveal((r) => ({ ...r, open: false })))
    const focus = () => document.body.classList.remove('inactive')
    const blur = () => document.body.classList.add('inactive')
    window.addEventListener('focus', focus)
    window.addEventListener('blur', blur)
    if (!document.hasFocus()) blur()
  }, [])

  useEffect(() => { api.setPinned(pinned) }, [pinned])

  useEffect(() => {
    const report = () => {
      const el = document.activeElement
      const editing = !!el && ['INPUT', 'TEXTAREA'].includes(el.tagName) && el.value !== ''
      api.setBusy(editing || overlay !== null)
    }
    report()
    for (const type of ['focusin', 'focusout', 'input']) document.addEventListener(type, report)
    return () => { for (const type of ['focusin', 'focusout', 'input']) document.removeEventListener(type, report) }
  }, [overlay])

  useEffect(() => {
    const onKey = (e) => {
      if (e.isComposing) return
      if (e.key === 'Escape') {
        e.preventDefault()
        if (overlay) close()
        else if (memo && !memo.leaving) keys.memoBack?.()
        else api.hide()
      } else if (e.key === 'Enter' && (e.ctrlKey || e.metaKey) && !overlay) {
        e.preventDefault()
        if (memo && !memo.leaving) keys.memoSave?.()
        else keys.formSave?.()
      }
    }
    document.addEventListener('keydown', onKey)
    return () => document.removeEventListener('keydown', onKey)
  }, [overlay, memo])

  const tabRank = (t) => TABS.findIndex(([v]) => v === t)
  const memoOpen = memo && !memo.leaving

  return html`<${Ctx.Provider} value=${ctx}>
    <div ref=${panel} class=${cls('panel', reveal.side, reveal.open && 'shown', pinned && 'pinned')}>
      <header class="head">
        <${CircleButton} icon=${pinned ? 'pinFill' : 'pin'} label="패널 고정" on=${pinned} onClick=${() => setPinned(!pinned)} />
        <h1>업무관리</h1>
      </header>
      <div class="stage">
        <div class=${cls('main', memoOpen && 'away')} inert=${memoOpen}>
          <${EntryForm} draft=${draft} setDraft=${setDraft} />
          <div class="tab-bar"><${SlidingTabs} value=${tab} options=${TABS} label="보기" onChange=${setTab} /></div>
          <div class="scroll">
            <${Slide} value=${tab} rank=${tabRank}>${(t) => html`<div class="view">
              ${t === 'list' && html`<${FolderList} setDraft=${setDraft} doneExpanded=${doneExpanded} setDoneExpanded=${setDoneExpanded} search=${search} setSearch=${setSearch} />`}
              ${t === 'calendar' && html`<${CalendarView} key=${reveal.count} />`}
              ${t === 'week' && html`<${WeekView} key=${reveal.count} />`}
            </div>`}<//>
          </div>
        </div>
        ${memo && html`<div class="memo-layer" onAnimationEnd=${(e) => { if (memo.leaving && e.target.classList.contains('memo')) setMemo(null) }}>
          <${MemoPage} key=${memo.entry.id} entry=${memo.entry} leaving=${memo.leaving} close=${closeMemo} />
        </div>`}
      </div>
      ${overlay && html`<${Overlay} overlay=${overlay} close=${close} />`}
      ${pinned && html`<${ResizeHandle} side=${reveal.side} />`}
    </div>
  <//>`
}

render(html`<${App} initial=${await api.load()} />`, document.body)
