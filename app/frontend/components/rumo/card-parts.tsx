import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from 'react'
import { ArrowDown, ArrowUp, ArrowUpRight, ChevronDown, ChevronRight, CornerDownRight, FolderInput, MoreHorizontal, Pencil, Plus } from 'lucide-react'
import type { Card, Prio, Solution } from '@/types'
import { api } from '@/lib/actions'
import { byRank, childrenOf, decide, ideasOf, nota, score as scoreOf, showsIdeas, solScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Checkbox } from '@/components/ui/checkbox'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { Bar, DateRange } from './bits'
import { Faces } from './person'
import { peopleOf, useProject } from './context'
import { HealthChip } from './status-updates'
import { TimeChip } from './time'
import { DepsChip } from './links'
import { OwnerChip, StageChip } from './chip'
import { CategoryTag, verdict } from './ice'
import { MoveCardDialog } from './move-card'
import { SimilarCards } from './similar-cards'

// Lista única de subtarefas: cada item é um card filho. Fechado, é caixinha + título (o antigo
// "passo"); aberto, mostra responsável, datas, saúde, tempo e as subtarefas dele, em qualquer nível.
// Usada no painel do card e no modal rápido.

// Espaço para mais detalhes no item aberto, além dos chips de responsável, datas, etapa,
// saúde, tempo e dependências.
export type SubtaskExtra = (k: Card) => ReactNode

type Composer = { parentId: number; text: string }
type Tree = {
  root: Card
  via: string
  open: Set<number>
  toggle: (id: number, force?: boolean) => void
  composer: Composer | null
  setComposer: (c: Composer | null) => void
  rootText: string
  setRootText: (v: string) => void
  focusRoot: () => void
  extra?: SubtaskExtra
}
const TreeContext = createContext<Tree | null>(null)
const useTree = () => useContext(TreeContext)!

// Esc dentro de um campo da lista (criar, renomear) só limpa ou fecha o campo, não o painel.
export const keepLocalEscape = (e: KeyboardEvent) => {
  if (e.target instanceof Element && e.target.closest('[data-escape-local]')) e.preventDefault()
}

// Abertos por card de cima, guardados enquanto a página vive (o Inertia recarrega os dados a cada ação).
const OPEN = new Map<number, Set<number>>()

// Cabeçalho de seção: título, contador, progresso e o botão de criar sempre à vista.
function PartHeader({ title, done, total, addLabel, onAdd, children }: { title: string; done: number; total: number; addLabel?: string; onAdd?: () => void; children?: ReactNode }) {
  const { t } = useProject().i18n
  return (
    <div className="flex min-h-8 flex-wrap items-center gap-2">
      <h3 className="text-sm font-semibold">{title}</h3>
      {total > 0 && (
        <span className="flex items-center gap-2 text-xs text-muted-foreground tabular-nums">
          <Bar value={done} total={total} className="w-12" />
          <span aria-label={t('card.progress', { done, total })}>{done}/{total}</span>
        </span>
      )}
      <span className="ml-auto flex items-center gap-1">
        {children}
        {onAdd && (
          <Button variant="ghost" size="sm" className="text-brand hover:text-brand" onClick={onAdd}>
            <Plus /> {addLabel}
          </Button>
        )}
      </span>
    </div>
  )
}

