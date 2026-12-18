import { useEffect, useState, type ReactNode } from 'react'
import { ArrowDown, ArrowLeft, ArrowUp, ChevronLeft, ChevronRight, History, MoreHorizontal, Plus, ShieldCheck, Trash2, X } from 'lucide-react'
import type { Card, CardHistory, Requirement, Solution } from '@/types'
import { api } from '@/lib/actions'
import { ancestorsOf, byRank, childrenOf, decision, nota, progress, reqText, solScore } from '@/lib/rumo'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Sheet, SheetContent, SheetDescription, SheetTitle } from '@/components/ui/sheet'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { Bar, DateRange } from './bits'
import { Faces } from './person'
import { Checkbox } from '@/components/ui/checkbox'
import { logText, viaText } from './log-text'
import { areaName, peopleOf, useProject } from './context'
import { HealthChip } from './status-updates'
import { TimeChip } from './time'
import { DepsChip } from './links'
import { AreaChip, OwnerChip, StageChip } from './chip'
import { Outcome, REVEAL_FIELD } from './outcome'
import { Fold, StepList, StepRow, SubtaskList } from './card-parts'

// Clicar no aviso (ex.: "Desfazer") não fecha o painel.
const keepForToast = (e: { target: EventTarget | null; preventDefault: () => void }) => {
  if (e.target instanceof Element && e.target.closest('[data-sonner-toaster]')) e.preventDefault()
}
type Props = { card: Card | null; history: CardHistory; siblings: Card[]; onClose: () => void }

// Requisitos que se resolvem nas ideias/soluções (os outros são campos do card).
const SOLUTION_REQS = ['idea_scored', 'choose_solution', 'solutions_owner_due', 'finish_solutions']

// Item do "falta": leva ao campo (data-field) ou abre a ideia/solução que resolve.
export function goToRequirement(r: Requirement, card: Card, editSolution: (card: Card, sol?: Solution | null) => void) {
  if (SOLUTION_REQS.includes(r.key)) {
    const sol = card.solutions.find((s) => (r.key === 'finish_solutions' || r.key === 'solutions_owner_due' ? s.inUse && !s.done : !s.inUse))
    return editSolution(card, sol ?? null)
  }
  // Início e fim da medição ficam no mesmo seletor.
  const field = r.field === 'measure_start' ? 'measure_end' : r.field
  if (!field) return
  // Seção recolhida (Resultado esperado) abre antes; o campo aparece no quadro seguinte.
  window.dispatchEvent(new CustomEvent(REVEAL_FIELD, { detail: field }))
  window.setTimeout(() => {
    const box = document.querySelector<HTMLElement>(`[data-field="${field}"]`)
    box?.scrollIntoView({ block: 'center', behavior: 'smooth' })
    const target = box?.matches('button') ? box : box?.querySelector<HTMLElement>('input:not([disabled]), textarea:not([disabled]), button:not([disabled]), [role=combobox]')
    target?.focus()
  }, 30)
}

// Lista do que falta, com cada item clicável.
export function MissingLinks({ card, miss, onPick }: { card: Card; miss: Requirement[]; onPick: (r: Requirement) => void }) {
  const ctx = useProject()
  return (
    <>
      {miss.map((m, i) => (
        <span key={m.key}>
          {i > 0 && ', '}
          <button type="button" className="underline decoration-dotted underline-offset-2 hover:text-ink" onClick={() => onPick(m)} aria-label={`${reqText(ctx.i18n, m)} · ${card.title}`}>
            {reqText(ctx.i18n, m)}
          </button>
        </span>
      ))}
    </>
  )
}

// Campo que salva ao sair (blur) ou com Enter, e só se mudou.
export function TextField({ id, label, hint, value, field, card, multiline, missing, via }: { id: string; label: string; hint?: string; value: string | null; field: string; card: Card; multiline?: boolean; missing?: boolean; via?: string }) {
  const ctx = useProject()
  const [v, setV] = useState(value ?? '')
  useEffect(() => setV(value ?? ''), [value])
  const commit = () => v !== (value ?? '') && api.updateCard(card.id, { [field]: v }, via ?? ctx.via)
  const common = { id, value: v, disabled: !card.canEdit, placeholder: hint ?? '', onChange: (e: { target: { value: string } }) => setV(e.target.value), onBlur: commit, 'aria-invalid': missing || undefined }
  return (
    <div className="grid gap-1.5" data-field={field}>
      <Label htmlFor={id} className={cn(missing && 'text-danger-2')}>
        {label}
      </Label>
      {multiline ? <Textarea rows={2} {...common} /> : <Input {...common} onKeyDown={(e) => e.key === 'Enter' && (e.target as HTMLInputElement).blur()} />}
    </div>
  )
}

