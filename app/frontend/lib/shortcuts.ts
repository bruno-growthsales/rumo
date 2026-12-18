import { useEffect } from 'react'

// Um atalho: as teclas, o texto já traduzido e o que faz. Sem run, só aparece na lista
// (a tecla é tratada por outro componente, como o ⌘K da busca).
export type Shortcut = { keys: string[]; label: string; run?: () => void }
export type ShortcutGroup = { title: string; items: Shortcut[] }

// Teclas soltas só valem fora de campos de texto e de diálogos abertos.
// O alvo pode ser o próprio document (sem closest).
const ignored = (e: KeyboardEvent) => {
  const el = e.target instanceof Element ? e.target : null
  return e.metaKey || e.ctrlKey || e.altKey || !!el?.closest('input, textarea, select, [contenteditable], [role=dialog]')
}

// Um só ouvinte para todos os grupos: a lista de atalhos e o mapa de teclas vêm da mesma fonte.
export function useShortcuts(groups: ShortcutGroup[]) {
  useEffect(() => {
    const down = (e: KeyboardEvent) => {
      if (ignored(e)) return
      const hit = groups.flatMap((g) => g.items).find((s) => s.run && s.keys.includes(e.key))
      if (!hit) return
      e.preventDefault()
      hit.run!()
    }
    document.addEventListener('keydown', down)
    return () => document.removeEventListener('keydown', down)
  }, [groups])
}

export const modKey = () => (typeof navigator !== 'undefined' && /Mac|iPhone|iPad/.test(navigator.platform) ? '⌘' : 'Ctrl')