// Campo de criação. Enter cria e mantém o campo; Tab entra na última subtarefa da lista,
// Shift+Tab sobe um nível; Esc limpa ou fecha.
function AddInput({ label, hint, value, onValue, onAdd, onIndent, onOutdent, onClose, autoFocus, inputRef }: {
  label: string
  hint: string
  value: string
  onValue: (v: string) => void
  onAdd: (title: string) => void
  onIndent?: () => void
  onOutdent?: () => void
  onClose?: () => void
  autoFocus?: boolean
  inputRef?: React.RefObject<HTMLInputElement | null>
}) {
  return (
    <div data-escape-local className="flex min-h-9 items-center gap-2 rounded-md pr-2 pl-8 focus-within:bg-paper-2">
      <Plus className="size-4 shrink-0 text-muted-2" aria-hidden="true" />
      <Input
        ref={inputRef}
        autoFocus={autoFocus}
        value={value}
        className="h-8 border-transparent bg-transparent px-0 text-sm shadow-none focus-visible:border-transparent focus-visible:ring-0"
        placeholder={hint}
        aria-label={label}
        onChange={(e) => onValue(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === 'Enter') {
            e.preventDefault()
            const v = value.trim()
            if (v) onAdd(v)
          } else if (e.key === 'Tab' && !e.shiftKey && onIndent) {
            e.preventDefault()
            onIndent()
          } else if (e.key === 'Tab' && e.shiftKey && onOutdent) {
            e.preventDefault()
            onOutdent()
          } else if (e.key === 'Escape' && (value || onClose)) {
            e.stopPropagation()
            if (value) onValue('')
            else onClose?.()
          }
        }}
      />
    </div>
  )
}

// Subtarefas do card em árvore. extra: chips a mais no item aberto (saúde, tempo etc.).
export function SubtaskTree({ card, via, autoFocus, extra }: { card: Card; via?: string; autoFocus?: boolean; extra?: SubtaskExtra }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const scope = ctx.scopeOf(card)
  const rootInput = useRef<HTMLInputElement>(null)
  const [open, setOpen] = useState<Set<number>>(() => OPEN.get(card.id) ?? new Set())
  const [composer, setComposer] = useState<Composer | null>(null)
  const [rootText, setRootText] = useState('')
  useEffect(() => {
    setOpen(OPEN.get(card.id) ?? new Set())
    setComposer(null)
    setRootText('')
  }, [card.id])
  useEffect(() => {
    if (autoFocus) rootInput.current?.focus()
  }, [autoFocus, card.id])
  const all = ctx.project.cards
  const kids = childrenOf(all, card.id).filter((k) => k.stage !== 5)
  // Todos os níveis abaixo (para "expandir tudo").
  const deep = (id: number): number[] => childrenOf(all, id).filter((k) => k.stage !== 5).flatMap((k) => [k.id, ...deep(k.id)])
  const below = deep(card.id)
  const anyOpen = below.some((id) => open.has(id))
  const save = (next: Set<number>) => {
    OPEN.set(card.id, next)
    setOpen(next)
  }
  const canAdd = scope.permission.canCreate && card.canEdit && card.stage < 4
  const v = via ?? ctx.via
  const tree: Tree = {
    root: card,
    via: v,
    open,
    toggle: (id, force) => {
      const next = new Set(open)
      if (force ?? !next.has(id)) next.add(id)
      else next.delete(id)
      save(next)
    },
    composer,
    setComposer,
    rootText,
    setRootText,
    focusRoot: () => rootInput.current?.focus(),
    extra,
  }
  return (
    <TreeContext.Provider value={tree}>
      <section className="grid gap-1" aria-label={t('card.kids.title')} data-testid="subtasks">
        <PartHeader title={t('card.kids.title')} done={card.childrenDone} total={card.childrenTotal} addLabel={t('card.kids.add')} onAdd={canAdd ? () => rootInput.current?.focus() : undefined}>
          {below.length > kids.length && (
            <Button variant="ghost" size="sm" className="text-muted-foreground" onClick={() => save(anyOpen ? new Set() : new Set(below))} aria-expanded={anyOpen}>
              {anyOpen ? t('card.kids.collapseAll') : t('card.kids.expandAll')}
            </Button>
          )}
        </PartHeader>
        {kids.length > 0 && (
          <ul className="-mx-2 grid" role="tree" aria-label={t('card.kids.title')}>
            {kids.map((k, i) => (
              <SubtaskNode key={k.id} k={k} parent={card} siblings={kids} index={i} depth={0} />
            ))}
          </ul>
        )}
        {!kids.length && !canAdd && <p className="text-sm text-muted-foreground">{t('card.kids.empty')}</p>}
        {canAdd && (
          <div className="-mx-2">
            <AddInput
              inputRef={rootInput}
              label={t('card.kids.addLabel')}
              hint={t('card.kids.addHint')}
              value={rootText}
              onValue={setRootText}
              onAdd={(title) => api.createChild(card.projectId, card.id, title, v, () => setRootText(''))}
              onIndent={kids.length ? () => {
                const last = kids[kids.length - 1]
                tree.toggle(last.id, true)
                setComposer({ parentId: last.id, text: rootText })
                setRootText('')
              } : undefined}
            />
            {/* Subtarefa nova parecida com um card que já existe (o pai não conta). */}
            <SimilarCards projectId={card.projectId} text={rootText} except={card.id} className="mr-2 ml-8" />
          </div>
        )}
      </section>
    </TreeContext.Provider>
  )
}