// Etapa do card: a atual fica editável; as anteriores viram uma tabela de leitura
// com "Editar" (como no design). Campos opcionais ficam recolhidos.
function StageBlock({ n, stage, title, summary, optional, children }: { n: number; stage: number; title: string; summary: [string, string | null | undefined][]; optional?: ReactNode; children: ReactNode }) {
  const { t } = useProject().i18n
  const [edit, setEdit] = useState(false)
  const [more, setMore] = useState(false)
  const current = n === stage || stage >= 4 || stage === 5
  if (!current && !edit)
    return (
      <section className="grid grid-cols-1 gap-2 border-t pt-5">
        <div className="flex items-center justify-between">
          <h3 className="text-xs font-semibold tracking-wide text-muted-foreground uppercase">{title}</h3>
          <Button variant="ghost" size="sm" onClick={() => setEdit(true)}>{t('common.edit')}</Button>
        </div>
        <dl className="grid grid-cols-[minmax(120px,auto)_1fr] gap-x-4 gap-y-1.5 text-sm">
          {summary.map(([k, v]) => (
            <div key={k} className="contents">
              <dt className="text-muted-foreground">{k}</dt>
              <dd className={cn('min-w-0 break-words', !v && 'text-muted-2')}>{v || '–'}</dd>
            </div>
          ))}
        </dl>
      </section>
    )
  return (
    <Section title={title} current={current}>
      {children}
      {optional && (more ? optional : (
        <button type="button" className="justify-self-start text-sm text-muted-foreground hover:text-ink hover:underline" onClick={() => setMore(true)}>
          {t('card.optional')}
        </button>
      ))}
    </Section>
  )
}

function Section({ title, current, children }: { title: string; current?: boolean; children: ReactNode }) {
  return (
    <section className="grid grid-cols-1 gap-3 border-t pt-5">
      <h3 className={cn('text-xs font-semibold tracking-wide uppercase', current ? 'text-ink' : 'text-muted-foreground')}>{title}</h3>
      {children}
    </section>
  )
}

type HistKind = 'all' | 'stages' | 'solutions' | 'fields'
const histKind = (e: CardHistory['logs'][number]): HistKind => (e.what === 'stage' || e.what === 'created' ? 'stages' : e.solutionId || e.what.startsWith('solution') ? 'solutions' : 'fields')

// Histórico do card: tempo em cada etapa, filtro por tipo e linha do tempo por dia.
function HistoryPanel({ history }: { history: CardHistory }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const [kind, setKind] = useState<HistKind>('all')
  const logs = history.logs
  // Dias em cada etapa, a partir das mudanças de etapa registradas.
  const moves = logs.filter((e) => histKind(e) === 'stages' && e.to !== null).map((e) => ({ stage: Number(e.to), at: Date.parse(e.at) }))
  const spent = new Map<number, number>()
  moves.forEach((m, i) => {
    const end = moves[i + 1]?.at ?? Date.now()
    spent.set(m.stage, (spent.get(m.stage) ?? 0) + Math.max(0, end - m.at))
  })
  const shown = [...logs].reverse().filter((e) => kind === 'all' || histKind(e) === kind)
  const days = [...new Set(shown.map((e) => e.at.slice(0, 10)))]
  return (
    <>
      {spent.size > 0 && (
        <div className="flex flex-wrap gap-x-4 gap-y-1 border-b px-4 py-3 text-xs">
          {[...spent.entries()].map(([st, ms]) => (
            <span key={st}>
              <span className="text-muted-foreground">{ctx.stage(st)}</span> <span className="font-medium tabular-nums">{t('n.days', { count: Math.max(0, Math.round(ms / 864e5)) })}</span>
            </span>
          ))}
        </div>
      )}
      <div role="group" aria-label={t('card.history')} className="flex flex-wrap gap-1 px-4 pt-3">
        {(['all', 'stages', 'solutions', 'fields'] as const).map((k) => (
          <button key={k} type="button" aria-pressed={kind === k} onClick={() => setKind(k)} className={cn('h-7 rounded-md px-2.5 text-xs', kind === k ? 'bg-paper-3 font-medium text-ink shadow-sm' : 'text-muted-foreground hover:text-ink')}>
            {t(`card.histKinds.${k}`)}
          </button>
        ))}
      </div>
      <div className="min-h-0 flex-1 overflow-y-auto p-4">
        {!logs.length && <p className="text-xs text-muted-foreground">{t('common.loading')}</p>}
        {days.map((d) => (
          <section key={d} className="mb-4">
            <h4 className="mb-2 text-xs font-semibold text-ink-3">{fmt(d)}</h4>
            <ol className="ml-1 space-y-3 border-l pl-4">
              {shown.filter((e) => e.at.startsWith(d)).map((e) => {
                const x = logText(ctx.i18n, e, ctx.stage)
                const isStage = histKind(e) === 'stages'
                return (
                  <li key={e.seq} className="relative text-xs">
                    <span className={cn('absolute top-1 -left-[21px] size-2 rounded-full ring-2 ring-paper-2', isStage ? 'bg-brand' : 'bg-muted-2')} aria-hidden="true" />
                    <p className={cn('text-ink', isStage && 'font-semibold')}>
                      {x.label}
                      {x.from ? <span className="font-normal text-ink-3"> · {x.from} → </span> : x.to ? <span className="font-normal text-ink-3"> · </span> : null}
                      {x.to && <span className="font-normal text-ink-3">{x.to}</span>}
                    </p>
                    <p className="mt-0.5 text-muted-foreground">
                      {e.by} · {viaText(ctx.i18n, e.via)} · <time dateTime={e.at}>{e.at.slice(11, 16)}</time>
                    </p>
                  </li>
                )
              })}
            </ol>
          </section>
        ))}
      </div>
      <p className="flex items-center gap-1.5 border-t px-4 py-3 text-xs text-muted-foreground">
        <ShieldCheck className="size-3.5" aria-hidden="true" /> {t('card.chained')}
      </p>
    </>
  )
}

