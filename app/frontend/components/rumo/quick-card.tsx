import { useEffect, useState, type KeyboardEvent } from 'react'
import { Check, ChevronLeft, Info, Plus } from 'lucide-react'
import type { Card, Scores } from '@/types'
import { api } from '@/lib/actions'
import { byRank, ideasOf, nota, scoreText, showsIdeas, pendings, solScore, type Pending, type QueueScope } from '@/lib/rumo'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '@/components/ui/dialog'
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { ScoreFields, missingScores, verdict } from './ice'
import { DateRange } from './bits'
import { PeoplePicker } from './person'
import { SubtaskTree, keepLocalEscape } from './card-parts'
import { MissingLinks, TextField, goToRequirement } from './card-drawer'
import { useProject } from './context'
import { Segmented } from './segmented'

const EMPTY: Scores & { title: string; evidence: string } = { title: '', ice: [0, 0, 0], reach: null, effort: null, urgency: null, riskReduction: null, moscow: null, evidence: '' }
const SECTIONS = ['problem', 'plan', 'execution', 'result'] as const

// scope: fila "Minhas" (só o que a pessoa resolve) ou "Todas".
export type QuickQueue = { pos: number; total: number; item: Pending; onNext: () => void; onPrev: () => void; scope: QueueScope; onScope: (v: QueueScope) => void }