// Um item da árvore: linha (seta, caixinha, título, resumo, ações) e, aberto, os detalhes e os filhos.
function SubtaskNode({ k, parent, siblings, index, depth }: { k: Card; parent: Card; siblings: Card[]; index: number; depth: number }) {
  const ctx = useProject()
  const { t, fmt, locale } = ctx.i18n
  const tree = useTree()
  const scope = ctx.scopeOf(k)
  const [renaming, setRenaming] = useState(false)
  const [moving, setMoving] = useState(false)
  const [title, setTitle] = useState(k.title)
  useEffect(() => setTitle(k.title), [k.title])
  const kids = childrenOf(ctx.project.cards, k.id).filter((x) => x.stage !== 5)
  const open = tree.open.has(k.id)
  const done = k.stage === 4
  const canCheck = (k.canEdit || parent.canEdit) && k.stage !== 5
  const canEdit = k.canEdit && k.stage < 5
  const canAdd = scope.permission.canCreate && canEdit && !done
  const late = !done && !!k.dueOn && k.dueOn < ctx.today
  // Nota da ideia de origem (só com a nota ligada no card de cima).
  const prio = scope.prio
  const score = k.idea && tree.root.scored ? scoreOf(k.idea, prio) : null
  const adding = tree.composer?.parentId === k.id
  const owner = peopleOf(ctx, k.ownerId ? [k.ownerId] : [])
  const move = (dir: -1 | 1) => {
    const ids = siblings.map((s) => s.id)
    const j = index + dir
    if (j < 0 || j >= ids.length) return
    ;[ids[index], ids[j]] = [ids[j], ids[index]]
    api.reorderChildren(parent.id, ids, tree.via)
  }
  const rename = () => {
    setRenaming(false)
    const next = title.trim()
    if (next && next !== k.title) api.updateCard(k.id, { title: next }, tree.via)
    else setTitle(k.title)
  }
  // Ao escolher uma ação que abre um campo, o menu não devolve o foco ao "⋯": o campo novo
  // já está focado e perdia o foco (a pessoa tinha que clicar nele para digitar).
  const keepFocus = useRef(false)
  const addInside = () => {
    keepFocus.current = true
    tree.toggle(k.id, true)
    tree.setComposer({ parentId: k.id, text: '' })
  }
  // Ações ficam discretas em tela com mouse e sempre à vista no toque.
  const quiet = 'pointer-fine:opacity-0 pointer-fine:group-hover/row:opacity-100 pointer-fine:group-focus-within/row:opacity-100'
  return (
    <li role="treeitem" aria-expanded={open} aria-level={depth + 1} aria-selected={false} data-testid="subtask" data-title={k.title}>
      <div
        className={cn('group/row flex min-h-10 items-center gap-1.5 rounded-md pr-1 pl-1 hover:bg-paper-2', open && 'bg-paper-2/60')}
        onKeyDown={(e) => {
          // Alt+↑/↓ reordena entre as irmãs.
          if (!canEdit || !e.altKey || renaming) return
          if (e.key === 'ArrowUp') (e.preventDefault(), move(-1))
          else if (e.key === 'ArrowDown') (e.preventDefault(), move(1))
        }}
      >
        <button type="button" className="inline-flex size-6 shrink-0 items-center justify-center rounded text-muted-2 hover:bg-paper-3 hover:text-ink" onClick={() => tree.toggle(k.id)} aria-label={open ? t('card.kids.collapse', { title: k.title }) : t('card.kids.expand', { title: k.title })} aria-expanded={open}>
          <ChevronRight className={cn('size-4 transition-transform duration-150 ease-out', open && 'rotate-90')} aria-hidden="true" />
        </button>
        <Checkbox checked={done} disabled={!canCheck} aria-label={done ? t('card.kids.reopen', { title: k.title }) : t('card.kids.finish', { title: k.title })} onCheckedChange={() => api.check(k.id, !done, tree.via)} />
        {renaming ? (
          <Input
            autoFocus
            data-escape-local
            value={title}
            className="ml-1 h-8 flex-1 bg-paper-3 text-sm"
            aria-label={t('card.kids.renameOf', { title: k.title })}
            onChange={(e) => setTitle(e.target.value)}
            onBlur={rename}
            onKeyDown={(e) => {
              if (e.key === 'Enter') (e.preventDefault(), rename())
              else if (e.key === 'Escape') {
                e.stopPropagation()
                setTitle(k.title)
                setRenaming(false)
              }
            }}
          />
        ) : (
          <button type="button" className="min-w-0 flex-1 py-1 pl-1 text-left" onClick={() => tree.toggle(k.id)} onDoubleClick={() => canEdit && setRenaming(true)}>
            <span className={cn('block truncate text-sm', done && 'text-muted-foreground line-through decoration-muted-2')}>{k.title}</span>
          </button>
        )}
        {!renaming && (
          <span className="flex shrink-0 items-center gap-2 text-xs text-muted-foreground tabular-nums">
            {score !== null && <span className="font-editorial text-base leading-none text-ink-3" title={t('card.kids.fromIdea')}>{nota(score, prio, locale)}</span>}
            {k.childrenTotal > 0 && (
              <span className="inline-flex items-center gap-1.5" aria-label={t('card.kids.progress', { done: k.childrenDone, total: k.childrenTotal })}>
                <Bar value={k.childrenDone} total={k.childrenTotal} className="hidden w-8 sm:inline-block" />
                {k.childrenDone}/{k.childrenTotal}
              </span>
            )}
            {k.dueOn && <span className={cn('whitespace-nowrap', late ? 'text-danger-2' : '')}>{fmt(k.dueOn)}</span>}
            {owner.length > 0 && <Faces people={owner} />}
          </span>
        )}
        {(canEdit || canAdd) && !renaming && (
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button variant="ghost" size="icon-xs" className={cn('text-muted-2 hover:text-ink', quiet)} aria-label={t('card.kids.actions', { title: k.title })}>
                <MoreHorizontal />
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent
              align="end"
              onCloseAutoFocus={(e) => {
                if (keepFocus.current) e.preventDefault()
                keepFocus.current = false
              }}
            >
              {canAdd && (
                <DropdownMenuItem onSelect={addInside}>
                  <CornerDownRight /> {t('card.kids.addInside')}
                </DropdownMenuItem>
              )}
              <DropdownMenuItem onSelect={() => ctx.openCard(k.id)}>
                <ArrowUpRight /> {t('card.kids.openCard')}
              </DropdownMenuItem>
              {canEdit && (
                <DropdownMenuItem onSelect={() => { keepFocus.current = true; setRenaming(true) }}>
                  <Pencil /> {t('card.kids.rename')}
                </DropdownMenuItem>
              )}
              {canEdit && (
                <DropdownMenuItem onSelect={() => { keepFocus.current = true; setMoving(true) }}>
                  <FolderInput /> {t('card.kids.moveTo')}
                </DropdownMenuItem>
              )}
              {canEdit && siblings.length > 1 && (
                <>
                  <DropdownMenuSeparator />
                  <DropdownMenuItem disabled={index === 0} onSelect={() => move(-1)}>
                    <ArrowUp /> {t('card.kids.up')}
                  </DropdownMenuItem>
                  <DropdownMenuItem disabled={index === siblings.length - 1} onSelect={() => move(1)}>
                    <ArrowDown /> {t('card.kids.down')}
                  </DropdownMenuItem>
                </>
              )}
            </DropdownMenuContent>
          </DropdownMenu>
        )}
        <MoveCardDialog card={k} open={moving} onClose={() => setMoving(false)} via={tree.via} />
      </div>

      {open && (
        <div className="ml-[0.9rem] border-l border-line pl-2">
          {/* Detalhes: o essencial da subtarefa, editável ali mesmo. */}
          <div className="flex flex-wrap items-center gap-x-3 gap-y-1 py-1.5 pl-1 text-xs text-ink-3" data-testid="subtask-details">
            <OwnerChip card={k} size="sm" />
            <DateRange name={t('card.kids.due', { title: k.title })} start={k.startsOn} end={k.dueDate} late={late && !!k.dueDate} onChange={canEdit ? (a, b) => api.updateCard(k.id, { starts_on: a, due_date: b }, tree.via) : undefined} />
            {k.stage > 0 && k.stage < 4 && <StageChip card={k} size="sm" />}
            <HealthChip card={k} size="sm" via={tree.via} />
            <TimeChip card={k} size="sm" />
            <DepsChip card={k} size="sm" />
            {tree.extra?.(k)}
            <button type="button" className="ml-auto inline-flex items-center gap-1 text-ink-3 hover:text-ink hover:underline" onClick={() => ctx.openCard(k.id)} aria-label={t('card.kids.open', { title: k.title })}>
              {t('card.kids.openCard')} <ArrowUpRight className="size-3.5" aria-hidden="true" />
            </button>
          </div>
          {kids.length > 0 && (
            <ul className="grid" role="group">
              {kids.map((x, i) => (
                <SubtaskNode key={x.id} k={x} parent={k} siblings={kids} index={i} depth={depth + 1} />
              ))}
            </ul>
          )}
          {adding ? (
            <AddInput
              key={k.id}
              autoFocus
              label={t('card.kids.addInside', { title: k.title })}
              hint={t('card.kids.addHint')}
              value={tree.composer!.text}
              onValue={(text) => tree.setComposer({ parentId: k.id, text })}
              onAdd={(text) => api.createChild(k.projectId, k.id, text, tree.via, () => tree.setComposer({ parentId: k.id, text: '' }))}
              onIndent={kids.length ? () => {
                const last = kids[kids.length - 1]
                tree.toggle(last.id, true)
                tree.setComposer({ parentId: last.id, text: tree.composer!.text })
              } : undefined}
              onOutdent={() => {
                const text = tree.composer!.text
                if (parent.id === tree.root.id) {
                  tree.setComposer(null)
                  tree.setRootText(text)
                  setTimeout(tree.focusRoot)
                } else tree.setComposer({ parentId: parent.id, text })
              }}
              onClose={() => tree.setComposer(null)}
            />
          ) : (
            canAdd && (
              <button type="button" className="flex min-h-8 items-center gap-2 rounded-md pl-8 text-xs text-muted-foreground hover:text-brand" onClick={addInside}>
                <Plus className="size-3.5" aria-hidden="true" /> {t('card.kids.addInside')}
              </button>
            )
          )}
        </div>
      )}
    </li>
  )
}