function Comments({ card, history }: { card: Card; history: CardHistory }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const [body, setBody] = useState('')
  // Papel e pessoas do projeto do card (em "Todos os projetos" cada card tem o seu).
  const scope = ctx.scopeOf(card)
  const canWrite = scope.permission.role !== 'leitor'
  // Só nomes de quem é do projeto viram destaque; nomes longos primeiro.
  const names = scope.members.map((m) => m.name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).sort((a, b) => b.length - a.length)
  const mentionRe = new RegExp(`(@(?:${names.join('|') || '$^'}))`, 'giu')
  return (
    <section className="grid gap-3" aria-label={t('card.comments')}>
      {history.comments.length === 0 && <p className="text-sm text-muted-foreground">{t('card.noComments')}</p>}
      <ul className="grid gap-3">
        {history.comments.map((c) => (
          <li key={c.id} className="rounded-lg border bg-paper-3 p-3">
            <div className="mb-1 flex items-center justify-between gap-2 text-xs text-muted-foreground">
              <span className="font-medium text-ink">{c.userName}</span>
              <span className="flex items-center gap-1">
                <time dateTime={c.at}>{fmt(c.at)}, {c.at.slice(11, 16)}</time>
                {c.mine && (
                  <Button variant="ghost" size="icon-xs" aria-label={t('card.deleteComment')} onClick={() => api.deleteComment(c.id)}>
                    <Trash2 />
                  </Button>
                )}
              </span>
            </div>
            <p className="text-sm whitespace-pre-wrap">
              {c.body.split(mentionRe).map((part, i) =>
                i % 2 === 1 ? (
                  <span key={i} className="rounded bg-brand-50 px-0.5 font-medium text-brand-2">{part}</span>
                ) : (
                  part
                ),
              )}
            </p>
          </li>
        ))}
      </ul>
      {canWrite && (
        <form
          className="grid gap-2"
          onSubmit={(e) => {
            e.preventDefault()
            if (body.trim()) api.comment(card.id, body, () => setBody(''))
          }}
        >
          <Textarea rows={2} value={body} onChange={(e) => setBody(e.target.value)} placeholder={t('card.commentHint')} aria-label={t('card.comments')} />
          <div className="flex flex-wrap items-center gap-1">
            {scope.members.filter((m) => m.id !== ctx.meId).slice(0, 6).map((m) => (
              <button key={m.id} type="button" className="h-7 rounded-md border border-line-3 px-2 text-xs text-muted-foreground hover:bg-paper-2" onClick={() => setBody((b) => `${b}${b && !b.endsWith(' ') ? ' ' : ''}@${m.name} `)}>
                @{m.name}
              </button>
            ))}
            <Button type="submit" size="sm" className="ml-auto" disabled={!body.trim()}>
              {t('card.send')}
            </Button>
          </div>
        </form>
      )}
    </section>
  )
}

