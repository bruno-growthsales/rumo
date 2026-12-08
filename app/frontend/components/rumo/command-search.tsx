import { useEffect, useState } from 'react'
import { router } from '@inertiajs/react'
import { CommandDialog, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList } from '@/components/ui/command'
import { useProject } from './context'

// Busca rápida (Ctrl/⌘ + K): cards, soluções e telas.
export function CommandSearch({ onNewProblem }: { onNewProblem?: (title: string) => void }) {
  const ctx = useProject()
  const [open, setOpen] = useState(false)
  const [q, setQ] = useState('')
  useEffect(() => {
    const down = (e: KeyboardEvent) => {
      if (e.key === 'k' && (e.metaKey || e.ctrlKey)) {
        e.preventDefault()
        setOpen((o) => !o)
      }
    }
    document.addEventListener('keydown', down)
    return () => document.removeEventListener('keydown', down)
  }, [])
  const go = (fn: () => void) => {
    setOpen(false)
    fn()
  }
  const base = `/projects/${ctx.project.id}`
  return (
    <CommandDialog open={open} onOpenChange={setOpen} title="Buscar" description="Cards, soluções e telas">
      <CommandInput placeholder="Buscar card, solução ou tela…" value={q} onValueChange={setQ} />
      <CommandList>
        <CommandEmpty>Nada encontrado.</CommandEmpty>
        <CommandGroup heading="Cards">
          {ctx.project.cards.map((c) => (
            <CommandItem key={c.id} value={`card ${c.id} ${c.title}`} onSelect={() => go(() => ctx.openCard(c.id))}>
              <span className="truncate">{c.title}</span>
              <span className="ml-auto text-xs text-muted-foreground">{ctx.stageNames[c.stage]}</span>
            </CommandItem>
          ))}
        </CommandGroup>
        <CommandGroup heading="Soluções e ideias">
          {ctx.project.cards.flatMap((c) =>
            c.solutions.map((s) => (
              <CommandItem key={s.id} value={`sol ${s.id} ${s.title} ${c.title}`} onSelect={() => go(() => ctx.editSolution(c, s))}>
                <span className="truncate">{s.title}</span>
                <span className="ml-auto max-w-[40%] truncate text-xs text-muted-foreground">{c.title}</span>
              </CommandItem>
            )),
          )}
        </CommandGroup>
        <CommandGroup heading="Telas">
          {[['Quadro', base], ['Decidir', `${base}/decidir`], ['Fazer', `${base}/fazer`], ['Medir', `${base}/medir`], ['BI', `${base}/bi`], ['Configurações', `${base}/configuracoes`]].map(([label, href]) => (
            <CommandItem key={href} value={`tela ${label}`} onSelect={() => go(() => router.visit(href))}>
              {label}
            </CommandItem>
          ))}
          {onNewProblem && q.trim() && (
            <CommandItem value={`criar ${q}`} onSelect={() => go(() => onNewProblem(q.trim()))}>
              Criar problema: {q.trim()}
            </CommandItem>
          )}
        </CommandGroup>
      </CommandList>
    </CommandDialog>
  )
}