// Ideias: opções ainda não escolhidas, da melhor nota para a menor. "Usar" cria a subtarefa.
// Nos problemas aparecem até o Planejamento; nas tarefas, só com ICE ligado no card.
export function IdeaList({ card, via, extra }: { card: Card; via?: string; extra?: ReactNode }) {
  const ctx = useProject()
  const { t, locale } = ctx.i18n
  const scope = ctx.scopeOf(card)
  const prio = scope.prio
  const ice = card.scored
  const v = via ?? ctx.via
  const ideas = [...ideasOf(card)].sort(byRank(prio))
  const used = card.solutions.filter((s) => s.inUse).length
  const canEdit = card.canEdit && showsIdeas(card) && card.stage < 4
  return (
    <section className="grid gap-1" aria-label={t('card.ideas')} data-testid="ideas">
      <PartHeader title={t('card.ideas')} done={0} total={0} addLabel={t('sol.newIdea')} onAdd={canEdit ? () => ctx.editSolution(card, null) : undefined}>
        {extra}
      </PartHeader>
      {ideas.length === 0 && <p className="text-sm text-muted-foreground">{used ? t('card.ideasUsed', { count: used }) : t('card.noIdeas')}</p>}
      {ideas.length > 0 && (
        <ul className="-mx-2 grid">
          {ideas.map((s) => (
            <IdeaRow key={s.id} card={card} s={s} ice={ice} prio={prio} locale={locale} canUse={canEdit && scope.permission.canCreate} via={v} />
          ))}
        </ul>
      )}
    </section>
  )
}