export function CardDrawer({ card, history, siblings, onClose }: Props) {
  const ctx = useProject()
  const { t, fmt, locale } = ctx.i18n
  const [hist, setHist] = useState(false)
  const [cancelling, setCancelling] = useState(false)
  const [showAll, setShowAll] = useState(false)
  const [addingStep, setAddingStep] = useState<number | null>(null)
  // O vermelho de obrigatório só aparece depois de tentar avançar ou abrir o "falta".
  const [reveal, setReveal] = useState(false)
  useEffect(() => {
    setCancelling(false)
    setShowAll(false)
    setAddingStep(null)
    setReveal(false)
  }, [card?.id])

  if (!card) return <Sheet open={false} />
  // Modo ICE, permissões, pessoas e áreas vêm do projeto do card.
  const scope = ctx.scopeOf(card)
  const mode = scope.iceMode
  // Sem ICE, nada de notas; no modo tarefas, um bloco só (Tarefa) e subtarefas sem escolha.
  const ice = card.ice
  const task = scope.flow === 'tasks'
  // Fora do modo trava, dá pra pular etapas (no aviso, com justificativa pedida pelo servidor).
  const skips = task || scope.lockMode !== 'strict'
  const c = card
  const stage = c.stage
  const canceled = stage === 5
  const miss = c.requirements.filter((r) => !r.ok)
  const missField = new Set(reveal ? miss.map((r) => r.field).filter((x): x is string => !!x) : [])
  // Ir pra próxima etapa: com o que falta no modo trava, mostra o que falta em vez de mover.
  const advance = () => {
    if (miss.length) setReveal(true)
    if (miss.length && !skips) return
    api.move(c.id, stage + 1, ctx.via)
  }
  const pickMissing = (r: Requirement) => {
    setReveal(true)
    goToRequirement(r, c, ctx.editSolution)
  }
  const at = siblings.findIndex((x) => x.id === c.id)
  const go = (n: number) => siblings.length > 1 && ctx.openCard(siblings[(at + n + siblings.length) % siblings.length].id)
  const sols = [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || Number(a.done) - Number(b.done) || a.position - b.position || byRank(mode)(a, b))
  const next = ctx.stage(stage + 1)
  const origin = c.originCardId ? ctx.project.cards.find((x) => x.id === c.originCardId) : null
  const children = ctx.project.cards.filter((x) => x.originCardId === c.id)
  // Subtarefas em níveis: filhos diretos e o caminho até a raiz.
  const kids = childrenOf(ctx.project.cards, c.id)
  const parents = ancestorsOf(ctx.project.cards, c).reverse()
  // Progresso geral: passos do card, subtarefas e soluções em uso (Card#progress).
  const [done, total] = progress(c)
  // O problema derivado nasce no projeto deste card: só se der para criar nele.
  const newFrom = scope.permission.canCreate ? ctx.newProblemFrom : undefined
  // Depois da Ideia, as não escolhidas ficam recolhidas (como no design).
  const chosen = sols.filter((s) => s.inUse)
  const fold = !task && stage > 0 && chosen.length > 0
  const shownSols = fold && !showAll ? chosen : sols
  const hiddenSols = fold ? sols.length - chosen.length : 0
  const moveSol = (id: number, dir: -1 | 1) => {
    const ids = sols.map((s) => s.id)
    const i = ids.indexOf(id)
    const j = i + dir
    if (j < 0 || j >= ids.length) return
    ;[ids[i], ids[j]] = [ids[j], ids[i]]
    api.reorderSolutions(c.id, ids, ctx.via)
  }
  const f = (k: string) => t(`card.fields.${k}` as Key)
  return (
    <Sheet open onOpenChange={(o) => !o && onClose()}>
      <SheetContent side="right" showCloseButton={false} onFocusOutside={(e) => e.preventDefault()} onPointerDownOutside={keepForToast} className={cn('w-full gap-0 overflow-hidden bg-paper p-0 data-[side=right]:w-full data-[side=right]:sm:max-w-[600px]', hist && 'data-[side=right]:lg:max-w-[1060px]')}>
        <div className="flex h-full min-h-0">
          <div className="flex min-w-0 flex-1 flex-col">
            <div className="flex items-center gap-2 border-b px-4 py-3">
              <SheetDescription className="min-w-0 flex-1 truncate text-xs">{[areaName(ctx, c.areaId), ctx.stage(stage)].filter(Boolean).join(' · ')}</SheetDescription>
              {siblings.length > 1 && (
                <>
                  <Button variant="ghost" size="icon-sm" onClick={() => go(-1)} aria-label={t('card.prev')}>
                    <ChevronLeft />
                  </Button>
                  <Button variant="ghost" size="icon-sm" onClick={() => go(1)} aria-label={t('card.next')}>
                    <ChevronRight />
                  </Button>
                </>
              )}
              {/* Menu único: histórico, mover etapa e cancelar. */}
              <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <Button variant={hist ? 'secondary' : 'ghost'} size="icon-sm" aria-label={t('card.more')}>
                      <MoreHorizontal />
                    </Button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end" className="min-w-52">
                    <DropdownMenuItem onSelect={() => setHist(!hist)}>
                      <History /> {t('chips.history')}
                      {history.logs.length > 0 && <span className="ml-auto text-xs text-muted-foreground tabular-nums">{history.logs.length}</span>}
                    </DropdownMenuItem>
                    {!canceled && c.canMove && (stage > 0 || (skips && stage < 3)) && <DropdownMenuSeparator />}
                    {!canceled && c.canMove &&
                      Array.from({ length: stage }, (_, i) => (
                        <DropdownMenuItem key={i} onSelect={() => api.move(c.id, i, ctx.via)}>
                          {t('card.backTo', { stage: ctx.stage(i) })}
                        </DropdownMenuItem>
                      ))}
                    {!canceled && c.canMove && skips &&
                      [0, 1, 2, 3, 4].filter((i) => i > stage + 1).map((i) => (
                        <DropdownMenuItem key={i} onSelect={() => api.move(c.id, i, ctx.via)}>
                          {t('card.jumpTo', { stage: ctx.stage(i) })}
                        </DropdownMenuItem>
                      ))}
                    {scope.permission.canCancel && (canceled || stage < 4) && <DropdownMenuSeparator />}
                    {!scope.permission.canCancel ? null : canceled ? (
                      <DropdownMenuItem onSelect={() => api.reopen(c.id, ctx.via)}>{t('card.reopen')}</DropdownMenuItem>
                    ) : (
                      stage < 4 && (
                        <DropdownMenuItem className="text-danger-2" onSelect={() => setCancelling(true)}>
                          {t('card.cancel')}
                        </DropdownMenuItem>
                      )
                    )}
                  </DropdownMenuContent>
              </DropdownMenu>
              <Button variant="ghost" size="icon-sm" onClick={onClose} aria-label={t('common.close')}>
                <X />
              </Button>
            </div>
            <div className="flex gap-1 px-4 pt-3" aria-hidden="true">
              {[0, 1, 2, 3, 4].map((i) => (
                <span key={i} className={cn('h-1 flex-1 rounded-full', !canceled && i <= stage ? 'bg-ink' : 'bg-paper-4')} />
              ))}
            </div>

            <div className="min-h-0 flex-1 space-y-6 overflow-y-auto px-5 py-5">
              {/* Topo: caminho até a tarefa de cima, título e o essencial (etapa, responsável, datas, saúde). */}
              <header className="grid gap-3">
                {parents.length > 0 && (
                  <nav aria-label={t('card.kids.parent')} className="flex min-w-0 items-center gap-1 text-xs text-muted-foreground">
                    <Button variant="ghost" size="icon-xs" className="-ml-1 shrink-0" onClick={() => ctx.openCard(parents[parents.length - 1].id)} aria-label={t('card.kids.back', { title: parents[parents.length - 1].title })}>
                      <ArrowLeft />
                    </Button>
                    <ol className="flex min-w-0 flex-wrap items-center gap-1">
                      {parents.map((p) => (
                        <li key={p.id} className="inline-flex min-w-0 items-center gap-1">
                          <button type="button" className="max-w-48 truncate hover:text-ink hover:underline" onClick={() => ctx.openCard(p.id)}>{p.title}</button>
                          <ChevronRight className="size-3 shrink-0" aria-hidden="true" />
                        </li>
                      ))}
                      <li aria-current="page" className="max-w-48 truncate text-ink-3">{c.title}</li>
                    </ol>
                  </nav>
                )}
                <SheetTitle className="text-[26px] leading-tight font-bold tracking-[-0.02em] text-balance">{c.title}</SheetTitle>
                {/* Chips: etapa, responsável, área, datas, saúde, tempo e dependências. */}
                <div className="flex flex-wrap items-center gap-1.5" aria-label={t('card.details')} role="group">
                  <StageChip card={c} />
                  <OwnerChip card={c} need={missField.has('owner_id')} />
                  <AreaChip card={c} need={missField.has('area_id')} needExec={missField.has('exec_area_id')} withExec={!task && stage >= 1} />
                  <span data-field="due_date" className="inline-flex">
                    <DateRange pill name={f('period')} start={c.startsOn} end={c.dueDate} late={stage < 4 && !!c.dueDate && c.dueDate < ctx.today} onChange={c.canEdit && !canceled ? (a, b) => api.updateCard(c.id, { starts_on: a, due_date: b }, ctx.via) : undefined} />
                  </span>
                  <HealthChip card={c} />
                  <TimeChip card={c} entries={history.timeEntries} />
                  <DepsChip card={c} />
                </div>
                {total > 0 && (
                  <div className="flex items-center gap-3 text-xs text-muted-foreground tabular-nums">
                    <Bar value={done} total={total} className="h-1 flex-1" />
                    <span>{t('card.progress', { done, total })}</span>
                  </div>
                )}
              </header>

              {canceled && <p className="rounded-lg bg-paper-2 px-4 py-3 text-sm text-ink-3">{t('card.canceled', { reason: c.cancelReason })}</p>}

              {/* Tarefa › Subtarefas › Passos: logo abaixo do título, sempre com o "+" à vista. */}
              <SubtaskList card={c} />
              <StepList card={c} />

              {/* Ideias e soluções: nos problemas, sempre; nas tarefas, só quando o card já tem alguma. */}
              {(!task || sols.length > 0) && (
              <section className="grid grid-cols-1 gap-1" aria-label={stage === 0 && !task ? t('card.ideas') : t('card.solutions')}>
                <div className="flex min-h-8 flex-wrap items-center gap-2">
                  <h3 className="text-sm font-semibold">{stage === 0 && !task ? t('card.ideas') : t('card.solutions')}</h3>
                  <div className="ml-auto flex flex-wrap items-center gap-2">
                    {!task && <IceToggle card={c} projectIce={scope.iceEnabled} />}
                    {c.canEdit && stage < (task ? 4 : 3) && (
                      <Button variant="ghost" size="sm" className="text-brand hover:text-brand" onClick={() => ctx.editSolution(c, null)}>
                        <Plus /> {stage === 0 && !task ? t('sol.newIdea') : t('sol.newSolution')}
                      </Button>
                    )}
                  </div>
                </div>
                {sols.length === 0 && <p className="text-sm text-muted-foreground">{t('card.noIdeas')}</p>}
                {sols.length > 0 && (
                  <ul className="-mx-2 grid">
                    {shownSols.map((s) => {
                      const i = sols.indexOf(s)
                      const sc = solScore(s, mode)
                      const d = decision(sc, mode)
                      const doing = s.inUse && !s.done && (task ? stage < 4 : stage >= 1)
                      return (
                        <li key={s.id} className="rounded-md px-2 py-2 hover:bg-paper-2/60">
                          <div className="flex items-center gap-3">
                            {ice && <span className={cn('w-12 shrink-0 font-editorial text-[28px] leading-none tabular-nums', !sc && 'text-muted-2')}>{nota(sc, mode, locale)}</span>}
                            <button type="button" onClick={() => ctx.editSolution(c, s)} className="min-w-0 flex-1 text-left">
                              <span className={cn('block truncate text-[15px] font-medium', s.done && 'line-through decoration-muted-2', !s.inUse && stage > 0 && 'text-muted-foreground')}>{s.title}</span>
                              <span className={cn('block truncate text-xs', s.blocked ? 'text-danger-2' : 'text-muted-foreground')}>
                                {s.inUse ? (s.done ? t('sol.done') : s.blocked ? t('sol.blocked') : t('sol.inUse')) : ice ? t(`decisions.${d}`) : t('sol.queued')}
                                {s.effectiveDue ? ` · ${t('sol.until', { date: fmt(s.effectiveDue) })}` : ''}
                                {doing && s.dueMoved ? ` · ${t('sol.dueMoved', { count: s.dueMoved })}` : ''}
                                {s.steps.length ? ` · ${t('sol.stepsDone', { done: s.steps.filter((x) => x.done).length, count: s.steps.length })}` : ''}
                              </span>
                            </button>
                            <Faces people={peopleOf(ctx, s.assigneeIds)} need={doing} />
                            {c.canEdit && sols.length > 1 && (
                              <span className="hidden flex-col sm:flex">
                                <Button variant="ghost" size="icon-xs" disabled={i === 0} aria-label={t('sol.moveUp')} onClick={() => moveSol(s.id, -1)}>
                                  <ArrowUp />
                                </Button>
                                <Button variant="ghost" size="icon-xs" disabled={i === sols.length - 1} aria-label={t('sol.moveDown')} onClick={() => moveSol(s.id, 1)}>
                                  <ArrowDown />
                                </Button>
                              </span>
                            )}
                            {c.canEdit && stage < 3 && !s.done && !s.inUse && !task && (
                              <Button variant="outline" size="sm" onClick={() => api.toggle(s.id, 'in_use', ctx.via)}>
                                {t('sol.use')}
                              </Button>
                            )}
                          </div>
                          {/* Os passos da solução em uso aparecem aqui mesmo, com as mesmas ações dos passos do card. */}
                          {s.inUse && s.steps.length > 0 && (
                            <ul className={cn('mt-1 grid', ice && 'ml-[3.75rem]')}>
                              {s.steps.map((st) => (
                                <StepRow key={st.id} step={st} card={c} canEdit={c.canEdit && stage <= 3} />
                              ))}
                            </ul>
                          )}
                          {addingStep === s.id && <StepInput sol={s} className={cn('mt-2', ice && 'ml-[3.75rem]')} onClose={() => setAddingStep(null)} />}
                          {s.inUse && c.canEdit && stage < 4 && (
                            <div className={cn('mt-1 flex flex-wrap gap-x-4 gap-y-1 text-sm', ice && 'ml-[3.75rem]')}>
                              <button type="button" className="text-ink-3 hover:text-ink hover:underline" onClick={() => ctx.editSolution(c, s)}>{t('common.edit')}</button>
                              {!s.done && addingStep !== s.id && <button type="button" className="text-ink-3 hover:text-ink hover:underline" onClick={() => setAddingStep(s.id)}>{t('sol.addStep')}</button>}
                              {doing && <button type="button" className="text-ink-3 hover:text-ink hover:underline" onClick={() => api.toggle(s.id, 'blocked', ctx.via)}>{s.blocked ? t('execute.unblock') : t('execute.blockedBtn')}</button>}
                              {!s.done && stage < 3 && !task && <button type="button" className="text-ink-3 hover:text-danger-2 hover:underline" onClick={() => api.toggle(s.id, 'in_use', ctx.via)}>{t('sol.stopUsing')}</button>}
                              {task && !s.steps.length && <button type="button" className="text-ink-3 hover:text-ink hover:underline" onClick={() => api.toggle(s.id, 'done', ctx.via)}>{s.done ? t('sol.reopen') : t('sol.markDone')}</button>}
                            </div>
                          )}
                        </li>
                      )
                    })}
                  </ul>
                )}
                {hiddenSols > 0 && (
                  <Button variant="ghost" size="sm" className="justify-self-start" onClick={() => setShowAll(!showAll)} aria-expanded={showAll}>
                    {showAll ? t('common.showLess') : t('n.notChosen', { count: hiddenSols })}
                  </Button>
                )}
              </section>
              )}

              {task && (
                <Section title={t('card.details')} current>
                  <TextField id="f-title" label={f('task')} field="title" value={c.title} card={c} />
                  <TextField id="f-impact" label={f('description')} field="impact" value={c.impact} card={c} multiline />
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-sm font-medium">{t('card.ice.label')}</span>
                    <IceToggle card={c} projectIce={scope.iceEnabled} />
                  </div>
                </Section>
              )}

              {!task && <StageBlock n={0} stage={stage} title={t('card.sections.problem')} summary={[[f('title'), c.title], [f('impact'), c.impact], [f('area'), areaName(ctx, c.areaId)]]}>
                <TextField id="f-title" label={f('title')} field="title" value={c.title} card={c} missing={missField.has('title')} />
                <TextField id="f-impact" label={f('impact')} field="impact" value={c.impact} card={c} missing={missField.has('impact')} />
              </StageBlock>}

              {/* Resultado esperado: só no card raiz dos problemas, a partir do Planejamento. */}
              {!task && !c.parentId && stage >= 1 && <Outcome card={c} missing={missField} />}

              {!task && stage >= 2 && (
                <StageBlock n={2} stage={stage} title={t('card.sections.execution')} summary={[[f('delivery'), c.delivery], [f('impediments'), c.impediments]]} optional={<><TextField id="f-imp" label={f('impediments')} hint={t('common.optional')} field="impediments" value={c.impediments} card={c} multiline /></>}>

                  <TextField id="f-del" label={f('delivery')} hint={f('deliveryHint')} field="delivery" value={c.delivery} card={c} multiline missing={missField.has('delivery')} />
                </StageBlock>
              )}

              {!task && stage >= 3 && (
                <StageBlock n={3} stage={stage} title={t('card.sections.result')} summary={[[f('real'), c.resultReal], [f('hit'), c.hit ? t(`hits.${c.hit}`) : null], [f('learned'), c.learned]]} optional={<><TextField id="f-data" label={f('evidence')} hint={t('common.optional')} field="evidence_data" value={c.evidenceData} card={c} multiline /><TextField id="f-learn" label={f('learned')} hint={f('learnedHint')} field="learned" value={c.learned} card={c} multiline /></>}>

                  <div className="grid gap-3 sm:grid-cols-2">
                    <TextField id="f-real" label={f('real')} hint={f('realHint')} field="result_real" value={c.resultReal} card={c} missing={missField.has('result_real')} />
                    <div className="grid gap-1.5" data-field="hit">
                      <span className={cn('text-sm font-medium', missField.has('hit') && 'text-danger-2')}>{f('hit')}</span>
                      <div className="flex flex-wrap gap-2" role="radiogroup" aria-label={f('hit')}>
                        {(['hit', 'missed'] as const).map((h) => (
                          <Button key={h} role="radio" aria-checked={c.hit === h} variant={c.hit === h ? 'default' : 'outline'} disabled={!c.canEdit} onClick={() => api.updateCard(c.id, { hit: c.hit === h ? '' : h }, ctx.via)}>
                            {t(`hits.${h}`)}
                          </Button>
                        ))}
                      </div>
                    </div>
                  </div>
                </StageBlock>
              )}

              {/* Ligações entre problemas: de onde este veio e o que gerou. */}
              {(origin || children.length > 0 || newFrom) && (
                <section className="grid grid-cols-1 gap-2 border-t pt-5 text-sm">
                  {origin && (
                    <p>
                      <span className="text-muted-foreground">{t('card.originLabel')} </span>
                      <button type="button" className="hover:underline" onClick={() => ctx.openCard(origin.id)}>{origin.title}</button>
                    </p>
                  )}
                  {children.length > 0 && (
                    <p>
                      <span className="text-muted-foreground">{t('card.childrenLabel')} </span>
                      {children.map((k, i) => (
                        <span key={k.id}>
                          {i > 0 && ', '}
                          <button type="button" className="hover:underline" onClick={() => ctx.openCard(k.id)}>{k.title}</button>
                        </span>
                      ))}
                    </p>
                  )}
                  {newFrom && (
                    <button type="button" className="justify-self-start text-ink-3 hover:text-ink hover:underline" onClick={() => newFrom(c.id)}>
                      {t('card.newFromHere')}
                    </button>
                  )}
                </section>
              )}

              {/* Secundárias: recolhidas, com contador (key: cada card começa do seu jeito). */}
              <div key={c.id} className="grid">
                <Fold title={t('card.comments')} count={history.comments.length} open>
                  <Comments card={c} history={history} />
                </Fold>
              </div>
            </div>
            {!canceled && stage < 4 && (
              // Rodapé fixo: o que falta (recolhido até a pessoa pedir ou tentar avançar) e o avanço.
              <div className="flex flex-wrap items-center gap-2 border-t bg-paper px-4 py-3">
                <p className={cn('min-w-0 flex-1 basis-full text-sm sm:basis-0', miss.length ? 'text-ink-3' : 'font-medium text-ok-fg')}>
                  {!miss.length ? (
                    t('card.ready', { stage: next })
                  ) : reveal ? (
                    <>
                      <span className="font-medium text-ink">{t('card.toGo', { stage: next })}</span>{' '}
                      <MissingLinks card={c} miss={miss} onPick={pickMissing} />.
                    </>
                  ) : (
                    <button type="button" className="text-left hover:text-ink" aria-expanded={false} onClick={() => setReveal(true)}>
                      {t('chips.missing', { count: miss.length, stage: next })} · <span className="underline decoration-dotted underline-offset-2">{t('chips.showMissing')}</span>
                    </button>
                  )}
                </p>
                {c.canMove && (
                  <Button className="ml-auto" onClick={advance}>
                    {t('card.goTo', { stage: next })}
                  </Button>
                )}
              </div>
            )}
          </div>

          {hist && (
            <aside className="absolute inset-0 z-10 flex w-full flex-col border-l bg-paper-2 lg:static lg:w-[340px]" aria-label={t('card.history')}>
              <div className="flex items-center justify-between border-b px-4 py-3">
                <h3 className="text-sm font-semibold">
                  {t('card.history')} <span className="font-normal text-muted-foreground tabular-nums">· {history.logs.length}</span>
                </h3>
                <Button variant="ghost" size="icon-sm" onClick={() => setHist(false)} aria-label={t('common.close')}>
                  <X />
                </Button>
              </div>
              <HistoryPanel history={history} />
            </aside>
          )}
        </div>
      </SheetContent>
      <CancelDialog card={c} openKids={kids.filter((k) => k.stage < 4).length} open={cancelling} onClose={() => setCancelling(false)} onDone={onClose} />
    </Sheet>
  )
}

