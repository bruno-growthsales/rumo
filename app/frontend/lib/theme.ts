// Tema claro, escuro ou do sistema, guardado no navegador.
export type Theme = 'light' | 'dark' | 'system'
const KEY = 'rumo:theme'

export const getTheme = (): Theme => (localStorage.getItem(KEY) as Theme) || 'system'

export function applyTheme(theme: Theme = getTheme()) {
  const dark = theme === 'dark' || (theme === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches)
  document.documentElement.classList.toggle('dark', dark)
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', dark ? '#111316' : '#F4F4F1')
}

export function setTheme(theme: Theme) {
  localStorage.setItem(KEY, theme)
  applyTheme(theme)
}

export function watchSystemTheme() {
  window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => getTheme() === 'system' && applyTheme())
}
