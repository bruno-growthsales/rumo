import { useEffect } from 'react'

// Um atalho: as teclas, o texto já traduzido e o que faz. Sem run, só aparece na lista
// (a tecla é tratada por outro componente, como o ⌘K da busca). panel: também vale com o
// foco no painel do card (que é um diálogo), como o j/k para o card anterior e o próximo.
export type Shortcut = { keys: string[]; label: string; run?: () => void; panel?: boolean }
export type ShortcutGroup = { title: string; items: Shortcut[] }

// Marca do painel do card: o diálogo onde valem os atalhos com panel.
export const PANEL_ATTR = 'data-card-panel'

// Teclas soltas só valem fora de campos de texto e de diálogos abertos; as do painel, também
// dentro dele (mas não num diálogo aberto por cima, nem num campo de texto do painel).
// O alvo pode ser o próprio document (sem closest).
const ignored = (e: KeyboardEvent, s: Shortcut) => {
  const el = e.target instanceof Element ? e.target : null
  // Menus e listas abertos usam as letras para achar o item.
  if (e.metaKey || e.ctrlKey || e.altKey || el?.closest('input, textarea, select, [contenteditable], [role=menu], [role=listbox]')) return true
  const dialog = el?.closest('[role=dialog]')
  return !!dialog && !(s.panel && dialog.hasAttribute(PANEL_ATTR))
}

// Um só ouvinte para todos os grupos: a lista de atalhos e o mapa de teclas vêm da mesma fonte.
export function useShortcuts(groups: ShortcutGroup[]) {
  useEffect(() => {
    const down = (e: KeyboardEvent) => {
      const hit = groups.flatMap((g) => g.items).find((s) => s.run && s.keys.includes(e.key) && !ignored(e, s))
      if (!hit) return
      e.preventDefault()
      hit.run!()
    }
    document.addEventListener('keydown', down)
    return () => document.removeEventListener('keydown', down)
  }, [groups])
}

export const modKey = () => (typeof navigator !== 'undefined' && /Mac|iPhone|iPad/.test(navigator.platform) ? '⌘' : 'Ctrl')