// ICE do card: segue o projeto, ligado ou desligado (vai pro histórico).
function IceToggle({ card, projectIce }: { card: Card; projectIce: boolean }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const value = card.iceEnabled === null ? 'auto' : card.iceEnabled ? 'on' : 'off'
  const label = t('card.ice.label')
  return (
    <Select value={value} disabled={!card.canEdit} onValueChange={(v) => api.updateCard(card.id, { ice_enabled: v === 'auto' ? null : v === 'on' }, ctx.via)}>
      <SelectTrigger size="sm" className="bg-paper-3" aria-label={label}>
        <span className="text-muted-foreground">{label}:</span> <SelectValue />
      </SelectTrigger>
      <SelectContent>
        <SelectItem value="auto">{t('card.ice.auto', { state: projectIce ? t('card.ice.on') : t('card.ice.off') })}</SelectItem>
        <SelectItem value="on">{t('card.ice.on')}</SelectItem>
        <SelectItem value="off">{t('card.ice.off')}</SelectItem>
      </SelectContent>
    </Select>
  )
}

// Cancelar pede o motivo numa janela; sem motivo, o botão fica desligado.
// Com cards filhos abertos, pergunta se eles caem junto (marcado por padrão).
function CancelDialog({ card, openKids, open, onClose, onDone }: { card: Card; openKids: number; open: boolean; onClose: () => void; onDone: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [reason, setReason] = useState('')
  const [withKids, setWithKids] = useState(true)
  useEffect(() => {
    setReason('')
    setWithKids(true)
  }, [open, card.id])
  const why = reason.trim()
  const confirm = () => {
    if (!why) return
    api.cancel(card.id, why, ctx.via, () => {
      onClose()
      onDone()
    }, openKids > 0 && withKids)
  }
  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="bg-paper-3 sm:max-w-[480px]">
        <DialogHeader>
          <DialogTitle>{t('card.cancelTitle')}</DialogTitle>
          <DialogDescription className="truncate">{card.title}</DialogDescription>
        </DialogHeader>
        <form
          className="grid gap-5"
          onSubmit={(e) => {
            e.preventDefault()
            confirm()
          }}
        >
          <div className="grid gap-1.5">
            <Label htmlFor="motivo">{t('card.reasonLabel')}</Label>
            <Input id="motivo" autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder={t('card.reasonHint')} />
          </div>
          {openKids > 0 && (
            <div className="flex items-center gap-2">
              <Checkbox id="cancel-kids" checked={withKids} onCheckedChange={(v) => setWithKids(v === true)} />
              <Label htmlFor="cancel-kids">{t('n.openChildren', { count: openKids })}</Label>
            </div>
          )}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>
              {t('common.back')}
            </Button>
            <Button type="submit" variant="destructive" disabled={!why}>
              {t('card.confirmCancel')}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}

// Novo passo direto na lista: Enter salva e deixa o campo aberto para o próximo; Esc fecha.
function StepInput({ sol, className, onClose }: { sol: Solution; className?: string; onClose: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [title, setTitle] = useState('')
  const save = () => {
    const v = title.trim()
    if (!v) return onClose()
    api.updateSolution(sol.id, { steps_attributes: [{ title: v, position: sol.steps.length }] }, ctx.via, () => setTitle(''))
  }
  return (
    <Input
      autoFocus
      value={title}
      className={cn('h-8 w-auto bg-paper-3 text-sm', className)}
      placeholder={t('sol.stepHint')}
      aria-label={t('sol.stepNew', { title: sol.title })}
      onChange={(e) => setTitle(e.target.value)}
      onKeyDown={(e) => {
        if (e.key === 'Enter') {
          e.preventDefault()
          save()
        } else if (e.key === 'Escape') {
          e.stopPropagation()
          onClose()
        }
      }}
      onBlur={() => !title.trim() && onClose()}
    />
  )
}

