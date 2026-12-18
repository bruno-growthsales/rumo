import { useEffect, useRef, useState, type ReactNode } from 'react'
import { ArrowDown, ArrowUp, ChevronDown, ChevronRight, CornerDownRight, MoreHorizontal, Plus, Trash2 } from 'lucide-react'
import type { Card, Step } from '@/types'
import { api } from '@/lib/actions'
import { childrenOf, progress } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Checkbox } from '@/components/ui/checkbox'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { Bar, DateRange } from './bits'
import { Faces, PeoplePicker } from './person'
import { peopleOf, useProject } from './context'

// Tarefa › Subtarefas › Passos: as partes do card que se criam e se marcam ali mesmo.
// Usadas no painel do card e no modal rápido.

// Cabeçalho de seção: título, contador, progresso e o botão de criar sempre à vista.
function PartHeader({ title, done, total, addLabel, onAdd }: { title: string; done: number; total: number; addLabel?: string; onAdd?: () => void }) {
  const { t } = useProject().i18n
  return (
    <div className="flex min-h-8 items-center gap-2">
      <h3 className="text-sm font-semibold">{title}</h3>
      {total > 0 && (
        <span className="flex items-center gap-2 text-xs text-muted-foreground tabular-nums">
          <Bar value={done} total={total} className="w-12" />
          <span aria-label={t('card.progress', { done, total })}>{done}/{total}</span>
        </span>
      )}
      {onAdd && (
        <Button variant="ghost" size="sm" className="ml-auto text-brand hover:text-brand" onClick={onAdd}>
          <Plus /> {addLabel}
        </Button>
      )}
    </div>
  )
}

// Campo de criação: Enter cria e mantém o campo para o próximo; Esc sai.
function AddInput({ inputRef, label, hint, onAdd }: { inputRef: React.RefObject<HTMLInputElement | null>; label: string; hint: string; onAdd: (title: string, done: () => void) => void }) {
  const [title, setTitle] = useState('')
  return (
    <div className="flex items-center gap-2.5 px-2">
      <Plus className="size-4 shrink-0 text-muted-2" aria-hidden="true" />
      <Input
        ref={inputRef}
        value={title}
        className="h-8 border-transparent bg-transparent px-0 text-sm shadow-none focus-visible:border-transparent focus-visible:ring-0"
        placeholder={hint}
        aria-label={label}
        onChange={(e) => setTitle(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === 'Enter') {
            e.preventDefault()
            const v = title.trim()
            if (v) onAdd(v, () => setTitle(''))
          } else if (e.key === 'Escape' && title) {
            e.stopPropagation()
            setTitle('')
          }
        }}
      />
    </div>
  )
}