function IdeaRow({ card, s, ice, prio, locale, canUse, via }: { card: Card; s: Solution; ice: boolean; prio: Prio; locale: string; canUse: boolean; via: string }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const sc = solScore(s, prio)
  const d = decide(s, prio)
  return (
    <li className="flex min-h-12 items-center gap-3 rounded-md px-2 hover:bg-paper-2/60">
      {ice && <span className={cn('w-12 shrink-0 font-editorial text-[26px] leading-none tabular-nums', !sc && 'text-muted-2')}>{nota(sc, prio, locale)}</span>}
      <button type="button" onClick={() => ctx.editSolution(card, s)} className="min-w-0 flex-1 py-1 text-left">
        <span className="block truncate text-[15px] font-medium">{s.title}</span>
        {/* MoSCoW: o selo da categoria no lugar do texto da decisão. */}
        {ice && (prio.method === 'moscow' && s.moscow ? <CategoryTag value={s} prio={prio} className="mt-0.5" /> : <span className={cn('block truncate text-xs', d === 'skip' ? 'text-danger-2' : 'text-muted-foreground')}>{verdict(ctx.i18n, s, prio)}</span>)}
      </button>
      {s.assigneeIds.length > 0 && <Faces people={peopleOf(ctx, s.assigneeIds)} />}
      {canUse && (
        <Button variant="outline" size="sm" onClick={() => api.useIdea(s.id, via)} aria-label={t('sol.useNamed', { title: s.title })}>
          {t('sol.use')}
        </Button>
      )}
    </li>
  )
}

// Seção secundária recolhível, com contador no título.
export function Fold({ title, count, open: initial = false, children }: { title: string; count?: ReactNode; open?: boolean; children: ReactNode }) {
  const [open, setOpen] = useState(initial)
  return (
    <section className="border-t pt-1" aria-label={title}>
      <button type="button" className="flex min-h-10 w-full items-center gap-2 text-left text-sm font-semibold hover:text-ink" aria-expanded={open} onClick={() => setOpen(!open)}>
        {open ? <ChevronDown className="size-4 text-muted-foreground" aria-hidden="true" /> : <ChevronRight className="size-4 text-muted-foreground" aria-hidden="true" />}
        <span>{title}</span>
        {count !== undefined && count !== null && count !== 0 && <span className="font-normal text-muted-foreground tabular-nums">{count}</span>}
      </button>
      {open && <div className="grid gap-3 pt-1 pb-4 pl-6">{children}</div>}
    </section>
  )
}