// Abertura rápida do card: anotar ideias com as notas ICE e preencher o que a
// etapa pede (plano, entrega, resultado) sem abrir o card inteiro. Abre pelo "+"
// do quadro e da lista, quando o servidor recusa uma mudança de etapa e na fila
// "Resolver pendências" (com a faixa "N de M · motivo" e o botão Próxima).
export function QuickCard({ card, add = false, queue, onClose }: { card: Card | null; add?: boolean; queue?: QuickQueue; onClose: () => void }) {
  const ctx = useProject()
  const { t, locale, fmt } = ctx.i18n
  const [draft, setDraft] = useState(EMPTY)
  const [showEvidence, setShowEvidence] = useState(false)
  const [adding, setAdding] = useState(add)
  const [saving, setSaving] = useState(false)
  // Campos que faltavam quando o modal abriu: continuam à vista depois de preenchidos.
  const [asked, setAsked] = useState<Set<string>>(new Set())
  const openKey = card ? `${card.id}:${card.stage}` : ''
  useEffect(() => {
    setDraft(EMPTY)
    setShowEvidence(false)
    setAdding(add)
    setAsked(new Set(card ? card.requirements.filter((r) => !r.ok && r.field).map((r) => r.field!) : []))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [openKey, add])
  if (!card) return <Dialog open={false} />

  const c = card
  // Na fila, o histórico registra a origem "Pendências".
  const via = queue ? 'queue' : 'quick'
  // Priorização e permissões do projeto do card.
  const scope = ctx.scopeOf(c)
  const prio = scope.prio
  // Sem nota, nada de notas; no modo tarefas, subtarefas sem escolha e sem campos de etapa.
  const ice = c.scored
  const task = scope.flow === 'tasks'
  const skips = task || scope.lockMode !== 'strict'
  const dirty = !!draft.title.trim() || draft.ice.some(Boolean) || !!draft.reach || !!draft.effort || !!draft.urgency || !!draft.riskReduction || !!draft.moscow || !!draft.evidence.trim()
  // Ideia rápida salva só com o nome; as notas podem vir depois, com o time.
  const lacks = [!draft.title.trim() && t('sol.missingName')].filter(Boolean) as string[]
  const noScores = ice && draft.title.trim() && missingScores(draft, prio)
  const miss = c.requirements.filter((r) => !r.ok)
  const missing = (field: string) => miss.some((r) => r.field === field)
  const next = ctx.stage(c.stage + 1)
  const now = pendings([c], () => prio, ctx.today, () => ice)[0]
  const why = queue?.item ?? now
  // Na fila: a pendência que trouxe o card já foi resolvida (a ação veio daqui ou de outra tela).
  const resolved = !!queue && (!now || now.key !== queue.item.key)
  // Item do "falta": fecha o modal e leva ao campo no card ou abre a ideia/solução.
  const pick = (r: Card['requirements'][number]) => {
    if (document.querySelector(`[data-field="${r.field}"]`)) return goToRequirement(r, c, ctx.editSolution, prio)
    onClose()
    if (r.field) ctx.openCard(c.id)
    else goToRequirement(r, c, ctx.editSolution, prio)
  }
  // Ideias: nos problemas até o Planejamento; nas tarefas, só com a nota ligada no card.
  // Subtarefa (card filho): a pendência é o prazo; mostra responsável, datas e Finalizar
  // no lugar das ideias e dos campos de etapa.
  const child = !!c.parentId
  const parent = child ? ctx.project.cards.find((x) => x.id === c.parentId) : undefined
  const showIdeas = !child && showsIdeas(c)
  const sols = [...ideasOf(c)].sort(byRank(prio))
  const canAdd = c.canEdit && showIdeas
  const showForm = canAdd && (c.stage === 0 || adding)
  const f = (k: string) => t(`card.fields.${k}` as Key)
  const context = [queue && t('queue.pos', { pos: queue.pos, total: queue.total }), why ? t(`queue.why.${why.key}` as Key, { date: fmt(why.date) }) : ctx.stage(c.stage)].filter(Boolean).join(' · ')
  // Fila: j ou → passa para a próxima, k ou ← volta. Fora de campos e de menus abertos; as teclas
  // de diálogos abertos por cima (que chegam aqui pela árvore do React) ficam com eles.
  const keys = (e: KeyboardEvent) => {
    if (!queue || e.metaKey || e.ctrlKey || e.altKey || e.shiftKey) return
    const el = e.target as Element
    if (el.closest('input, textarea, select, [contenteditable], [role=menu], [role=listbox]')) return
    if (el.closest('[role=dialog]') !== e.currentTarget) return
    const arrow = e.key === 'ArrowRight' || e.key === 'ArrowLeft'
    // Setas já andam dentro de grupos de botões e sliders (Minhas/Todas, notas).
    if (arrow && el.closest('[role=group], [role=radiogroup], [role=slider]')) return
    const n = e.key === 'j' || e.key === 'ArrowRight' ? 1 : e.key === 'k' || e.key === 'ArrowLeft' ? -1 : 0
    if (!n) return
    e.preventDefault()
    if (n > 0) queue.onNext()
    else queue.onPrev()
  }

  const save = () => {
    setSaving(true)
    api.createSolution(c.id, { title: draft.title, impact: draft.ice[0], confidence: draft.ice[1], ease: draft.ice[2], reach: draft.reach, effort: draft.effort, urgency: draft.urgency, risk_reduction: draft.riskReduction, moscow: draft.moscow, evidence: draft.evidence }, via, () => {
      setDraft(EMPTY)
      setShowEvidence(false)
    })
    // O retorno do servidor chega pelo Inertia; aqui só libera o botão.
    setTimeout(() => setSaving(false), 400)
  }
  const advance = () => {
    api.move(c.id, c.stage + 1, via)
    if (queue) queue.onNext()
    else onClose()
  }

  const areaField = (field: 'area_id' | 'exec_area_id', value: number | null, label: string) => (
    <div className="grid gap-1.5" data-field={field}>
      <Label className={cn(missing(field) && 'text-danger-2')}>{label}</Label>
      <Select value={value ? String(value) : ''} onValueChange={(v) => api.updateCard(c.id, { [field]: v }, via)} disabled={!c.canEdit}>
        <SelectTrigger className="w-full bg-paper-3" aria-label={label} aria-invalid={missing(field) || undefined}>
          <SelectValue placeholder={t('common.chooseArea')} />
        </SelectTrigger>
        <SelectContent>
          {ctx.project.areas.map((a) => (
            <SelectItem key={a.id} value={String(a.id)}>
              {a.name}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  )
  const measure = (
    <div className="grid gap-1.5" data-field="measure_end">
      <Label className={cn((missing('measure_start') || missing('measure_end')) && 'text-danger-2')}>{f('measure')}</Label>
      <div className="flex h-9 items-center">
        <DateRange name={f('measure')} start={c.measureStart} end={c.measureEnd} need={missing('measure_end')} onChange={c.canEdit ? (a, b) => api.updateCard(c.id, { measure_start: a, measure_end: b }, via) : undefined} />
      </div>
    </div>
  )

  // Campos de cada etapa, como no protótipo (quickFor).
  const fields = task || child ? null :
    c.stage === 0 ? (
      (asked.has('impact') || asked.has('area_id')) && (
        <>
          {asked.has('impact') && <TextField id="q-impact" label={f('impact')} field="impact" value={c.impact} card={c} missing={missing('impact')} via={via} />}
          {asked.has('area_id') && areaField('area_id', c.areaId, f('area'))}
        </>
      )
    ) : c.stage === 1 ? (
      <>
        <div className="grid gap-3 sm:grid-cols-2">
          <div className="grid gap-1.5" data-field="owner_id">
            <Label className={cn(missing('owner_id') && 'text-danger-2')}>{f('owner')}</Label>
            <div className="flex h-9 items-center gap-2">
              <PeoplePicker members={ctx.project.members} value={c.ownerId ? [c.ownerId] : []} multiple={false} need={missing('owner_id')} disabled={!c.canEdit} label={f('owner')} onChange={(ids) => api.updateCard(c.id, { owner_id: ids[0] ?? null }, via)} />
              <span className="text-sm text-ink-3">{c.ownerId ? ctx.members.get(c.ownerId)?.name : f('ownerHint')}</span>
            </div>
          </div>
          {areaField('exec_area_id', c.execAreaId, f('exec'))}
        </div>
        <TextField id="q-kpi" label={f('kpi')} hint={f('kpiHint')} field="kpi" value={c.kpi} card={c} missing={missing('kpi')} via={via} />
        <div className="grid gap-3 sm:grid-cols-2">
          <TextField id="q-goal" label={f('goal')} hint={f('goalHint')} field="goal" value={c.goal} card={c} missing={missing('goal')} via={via} />
          {measure}
        </div>
      </>
    ) : c.stage === 2 ? (
      <>
        <TextField id="q-delivery" label={f('delivery')} hint={f('deliveryHint')} field="delivery" value={c.delivery} card={c} multiline missing={missing('delivery')} via={via} />
        {asked.has('measure_end') && measure}
      </>
    ) : c.stage === 3 ? (
      <>
        <div className="grid gap-3 sm:grid-cols-2">
          <TextField id="q-real" label={f('real')} hint={c.goal ? `${f('realHint')} · ${f('goal')}: ${c.goal}` : f('realHint')} field="result_real" value={c.resultReal} card={c} missing={missing('result_real')} via={via} />
          <div className="grid gap-1.5" data-field="hit">
            <span className={cn('text-sm font-medium', missing('hit') && 'text-danger-2')}>{f('hit')}</span>
            <div className="flex flex-wrap gap-2" role="radiogroup" aria-label={f('hit')}>
              {(['hit', 'missed'] as const).map((h) => (
                <Button key={h} role="radio" aria-checked={c.hit === h} variant={c.hit === h ? 'default' : 'outline'} disabled={!c.canEdit} onClick={() => api.updateCard(c.id, { hit: c.hit === h ? '' : h }, via)}>
                  {t(`hits.${h}`)}
                </Button>
              ))}
            </div>
          </div>
        </div>
        <TextField id="q-learned" label={f('learned')} hint={f('learnedHint')} field="learned" value={c.learned} card={c} multiline via={via} />
      </>
    ) : null

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[92vh] gap-0 overflow-y-auto bg-paper p-0 sm:max-w-[720px]" onEscapeKeyDown={keepLocalEscape} onKeyDown={keys}>
        <div className="px-4 pt-6 pb-4 sm:px-6">
          <div className="mb-1 flex flex-wrap items-center justify-between gap-2 pr-8">
            <p className={cn('flex flex-wrap items-center gap-x-2 text-sm', why ? 'text-brand' : 'text-muted-foreground')} role={queue ? 'status' : undefined}>
              <span>{context}</span>
              {resolved && (
                <span className="inline-flex items-center gap-1 font-medium text-ok-fg">
                  <Check className="size-4" aria-hidden="true" /> {t('queue.resolved')}
                </span>
              )}
            </p>
            {queue && <Segmented<QueueScope> value={queue.scope} label={t('queue.scope')} options={[['mine', t('queue.mine')], ['all', t('queue.all')]]} onChange={queue.onScope} />}
          </div>
          <DialogTitle className="text-xl leading-snug font-semibold">{c.title}</DialogTitle>
          <DialogDescription className="sr-only">{ctx.stage(c.stage)}</DialogDescription>
        </div>

        {child && (
          <section className="grid gap-3 px-4 pb-4 sm:px-6" aria-label={t('card.kids.parent')}>
            {parent && <p className="text-sm text-muted-foreground">{t('card.kids.parent')} {parent.title}</p>}
            <div className="flex flex-wrap items-center gap-3">
              <PeoplePicker members={ctx.project.members} value={c.ownerId ? [c.ownerId] : []} multiple={false} need disabled={!c.canEdit} label={f('owner')} onChange={(ids) => api.updateCard(c.id, { owner_id: ids[0] ?? null }, via)} />
              <DateRange start={c.startsOn} end={c.dueDate} late={!!c.dueDate && c.dueDate < ctx.today && c.stage < 4} need onChange={c.canEdit ? (a, b) => api.updateCard(c.id, { starts_on: a, due_date: b }, via) : undefined} />
              {c.canEdit && c.stage < 4 && (
                <Button variant="outline" size="sm" onClick={() => api.check(c.id, true, via)}>
                  <Check /> {t('card.kids.finish', { title: c.title })}
                </Button>
              )}
            </div>
          </section>
        )}

        {/* Subtarefas (a ideia usada vira uma): nas tarefas sempre; nos problemas, a partir do Planejamento. */}
        {(task || c.stage >= 1) && (
          <section className="grid gap-6 px-4 pb-2 sm:px-6">
            <SubtaskTree card={c} via={via} autoFocus={add && !showIdeas} />
          </section>
        )}

        {showIdeas && (
          <section className="px-4 sm:px-6">
            <div className="mb-3 flex items-center justify-between gap-2">
              <h3 className="text-base font-semibold">{t('card.ideas')}</h3>
              {canAdd && !showForm && (
                <Button variant="outline" size="sm" onClick={() => setAdding(true)}>
                  <Plus /> {t('sol.newIdea')}
                </Button>
              )}
            </div>
            {showForm && (
              <div className="grid gap-4 rounded-xl border bg-paper-3 p-4 sm:p-5">
                <div className="grid gap-1.5">
                  <Label htmlFor="quick-title">{t('sol.newIdea')}</Label>
                  <Input id="quick-title" autoFocus={add || adding} placeholder={t('sol.titlePlaceholder')} value={draft.title} onChange={(e) => setDraft({ ...draft, title: e.target.value })} />
                </div>
                {ice && <ScoreFields value={draft} onChange={(v) => setDraft({ ...draft, ice: v.ice, reach: v.reach, effort: v.effort, urgency: v.urgency, riskReduction: v.riskReduction, moscow: v.moscow })} prio={prio} names={scope.iceNames} />}
                {!ice ? null : showEvidence ? (
                  <div className="grid gap-1.5">
                    <Label htmlFor="quick-ev">{t('sol.evidence')}</Label>
                    <Input id="quick-ev" placeholder={t('sol.evidenceHint')} value={draft.evidence} onChange={(e) => setDraft({ ...draft, evidence: e.target.value })} />
                  </div>
                ) : (
                  <button type="button" className="justify-self-start text-sm text-muted-foreground hover:text-ink hover:underline" onClick={() => setShowEvidence(true)}>
                    {t('quick.evidence')}
                  </button>
                )}
                <div className="flex flex-wrap items-center gap-3">
                  <span className="min-w-0 flex-1 basis-full text-sm text-muted-foreground sm:basis-0">{lacks.length ? t('quick.missing', { list: lacks.join(', ') }) : noScores ? t('quick.scoreLater') : ''}</span>
                  <Button variant="ghost" disabled={!dirty && c.stage === 0} onClick={() => { setDraft(EMPTY); if (c.stage > 0) setAdding(false) }}>
                    {t('quick.discard')}
                  </Button>
                  <Button disabled={lacks.length > 0 || saving} onClick={save}>
                    {t('quick.saveIdea')}
                  </Button>
                </div>
              </div>
            )}

            <ul className="divide-y">
              {sols.map((s) => {
                const sc = solScore(s, prio)
                return (
                  <li key={s.id} className="flex items-center gap-4 py-3">
                    {ice && <span className={cn('w-14 shrink-0 font-editorial text-[32px] leading-none tabular-nums', !sc && 'text-muted-2')}>{nota(sc, prio, locale)}</span>}
                    <button type="button" className="min-w-0 flex-1 text-left" onClick={() => ctx.editSolution(c, s)}>
                      <span className="block truncate text-[15px] font-medium">{s.title}</span>
                      {ice && <span className="block truncate text-sm text-muted-foreground">{verdict(ctx.i18n, s, prio)}</span>}
                    </button>
                    {ice && sc > 0 && (
                      <Tooltip>
                        <TooltipTrigger asChild>
                          <button type="button" className="inline-flex size-8 items-center justify-center rounded-full text-muted-foreground hover:text-ink" aria-label={scoreText(s, prio, locale)}>
                            <Info className="size-4" aria-hidden="true" />
                          </button>
                        </TooltipTrigger>
                        <TooltipContent>{scoreText(s, prio, locale)}{s.evidence ? ` · ${s.evidence}` : ''}</TooltipContent>
                      </Tooltip>
                    )}
                    {c.canEdit && scope.permission.canCreate && (
                      <Button variant="outline" size="sm" onClick={() => api.useIdea(s.id, via)} aria-label={t('sol.useNamed', { title: s.title })}>
                        {t('sol.use')}
                      </Button>
                    )}
                  </li>
                )
              })}
            </ul>
          </section>
        )}

        {fields && (
          <section className="grid gap-4 px-4 pt-4 pb-2 sm:px-6" aria-label={t(`card.sections.${SECTIONS[c.stage]}` as Key)}>
            <h3 className="text-base font-semibold">{t(`card.sections.${SECTIONS[c.stage]}` as Key)}</h3>
            {fields}
          </section>
        )}

        <div className="mt-2 grid gap-3 border-t px-4 py-4 sm:px-6">
          {(dirty || (!child && c.stage < 4 && miss.length > 0)) && (
            <p className="text-sm text-muted-foreground">
              {dirty ? t('quick.saveFirst') : <>{t('card.toGo', { stage: next })} <MissingLinks card={c} miss={miss} onPick={pick} />.</>}
            </p>
          )}
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex items-center gap-3">
              <Button variant="ghost" onClick={() => { onClose(); ctx.openCard(c.id) }}>
                {t('quick.seeCard')}
              </Button>
              {queue && <span className="hidden text-xs text-muted-foreground md:inline">{t('queue.keys')}</span>}
            </div>
            <div className="flex flex-wrap gap-2">
              {queue && queue.pos > 1 && (
                <Button variant="ghost" onClick={queue.onPrev} aria-keyshortcuts="k ArrowLeft">
                  <ChevronLeft /> {t('queue.prev')}
                </Button>
              )}
              {/* Resolvida: Próxima em destaque; ainda pendente: Pular (fica na fila para depois). */}
              {queue && (
                <Button variant={resolved ? 'default' : 'outline'} onClick={queue.onNext} aria-keyshortcuts="j ArrowRight">
                  {queue.pos >= queue.total ? t('queue.finish') : resolved ? t('queue.next') : t('queue.skip')}
                </Button>
              )}
              {c.canMove && c.stage < 4 && !child && (
                <Button disabled={dirty || (miss.length > 0 && !skips)} onClick={advance}>
                  {t('card.goTo', { stage: next })}
                </Button>
              )}
            </div>
          </div>
        </div>
      </DialogContent>
    </Dialog>
  )
}
