import { html } from './html.js'

const paths = {
  chevronLeft: html`<path d="M10 2.5 4.5 8l5.5 5.5" />`,
  chevronRight: html`<path d="m6 2.5 5.5 5.5L6 13.5" />`,
  chevronUpDown: html`<path d="m4.5 6 3.5-3.5L11.5 6M4.5 10l3.5 3.5 3.5-3.5" />`,
  plus: html`<path d="M8 2.5v11M2.5 8h11" />`,
  check: html`<path d="m2.8 8.6 3.4 3.4 7-7.6" />`,
  folder: html`<path d="M1.8 4.3c0-.8.6-1.5 1.5-1.5h3l1.5 1.7h4.9c.8 0 1.5.7 1.5 1.5v5.8c0 .8-.7 1.5-1.5 1.5H3.3c-.9 0-1.5-.7-1.5-1.5z" />`,
  person: html`<circle cx="8" cy="5.2" r="2.7" /><path d="M2.8 13.8c.5-2.7 2.6-4 5.2-4s4.7 1.3 5.2 4" />`,
  calendar: html`<rect x="1.8" y="2.8" width="12.4" height="11.2" rx="2.2" /><path d="M1.8 6.4h12.4M5 1.6v2.4M11 1.6v2.4" />`,
  tray: html`<path d="M1.8 9.2V12c0 .9.7 1.6 1.6 1.6h9.2c.9 0 1.6-.7 1.6-1.6V9.2L12.1 3.4c-.2-.5-.7-.8-1.2-.8H5.1c-.5 0-1 .3-1.2.8zM1.8 9.2h3.6l1.2 1.7h2.8l1.2-1.7h3.6" />`,
  pin: html`<path d="M5.2 1.8h5.6M6.2 1.8v4.3L3.9 9.2h8.2L9.8 6.1V1.8M8 9.2v5" />`,
  pinFill: html`<path d="M5.2 1.8h5.6M6.2 1.8v4.3L3.9 9.2h8.2L9.8 6.1V1.8z" fill="currentColor" /><path d="M8 9.2v5" />`,
  search: html`<circle cx="7" cy="7" r="4.7" /><path d="m10.5 10.5 3.6 3.6" />`,
  clear: html`<mask id="clear-x"><rect width="16" height="16" fill="#fff" /><path d="m5.6 5.6 4.8 4.8m0-4.8-4.8 4.8" stroke="#000" /></mask><circle cx="8" cy="8" r="6.8" fill="currentColor" stroke="none" mask="url(#clear-x)" />`,
  copy: html`<rect x="5.2" y="5.2" width="8.6" height="9" rx="1.8" /><path d="M10.6 3.4v-.2c0-.8-.6-1.4-1.4-1.4H3.6c-.8 0-1.4.6-1.4 1.4v6.4c0 .8.6 1.4 1.4 1.4h.2" />`,
}

export const Icon = ({ name, size = 14, weight = 1.6 }) => html`
  <svg class="icon" width=${size} height=${size} viewBox="0 0 16 16" fill="none" stroke="currentColor"
    stroke-width=${weight} stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths[name]}</svg>`
