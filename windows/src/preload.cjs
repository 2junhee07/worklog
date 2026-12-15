const { contextBridge, ipcRenderer } = require('electron')

const handlers = {}
let missedReveal = null
ipcRenderer.on('reveal', (_, side) => { if (handlers.reveal) handlers.reveal(side); else missedReveal = side })
ipcRenderer.on('conceal', () => { if (handlers.conceal) handlers.conceal(); else missedReveal = null })

contextBridge.exposeInMainWorld('api', {
  load: () => ipcRenderer.invoke('load'),
  save: (json) => ipcRenderer.invoke('save', json),
  hide: () => ipcRenderer.send('hide'),
  setBusy: (value) => ipcRenderer.send('busy', value),
  setPinned: (value) => ipcRenderer.send('pin', value),
  copy: (text) => ipcRenderer.send('copy', text),
  resize: (width) => ipcRenderer.send('resize', width),
  resized: () => ipcRenderer.send('resized'),
  onReveal: (fn) => {
    handlers.reveal = fn
    if (missedReveal) { fn(missedReveal); missedReveal = null }
  },
  onConceal: (fn) => { handlers.conceal = fn },
})
