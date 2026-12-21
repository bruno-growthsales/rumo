import { useEffect, useState } from 'react'
import { router } from '@inertiajs/react'
import { Command, CommandDialog, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList } from '@/components/ui/command'
import { FINDER_EVENT, openQueue } from '@/lib/rumo'
import { useProject } from './context'

type Hit = { type: 'card' | 'solution' | 'comment'; text: string; cardId: number; cardTitle: string; projectId: number; projectName: string; solutionId?: number }

// Busca rápida (Ctrl/⌘ + K). Projeto atual na memória; outros projetos e
// comentários vêm do servidor (busca por trecho com pg_trgm).
export function CommandSearch({ onNewProblem }: { onNewProblem?: (title: string) => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [open, setOpen] = useState(false)
  const [q, setQ] = useState('')
  const [hits, setHits] = useState<Hit[]>([])
  // finder: aberta pela tecla o, só com os cards; escolher um abre o modal rápido.
  const [finder, setFinder] = useState(false)

  useEffect(() => {
    const down = (e: KeyboardEvent) => {
      if (e.key === 'k' && (e.metaKey || e.ctrlKey)) {
        e.preventDefault()
        setFinder(false)
        setOpen((o) => !o)
      }
    }
    const find = () => {
      setFinder(true)
      setQ('')
      setOpen(true)
    }
    document.addEventListener('keydown', down)
    window.addEventListener(FINDER_EVENT, find)
    return () => {
      document.removeEventListener('keydown', down)
      window.removeEventListener(FINDER_EVENT, find)
    }
  }, [])

  useEffect(() => {
    if (finder || q.trim().length < 2) return setHits([])
    const ctrl = new AbortController()
    const timer = setTimeout(() => {
      fetch(`/search?q=${encodeURIComponent(q.trim())}`, { headers: { Accept: 'application/json' }, signal: ctrl.signal })
        .then((r) => (r.ok ? r.json() : []))
        .then(setHits)
        .catch(() => {})
    }, 200)
    return () => {
      clearTimeout(timer)
      ctrl.abort()
    }
  }, [q, finder])

  const go = (fn: () => void) => {
    setOpen(false)
    fn()
  }
  const base = ctx.base
  // Configurações e perfil pedem um projeto concreto, mesmo em "Todos os projetos".
  const cfg = `/projects/${ctx.project.projects?.[0]?.id ?? ctx.project.id}/configuracoes`
  // Um card "daqui" é de qualquer projeto exibido na tela.
  const here = (id: number) => (ctx.project.projects ? ctx.project.projects.some((p) => p.id === id) : id === ctx.project.id)
  const elsewhere = hits.filter((h) => !here(h.projectId) && h.type !== 'comment')
  const comments = hits.filter((h) => h.type === 'comment')
  const visit = (h: Hit) => (here(h.projectId) ? ctx.openCard(h.cardId) : router.visit(`/projects/${h.projectId}?card=${h.cardId}`))

  const live = ctx.project.cards.filter((c) => c.stage !== 5)
  if (finder)
    return (
      <CommandDialog open={open} onOpenChange={setOpen} title={t('search.openCard')} description={t('search.openCardHint')}>
        <Command>
          <CommandInput placeholder={t('search.openCardPlaceholder')} value={q} onValueChange={setQ} />
          <CommandList>
            <CommandEmpty>{t('common.nothingFound')}</CommandEmpty>
            <CommandGroup heading={t('search.cards')}>
              {live.map((c) => (
                <CommandItem key={c.id} value={`card ${c.id} ${c.title}`} onSelect={() => go(() => ctx.quickCard(c.id))}>
                  <span className="truncate">{c.title}</span>
                  <span className="ml-auto text-xs text-muted-foreground">{ctx.stage(c.stage)}</span>
                </CommandItem>
              ))}
            </CommandGroup>
          </CommandList>
        </Command>
      </CommandDialog>
    )

  return (
    <CommandDialog open={open} onOpenChange={setOpen} title={t('search.title')} description={t('search.description')}>
      <Command>
        <CommandInput placeholder={t('search.placeholder')} value={q} onValueChange={setQ} />
        <CommandList>
          <CommandEmpty>{t('common.nothingFound')}</CommandEmpty>
          {/* Comandos do design: fila de pendências e novo problema, à mão sem digitar. */}
          <CommandGroup heading={t('search.commands')}>
            <CommandItem value="comando pendencias resolver" onSelect={() => go(openQueue)}>
              {t('queue.open')}
              <span className="ml-auto text-xs text-muted-foreground">P</span>
            </CommandItem>
            {onNewProblem && (
              <CommandItem value="comando novo problema" onSelect={() => go(() => onNewProblem(q.trim()))}>
                {t('nav.newProblem')}
              </CommandItem>
            )}
            <CommandItem value="comando meu perfil" onSelect={() => go(() => router.visit(`${cfg}/perfil`))}>
              {t('nav.profile')}
            </CommandItem>
          </CommandGroup>
          <CommandGroup heading={t('search.cards')}>
            {ctx.project.cards.map((c) => (
              <CommandItem key={c.id} value={`card ${c.id} ${c.title}`} onSelect={() => go(() => ctx.openCard(c.id))}>
                <span className="truncate">{c.title}</span>
                <span className="ml-auto text-xs text-muted-foreground">{ctx.stage(c.stage)}</span>
              </CommandItem>
            ))}
          </CommandGroup>
          <CommandGroup heading={t('search.solutions')}>
            {ctx.project.cards.flatMap((c) =>
              c.solutions.map((s) => (
                <CommandItem key={s.id} value={`sol ${s.id} ${s.title} ${c.title}`} onSelect={() => go(() => ctx.editSolution(c, s))}>
                  <span className="truncate">{s.title}</span>
                  <span className="ml-auto max-w-[40%] truncate text-xs text-muted-foreground">{c.title}</span>
                </CommandItem>
              )),
            )}
          </CommandGroup>
          {comments.length > 0 && (
            <CommandGroup heading={t('search.comments')}>
              {comments.map((h, i) => (
                <CommandItem key={`c${i}`} value={`comment ${i} ${h.text} ${q}`} onSelect={() => go(() => visit(h))}>
                  <span className="truncate">{h.text}</span>
                  <span className="ml-auto max-w-[40%] truncate text-xs text-muted-foreground">{h.cardTitle}</span>
                </CommandItem>
              ))}
            </CommandGroup>
          )}
          {elsewhere.length > 0 && (
            <CommandGroup heading={t('search.otherProjects')}>
              {elsewhere.map((h, i) => (
                <CommandItem key={`o${i}`} value={`other ${i} ${h.text} ${q}`} onSelect={() => go(() => visit(h))}>
                  <span className="truncate">{h.text}</span>
                  <span className="ml-auto max-w-[40%] truncate text-xs text-muted-foreground">{h.projectName}</span>
                </CommandItem>
              ))}
            </CommandGroup>
          )}
          <CommandGroup heading={t('search.screens')}>
            {([['nav.board', base], ['nav.decide', `${base}/decidir`], ['nav.do', `${base}/fazer`], ['nav.measure', `${base}/medir`], ['nav.bi', `${base}/bi`], ['nav.settings', cfg]] as const).map(([label, href]) => (
              <CommandItem key={href} value={`tela ${t(label)}`} onSelect={() => go(() => router.visit(href))}>
                {t(label)}
              </CommandItem>
            ))}
            {onNewProblem && q.trim() && (
              <CommandItem value={`criar ${q}`} onSelect={() => go(() => onNewProblem(q.trim()))}>
                {t('search.create', { title: q.trim() })}
              </CommandItem>
            )}
          </CommandGroup>
        </CommandList>
      </Command>
    </CommandDialog>
  )
}