// Subtarefas: cards filhos, com etapa, progresso, prazo e responsável. Clicar entra nela.
export function SubtaskList({ card, via, autoFocus }: { card: Card; via?: string; autoFocus?: boolean }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const scope = ctx.scopeOf(card)
  const input = useRef<HTMLInputElement>(null)
  const kids = childrenOf(ctx.project.cards, card.id)
  const canAdd = scope.permission.canCreate && card.canEdit && card.stage < 4
  const task = scope.flow === 'tasks'
  useEffect(() => {
    if (autoFocus) input.current?.focus()
  }, [autoFocus, card.id])
  return (
    <section className="grid gap-1" aria-label={t('card.kids.title')} data-testid="subtasks">
      <PartHeader title={t('card.kids.title')} done={card.childrenDone} total={card.childrenTotal} addLabel={t('card.kids.add')} onAdd={canAdd ? () => input.current?.focus() : undefined} />
      {kids.length > 0 && (
        <ul className="-mx-2 grid">
          {kids.map((k) => {
            const late = k.stage < 4 && !!k.dueDate && k.dueDate < ctx.today
            const [d, n] = progress(k)
            const finished = k.stage === 4
            return (
              <li key={k.id} className="group flex min-h-11 items-center gap-2.5 rounded-md px-2 hover:bg-paper-2">
                {/* Nas tarefas a subtarefa se conclui aqui mesmo; nos problemas, segue as etapas dela. */}
                {task && k.canMove && k.stage !== 5 ? (
                  <Checkbox checked={finished} aria-label={finished ? t('card.kids.reopen', { title: k.title }) : t('card.kids.finish', { title: k.title })} onCheckedChange={() => api.move(k.id, finished ? 2 : 4, via ?? ctx.via)} />
                ) : (
                  <span className={cn('mx-1 size-2 shrink-0 rounded-full', finished ? 'bg-ok-fg' : k.stage === 5 ? 'bg-muted-2' : 'bg-brand')} aria-hidden="true" />
                )}
                <button type="button" className="min-w-0 flex-1 py-1 text-left" onClick={() => ctx.openCard(k.id)} aria-label={t('card.kids.open', { title: k.title })}>
                  <span className={cn('block truncate text-sm', k.stage >= 4 && 'text-muted-foreground line-through decoration-muted-2')}>{k.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">
                    {[ctx.stage(k.stage), n ? t('card.progress', { done: d, total: n }) : null].filter(Boolean).join(' · ')}
                  </span>
                </button>
                {k.dueDate && <span className={cn('text-xs whitespace-nowrap tabular-nums', late ? 'text-danger-2' : 'text-muted-foreground')}>{fmt(k.dueDate)}</span>}
                <Faces people={peopleOf(ctx, k.ownerId ? [k.ownerId] : [])} />
                <ChevronRight className="size-4 shrink-0 text-muted-2 group-hover:text-ink" aria-hidden="true" />
              </li>
            )
          })}
        </ul>
      )}
      {!kids.length && !canAdd && <p className="text-sm text-muted-foreground">{t('card.kids.empty')}</p>}
      {canAdd && <AddInput inputRef={input} label={t('card.kids.addLabel')} hint={t('card.kids.addHint')} onAdd={(title, done) => api.createChild(card.projectId, card.id, title, via ?? ctx.via, done)} />}
    </section>
  )
}

// Passos: o checklist do card. Marcar, renomear (clique no texto), prazo, responsável,
// reordenar, virar subtarefa e remover. Sem passo dentro de passo.
export function StepList({ card, via, autoFocus }: { card: Card; via?: string; autoFocus?: boolean }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const input = useRef<HTMLInputElement>(null)
  const steps = card.steps ?? []
  const canEdit = card.canEdit && card.stage !== 5
  useEffect(() => {
    if (autoFocus) input.current?.focus()
  }, [autoFocus, card.id])
  const move = (id: number, dir: -1 | 1) => {
    const ids = steps.map((s) => s.id)
    const i = ids.indexOf(id)
    const j = i + dir
    if (j < 0 || j >= ids.length) return
    ;[ids[i], ids[j]] = [ids[j], ids[i]]
    api.reorderSteps(card.id, ids, via ?? ctx.via)
  }
  return (
    <section className="grid gap-1" aria-label={t('card.steps.title')} data-testid="steps">
      <PartHeader title={t('card.steps.title')} done={steps.filter((s) => s.done).length} total={steps.length} addLabel={t('card.steps.add')} onAdd={canEdit ? () => input.current?.focus() : undefined} />
      {steps.length > 0 && (
        <ul className="-mx-2 grid">
          {steps.map((st, i) => (
            <StepRow key={st.id} step={st} card={card} via={via} canEdit={canEdit} onMove={steps.length > 1 ? (dir) => move(st.id, dir) : undefined} first={i === 0} last={i === steps.length - 1} />
          ))}
        </ul>
      )}
      {!steps.length && !canEdit && <p className="text-sm text-muted-foreground">{t('card.steps.empty')}</p>}
      {canEdit && <AddInput inputRef={input} label={t('card.steps.addLabel')} hint={t('card.steps.addHint')} onAdd={(title, done) => api.createStep(card.id, { title }, via ?? ctx.via, done)} />}
    </section>
  )
}

// Uma linha de passo (do card ou de uma solução). onMove só nos passos do card.
export function StepRow({ step: st, card, via, canEdit, onMove, first, last, className }: { step: Step; card: Card; via?: string; canEdit: boolean; onMove?: (dir: -1 | 1) => void; first?: boolean; last?: boolean; className?: string }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const scope = ctx.scopeOf(card)
  const [editing, setEditing] = useState(false)
  const [title, setTitle] = useState(st.title)
  useEffect(() => setTitle(st.title), [st.title])
  const v = via ?? ctx.via
  const late = !st.done && !!st.dueOn && st.dueOn < ctx.today
  const save = () => {
    setEditing(false)
    const next = title.trim()
    if (next && next !== st.title) api.updateStep(st.id, { title: next }, v)
    else setTitle(st.title)
  }
  // Prazo e responsável vazios só aparecem ao passar o mouse ou focar a linha.
  // Datas e responsável vazios só aparecem no hover em tela com mouse; no toque ficam sempre à vista.
  const quiet = 'pointer-fine:opacity-0 pointer-fine:group-hover:opacity-100 pointer-fine:group-focus-within:opacity-100'
  return (
    <li className={cn('group flex min-h-10 items-center gap-2.5 rounded-md px-2 hover:bg-paper-2', className)} data-testid="step-row">
      <Checkbox checked={st.done} disabled={!canEdit} aria-label={t('card.steps.done', { title: st.title })} onCheckedChange={() => api.toggleCardStep(st.id, v)} />
      {editing ? (
        <Input
          autoFocus
          value={title}
          className="h-8 flex-1 bg-paper-3 text-sm"
          aria-label={t('card.steps.rename', { title: st.title })}
          onChange={(e) => setTitle(e.target.value)}
          onBlur={save}
          onKeyDown={(e) => {
            if (e.key === 'Enter') {
              e.preventDefault()
              save()
            } else if (e.key === 'Escape') {
              e.stopPropagation()
              setTitle(st.title)
              setEditing(false)
            }
          }}
        />
      ) : (
        <button type="button" disabled={!canEdit} className="min-w-0 flex-1 cursor-text py-1 text-left disabled:cursor-default" onClick={() => setEditing(true)} aria-label={t('card.steps.rename', { title: st.title })}>
          <span className={cn('block truncate text-sm', st.done && 'text-muted-foreground line-through decoration-muted-2')}>{st.title}</span>
        </button>
      )}
      {!editing && (
        <>
          <span className={cn(!st.dueOn && canEdit && quiet)}>
            <DateRange single name={t('card.steps.due', { title: st.title })} start={st.startsOn} end={st.dueOn} late={late} onChange={canEdit ? (a, b) => api.updateStep(st.id, { starts_on: a, due_on: b }, v) : undefined} />
          </span>
          <span className={cn('inline-flex', !st.assigneeIds.length && canEdit && quiet)}>
            <PeoplePicker members={scope.members} value={st.assigneeIds} disabled={!canEdit} label={t('card.steps.owner', { title: st.title })} onChange={(ids) => api.updateStep(st.id, { assignee_ids: ids.length ? ids : [''] }, v)} />
          </span>
          {canEdit && (
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <Button variant="ghost" size="icon-xs" className="text-muted-2 hover:text-ink" aria-label={t('card.steps.actions', { title: st.title })}>
                  <MoreHorizontal />
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent align="end">
                {scope.permission.canCreate && (
                  <DropdownMenuItem onSelect={() => api.stepToSubtask(st.id, v)}>
                    <CornerDownRight /> {t('card.steps.toSubtask')}
                  </DropdownMenuItem>
                )}
                {onMove && (
                  <>
                    <DropdownMenuItem disabled={first} onSelect={() => onMove(-1)}>
                      <ArrowUp /> {t('card.steps.up')}
                    </DropdownMenuItem>
                    <DropdownMenuItem disabled={last} onSelect={() => onMove(1)}>
                      <ArrowDown /> {t('card.steps.down')}
                    </DropdownMenuItem>
                  </>
                )}
                <DropdownMenuSeparator />
                <DropdownMenuItem className="text-danger-2" onSelect={() => api.removeStep(st.id, v)}>
                  <Trash2 /> {t('card.steps.remove')}
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          )}
        </>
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
