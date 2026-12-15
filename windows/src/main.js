import { app, BrowserWindow, Tray, Menu, screen, ipcMain, dialog, shell, clipboard, nativeImage } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { edgeSide, contains, EdgeTrigger, AutoHide } from './edge.js'
import { loadData, saveData } from './storage.js'

const here = path.dirname(fileURLToPath(import.meta.url))
const appData = app.getPath('appData')
const dataDir = path.join(appData, app.isPackaged ? '업무관리' : '업무관리-dev')
const dataFile = path.join(dataDir, 'data.json')
app.setPath('userData', path.join(appData, app.isPackaged ? 'WorklogPanel' : 'WorklogPanel-dev'))
const settingsFile = path.join(app.getPath('userData'), 'settings.json')
const loginArgs = ['--hidden']

const clampWidth = (w) => Math.min(Math.max(Math.round(w) || 360, 320), 800)
let settings = {}
try { settings = JSON.parse(fs.readFileSync(settingsFile, 'utf8')) } catch {}
const saveSettings = () => {
  fs.mkdirSync(path.dirname(settingsFile), { recursive: true })
  fs.writeFileSync(settingsFile, JSON.stringify(settings))
}

let buttonsDown = () => false
if (process.platform === 'win32') {
  try {
    const { default: koffi } = await import('koffi')
    const keyState = koffi.load('user32.dll').func('short __stdcall GetAsyncKeyState(int vKey)')
    buttonsDown = () => [0x01, 0x02, 0x04].some((vk) => keyState(vk) & 0x8000)
  } catch {}
}

let win, tray, loaded
let width = clampWidth(settings.width)
let shown = false, pinned = false, busy = false, menuOpen = false, awaitingEntry = false, side = 'right'
const trigger = new EdgeTrigger(), autoHide = new AutoHide()

function edgeFrame(display) {
  const a = display.workArea
  return { x: side === 'left' ? a.x : a.x + a.width - width, y: a.y + 20, width, height: a.height - 40 }
}

function show(edge, display) {
  awaitingEntry = false
  if (shown) { win.moveTop(); return }
  shown = true
  side = edge
  autoHide.reset()
  win.setBounds(edgeFrame(display))
  win.webContents.send('reveal', edge)
  win.showInactive()
}

function hide() {
  if (!shown || pinned) return
  shown = false
  win.webContents.send('conceal')
  setTimeout(() => { if (!shown) win.hide() }, 220)
}

function open() {
  show('right', screen.getDisplayNearestPoint(screen.getCursorScreenPoint()))
  awaitingEntry = true
}

function tick() {
  const p = screen.getCursorScreenPoint()
  const now = performance.now() / 1000
  if (!shown) {
    const displays = screen.getAllDisplays()
    const edge = trigger.update(p, displays.map((d) => d.bounds), buttonsDown(), now)
    const display = edge && displays.find((d) => edgeSide(p, [d.bounds]) === edge)
    if (display) show(edge, display)
  } else if (!pinned) {
    const inside = contains(win.getBounds(), p)
    if (inside) awaitingEntry = false
    if (!awaitingEntry && autoHide.update(inside, menuOpen || (busy && win.isFocused()), now)) hide()
  }
}

function createWindow() {
  win = new BrowserWindow({
    show: false, frame: false, transparent: true, backgroundColor: '#00000000', hasShadow: false,
    resizable: false, movable: false, minimizable: false, maximizable: false, fullscreenable: false,
    skipTaskbar: true, alwaysOnTop: true, title: '업무관리',
    webPreferences: { preload: path.join(here, 'preload.cjs'), backgroundThrottling: false, spellcheck: false },
  })
  win.setBounds(edgeFrame(screen.getPrimaryDisplay()))
  win.webContents.on('will-navigate', (e) => e.preventDefault())
  win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }))
  win.on('blur', hide)
  win.webContents.on('context-menu', (_, params) => {
    if (!params.isEditable) return
    menuOpen = true
    Menu.buildFromTemplate([
      { role: 'cut', label: '잘라내기' }, { role: 'copy', label: '복사' }, { role: 'paste', label: '붙여넣기' },
      { type: 'separator' }, { role: 'selectAll', label: '모두 선택' },
    ]).popup({ window: win, callback: () => { menuOpen = false } })
  })
  win.loadFile(path.join(here, 'renderer', 'index.html'))
}

function loginItem() {
  return app.getLoginItemSettings({ args: loginArgs }).openAtLogin
}

function createTray() {
  tray = new Tray(nativeImage.createFromPath(path.join(here, 'tray.png')))
  tray.setToolTip('업무관리')
  const menu = () => Menu.buildFromTemplate([
    { label: '패널 열기', click: open },
    { label: '데이터 폴더 열기', click: () => shell.openPath(dataDir) },
    {
      label: '로그인 시 자동 실행', type: 'checkbox', checked: loginItem(),
      click: (item) => app.setLoginItemSettings({ openAtLogin: item.checked, args: loginArgs }),
    },
    { type: 'separator' },
    { label: '종료', click: () => app.quit() },
  ])
  if (process.platform === 'win32') {
    tray.on('click', open)
    tray.on('right-click', () => tray.popUpContextMenu(menu()))
  } else {
    tray.on('click', () => tray.popUpContextMenu(menu()))
  }
}

ipcMain.handle('load', () => loaded.data)
ipcMain.handle('save', (_, json) => {
  if (loaded.readOnly) return `데이터 파일을 읽을 수 없어 저장을 막았습니다: ${dataFile}`
  try { saveData(dataFile, json); return null } catch (e) { return e.message }
})
ipcMain.on('hide', hide)
ipcMain.on('busy', (_, value) => { busy = value })
ipcMain.on('pin', (_, value) => { pinned = value; if (!value) autoHide.reset() })
ipcMain.on('copy', (_, text) => clipboard.writeText(text))
ipcMain.on('resize', (_, w) => {
  width = clampWidth(w)
  win.setBounds(edgeFrame(screen.getDisplayMatching(win.getBounds())))
})
ipcMain.on('resized', () => { settings.width = width; saveSettings() })

if (!app.requestSingleInstanceLock()) {
  app.quit()
} else {
  app.on('second-instance', () => open())
  app.on('window-all-closed', () => {})
  app.whenReady().then(() => {
    app.dock?.hide()
    fs.mkdirSync(dataDir, { recursive: true })
    loaded = loadData(dataFile)
    createWindow()
    createTray()
    if (app.isPackaged && !settings.didOfferLoginItem) {
      app.setLoginItemSettings({ openAtLogin: true, args: loginArgs })
      settings.didOfferLoginItem = true
      saveSettings()
    }
    if (loaded.recovered) dialog.showMessageBoxSync({ message: `데이터 파일을 읽을 수 없어 따로 보관했습니다: ${loaded.recovered}` })
    else if (loaded.readOnly) dialog.showMessageBoxSync({ message: `데이터 파일을 읽을 수 없어 저장을 막았습니다: ${dataFile}` })
    setInterval(tick, 50)
    if (!process.argv.includes('--hidden')) win.webContents.once('did-finish-load', open)
  })
}
