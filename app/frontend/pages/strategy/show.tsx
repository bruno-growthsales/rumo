import { useState, type ReactNode } from 'react'
import { Head, Link, usePage } from '@inertiajs/react'
import { AlertTriangle, ArrowLeft, Link2, Pencil, Plus, X } from 'lucide-react'
import { AppShell } from '@/layouts/app-shell'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Command, CommandEmpty, CommandInput, CommandItem, CommandList } from '@/components/ui/command'
import {
  ConfirmButton, FormErrors, InlineText, MetricChart, MetricNumbers, ProgressBar, ProposalButtons, ProposedBadge, StatusBadge, fmtYear, go, strategyLogText, todayIso, useNum,
} from '@/components/rumo/strategy'
import { viaText } from '@/components/rumo/log-text'
import { send } from '@/lib/actions'
import { JourneyTimeline } from '@/components/rumo/journey'
import { useI18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import type { Journey, MetricPanel, ObjectivePanel, ObjectiveStatus } from '@/types'

type Ref = { id: number; name: string }
type CardRef = { id: number; title: string; projectName: string }
type Props = { objective: ObjectivePanel; journey: Journey; canEdit: boolean; pillars: Ref[]; people: Ref[]; cards: CardRef[]; projectId: number; allProjects?: boolean }

const STATUSES: ObjectiveStatus[] = ['on_track', 'at_risk', 'off_track', 'done']
const field = 'h-9 rounded-lg border border-line-3 bg-paper px-2 text-sm'

export default function ObjectiveShow({ objective: o, journey, canEdit, pillars, people, cards, projectId, allProjects }: Props) {
  const i18n = useI18n()
  const { t } = i18n
  const save = (data: Record<string, unknown>) => go('patch', `/metas/${o.id}`, { objective: data })
  const children = (id: number | null) => o.metrics.filter((m) => m.parentId === id)
  const [adding, setAdding] = useState(false)
  const pct = Math.round((o.progress ?? 0) * 100)
  // O dono do objetivo também lança leituras, mesmo sem editar as metas.
  const canRecord = canEdit || o.owner?.id === usePage().props.auth?.user.id
  return (
    <AppShell projectId={projectId} all={!!allProjects} tab="metas">
      <Head title={o.title} />
      <Link href="/metas" className="mb-3 inline-flex items-center gap-1 text-sm text-ink-3 hover:text-ink">
        <ArrowLeft className="size-4" aria-hidden="true" /> {t('strategy.objective.back')}
      </Link>
      <header className="mb-6 grid gap-3">
        <div className="flex flex-wrap items-center gap-3">
          <h1 className="min-w-0 flex-1 text-[22px] leading-tight font-semibold tracking-[-0.02em] md:text-2xl">
            <InlineText value={o.title} label={t('strategy.objective.titleLabel')} editable={canEdit} onSave={(title) => save({ title })} className="w-full" />
          </h1>
          {o.proposed && (
            <>
              <ProposedBadge />
              <ProposalButtons kind="objective" id={o.id} />
            </>
          )}
          {!canEdit && <StatusBadge status={o.status} />}
        </div>
        {canEdit ? (
          <div className="flex flex-wrap items-end gap-3">
            <Labeled id="o-status" label={t('strategy.objective.status')}>
              <select id="o-status" className={field} value={o.status} onChange={(e) => save({ status: e.target.value })}>
                {STATUSES.map((s) => (
                  <option key={s} value={s}>{t(`strategy.status.${s}` as Key)}</option>
                ))}
              </select>
            </Labeled>
            <Labeled id="o-owner" label={t('strategy.objective.owner')}>
              <select id="o-owner" className={field} value={o.owner?.id ?? ''} onChange={(e) => save({ owner_id: e.target.value })}>
                <option value="">{t('strategy.objective.noOwner')}</option>
                {people.map((p) => (
                  <option key={p.id} value={p.id}>{p.name}</option>
                ))}
              </select>
            </Labeled>
            <Labeled id="o-pillar" label={t('strategy.objective.pillar')}>
              <select id="o-pillar" className={field} value={o.pillar?.id ?? ''} onChange={(e) => save({ pillar_id: e.target.value })}>
                <option value="">{t('strategy.pillar.none')}</option>
                {pillars.map((p) => (
                  <option key={p.id} value={p.id}>{p.name}</option>
                ))}
              </select>
            </Labeled>
            <Labeled id="o-due" label={t('strategy.objective.due')}>
              <input id="o-due" type="date" className={field} value={o.dueOn ?? ''} onChange={(e) => save({ due_on: e.target.value })} />
            </Labeled>
          </div>
        ) : (
          <p className="flex flex-wrap gap-x-4 text-sm text-ink-3">
            <span>{o.pillar?.name ?? t('strategy.pillar.none')}</span>
            <span>{o.owner?.name ?? t('strategy.objective.noOwner')}</span>
            <span>{o.dueOn ? fmtYear(i18n, o.dueOn) : t('strategy.objective.noDue')}</span>
          </p>
        )}
        {o.progress !== null && (
          <div className="flex max-w-xl items-center gap-3">
            <ProgressBar value={o.progress} label={t('strategy.objective.progress', { pct })} />
            <span className="shrink-0 text-sm tabular-nums text-ink-3" title={t('strategy.objective.progressHint')}>{t('strategy.objective.progress', { pct })}</span>
          </div>
        )}
      </header>

      {o.idleLevers.length > 0 && (
        // Aviso, não erro: o vermelho fica para atraso. Tom de alerta da paleta.
        <aside className="mb-6 rounded-xl bg-warn-50 px-4 py-3" aria-labelledby="ociosas">
          <h2 id="ociosas" className="flex items-center gap-1.5 text-sm font-semibold text-warn-fg">
            <AlertTriangle className="size-4" aria-hidden="true" /> {t('strategy.idle.title')}
          </h2>
          <p className="mt-0.5 text-xs text-ink-3">{t('strategy.idle.hint')}</p>
          <ul className="mt-2 flex flex-wrap gap-2 text-sm">
            {o.idleLevers.map((m) => (
              <li key={m.id}>
                <a href={`#metrica-${m.id}`} className="underline-offset-2 hover:underline">{m.name}</a>
              </li>
            ))}
          </ul>
        </aside>
      )}

      <section aria-labelledby="metricas" className="grid gap-4">
        <h2 id="metricas" className="text-lg font-semibold tracking-tight">{t('strategy.metric.title')}</h2>
        {!o.metrics.length && <p className="text-sm text-muted-foreground">{t('strategy.metric.empty')}</p>}
        {children(null).map((m) => (
          <MetricBlock key={m.id} m={m} objectiveId={o.id} childrenOf={children} canEdit={canEdit} canRecord={canRecord} cards={cards} />
        ))}
        {canEdit &&
          (adding ? (
            <MetricForm objectiveId={o.id} onDone={() => setAdding(false)} />
          ) : (
            <Button variant="outline" className="h-9 w-fit" onClick={() => setAdding(true)}>
              <Plus aria-hidden="true" /> {t('strategy.metric.add')}
            </Button>
          ))}
      </section>

      <JourneyTimeline journey={journey} />

      <History o={o} />

      {canEdit && (
        <div className="mt-8 border-t border-line pt-4">
          <ConfirmButton showLabel label={t('strategy.objective.remove')} confirm={t('strategy.objective.removeConfirm')} onConfirm={() => go('delete', `/metas/${o.id}`)} />
        </div>
      )}
    </AppShell>
  )
}

function Labeled({ id, label, children }: { id: string; label: string; children: ReactNode }) {
  return (
    <div className="grid gap-1">
      <Label htmlFor={id} className="text-xs text-ink-3">{label}</Label>
      {children}
    </div>
  )
}

// Métrica principal (cartão grande) ou alavanca (dentro da mãe), com as filhas abaixo.
function MetricBlock({ m, objectiveId, childrenOf, canEdit, canRecord, cards, lever = false }: { m: MetricPanel; objectiveId: number; childrenOf: (id: number) => MetricPanel[]; canEdit: boolean; canRecord: boolean; cards: CardRef[]; lever?: boolean }) {
  const i18n = useI18n()
  const { t } = i18n
  const { num } = useNum()
  const [editing, setEditing] = useState(false)
  const [addingLever, setAddingLever] = useState(false)
  const levers = childrenOf(m.id)
  return (
    // Alavanca fica dentro da métrica mãe só com um fio em cima, sem caixa dentro de caixa.
    <article id={`metrica-${m.id}`} aria-label={m.name} className={cn('grid gap-4', lever ? 'border-t border-line pt-4' : 'rounded-xl border border-line bg-paper-3 p-4 md:p-5')}>
      <div className="flex flex-wrap items-center gap-2">
        <h3 className={cn('min-w-0 flex-1 font-semibold', lever ? 'text-sm' : 'text-base')}>{m.name}</h3>
        {m.proposed && (
          <>
            <ProposedBadge />
            {canEdit && <ProposalButtons kind="metric" id={m.id} />}
          </>
        )}
        {canEdit && (
          <>
            <Button variant="ghost" size="sm" className="h-7 text-muted-foreground" onClick={() => setEditing(!editing)} aria-label={t('strategy.metric.edit', { name: m.name })}>
              <Pencil aria-hidden="true" />
            </Button>
            <ConfirmButton label={t('strategy.metric.remove', { name: m.name })} confirm={t('common.confirmRemove')} onConfirm={() => go('delete', `/metas/metricas/${m.id}`)} />
          </>
        )}
      </div>
      {editing && <MetricForm objectiveId={objectiveId} metric={m} onDone={() => setEditing(false)} />}
      <p className="flex flex-wrap items-baseline gap-x-2">
        <span className={cn('font-bold tabular-nums', lever ? 'text-xl' : 'text-3xl tracking-tight')}>{num(m.currentValue, m.unit)}</span>
        <span className="text-sm text-ink-3">
          {t('strategy.metric.path', { start: num(m.startValue), target: num(m.targetValue, m.unit) })}
          {m.dueOn && ` · ${t('strategy.metric.due')} ${fmtYear(i18n, m.dueOn)}`}
          {m.direction === 'down' && ` · ${t('strategy.metric.down')}`}
        </span>
      </p>
      {/* O percentual conta da partida ao alvo: 410 partindo de 320 rumo a 1.000 é 13% do caminho. */}
      <div className="flex max-w-xl items-center gap-3">
        <ProgressBar value={m.progress} label={t('strategy.objective.progress', { pct: Math.round(m.progress * 100) })} />
        <span className="shrink-0 text-xs tabular-nums text-ink-3">{t('strategy.objective.progress', { pct: Math.round(m.progress * 100) })}</span>
      </div>
      <MetricNumbers m={m} compact={lever} />
      {!lever && <MetricChart m={m} />}
      {m.lastReadOn && <p className="text-xs text-ink-3">{t('strategy.reading.last', { date: fmtYear(i18n, m.lastReadOn) })}</p>}
      {canRecord && <ReadingForm m={m} />}
      {(lever || m.initiatives.length > 0) && <Initiatives m={m} canEdit={canEdit} cards={cards} />}
      {(levers.length > 0 || canEdit) && (
        <div className="grid gap-3">
          {levers.length > 0 && <h4 className="text-xs font-semibold tracking-wide text-ink-3 uppercase">{t('strategy.metric.levers')}</h4>}
          {levers.map((c) => (
            <MetricBlock key={c.id} m={c} objectiveId={objectiveId} childrenOf={childrenOf} canEdit={canEdit} canRecord={canRecord} cards={cards} lever />
          ))}
          {canEdit &&
            (addingLever ? (
              <MetricForm objectiveId={objectiveId} parentId={m.id} onDone={() => setAddingLever(false)} />
            ) : (
              <Button variant="ghost" size="sm" className="h-8 w-fit" onClick={() => setAddingLever(true)}>
                <Plus aria-hidden="true" /> {t('strategy.metric.addLever')}
              </Button>
            ))}
        </div>
      )}
    </article>
  )
}

// Leitura recusada (data no futuro, valor inválido) mostra o motivo aqui; antes sumia calada e
// a tela seguia com "Nenhuma leitura ainda".
function ReadingForm({ m }: { m: MetricPanel }) {
  const { t } = useI18n()
  const [value, setValue] = useState('')
  const [date, setDate] = useState(todayIso())
  const [error, setError] = useState<string | null>(null)
  const saved = () => {
    setValue('')
    setError(null)
  }
  return (
    <form
      className="flex flex-wrap items-end gap-2"
      aria-label={`${t('strategy.reading.record')}: ${m.name}`}
      onSubmit={(e) => {
        e.preventDefault()
        if (!value.trim()) return
        send('post', `/metas/metricas/${m.id}/leituras`, { reading: { value, read_on: date } }, { via: 'strategy', onSuccess: saved, onError: (errs) => setError(Object.values(errs)[0] ?? null) })
      }}
    >
      <Labeled id={`r-v-${m.id}`} label={t('strategy.reading.value')}>
        <Input id={`r-v-${m.id}`} type="number" step="any" inputMode="decimal" value={value} onChange={(e) => setValue(e.target.value)} className="h-9 w-32 bg-paper" />
      </Labeled>
      <Labeled id={`r-d-${m.id}`} label={t('strategy.reading.date')}>
        <input id={`r-d-${m.id}`} type="date" max={todayIso()} className={field} value={date} onChange={(e) => setDate(e.target.value)} />
      </Labeled>
      <Button type="submit" variant="outline" className="h-9" disabled={!value.trim()}>
        {t('strategy.reading.save')}
      </Button>
      {error && <p role="alert" className="w-full text-xs text-danger-2">{error}</p>}
      <p className="w-full text-xs text-ink-3">{t('strategy.reading.hint')}</p>
    </form>
  )
}

// Cards que prometem mover a métrica. Ligar abre uma busca entre os cards abertos da pessoa.
function Initiatives({ m, canEdit, cards }: { m: MetricPanel; canEdit: boolean; cards: CardRef[] }) {
  const { t } = useI18n()
  const [open, setOpen] = useState(false)
  const linked = new Set(m.initiatives.map((i) => i.cardId))
  return (
    <div className="grid gap-2">
      <h4 className="text-xs font-semibold tracking-wide text-ink-3 uppercase">{t('strategy.initiative.title')}</h4>
      {!m.initiatives.length && !m.hiddenInitiatives && <p className="text-sm text-warn-fg">{t('strategy.initiative.none')}</p>}
      <ul className="grid gap-1">
        {m.initiatives.map((i) => (
          <li key={i.linkId} className="flex flex-wrap items-center gap-2 text-sm">
            <Link href={`/projects/${i.project.id}?card=${i.cardId}`} className="min-w-0 hover:underline">{i.title}</Link>
            <span className="text-xs text-ink-3">{i.project.name} · {i.stageName}</span>
            {i.proposed && (
              <>
                <ProposedBadge />
                {canEdit && <ProposalButtons kind="link" id={i.linkId} />}
              </>
            )}
            {canEdit && !i.proposed && (
              <Button variant="ghost" size="sm" className="h-7 text-muted-foreground" aria-label={t('strategy.initiative.unlink', { title: i.title })} onClick={() => go('delete', `/metas/iniciativas/${i.linkId}`)}>
                <X aria-hidden="true" />
              </Button>
            )}
          </li>
        ))}
      </ul>
      {m.hiddenInitiatives > 0 && <p className="text-xs text-ink-3">{t('strategy.initiative.hidden', { count: m.hiddenInitiatives })}</p>}
      {canEdit && (
        <Popover open={open} onOpenChange={setOpen}>
          <PopoverTrigger asChild>
            <Button variant="ghost" size="sm" className="h-8 w-fit">
              <Link2 aria-hidden="true" /> {t('strategy.initiative.link')}
            </Button>
          </PopoverTrigger>
          <PopoverContent className="w-80 p-0" align="start">
            <Command>
              <CommandInput placeholder={t('strategy.initiative.pick')} />
              <CommandList>
                <CommandEmpty>{t('common.nothingFound')}</CommandEmpty>
                {cards.filter((c) => !linked.has(c.id)).map((c) => (
                  <CommandItem key={c.id} value={`${c.title} ${c.projectName} #${c.id}`} onSelect={() => go('post', '/metas/iniciativas', { card_id: c.id, metric_id: m.id }, () => setOpen(false))}>
                    <span className="min-w-0 flex-1 truncate">{c.title}</span>
                    <span className="text-xs text-muted-foreground">{c.projectName}</span>
                  </CommandItem>
                ))}
              </CommandList>
            </Command>
          </PopoverContent>
        </Popover>
      )}
    </div>
  )
}

// Criar métrica (ou alavanca, com parentId) e editar uma existente.
function MetricForm({ objectiveId, parentId, metric, onDone }: { objectiveId: number; parentId?: number; metric?: MetricPanel; onDone: () => void }) {
  const { t } = useI18n()
  const [f, setF] = useState({
    name: metric?.name ?? '',
    unit: metric?.unit ?? '',
    start_value: metric ? String(metric.startValue) : '',
    target_value: metric ? String(metric.targetValue) : '',
    start_on: metric?.startOn ?? todayIso(),
    due_on: metric?.dueOn ?? '',
    direction: metric?.direction ?? 'up',
  })
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value })
  const key = metric ? `e${metric.id}` : parentId ? `p${parentId}` : 'n'
  const submit = () => {
    if (metric) go('patch', `/metas/metricas/${metric.id}`, { metric: f }, onDone)
    else go('post', '/metas/metricas', { metric: { ...f, objective_id: objectiveId, parent_id: parentId ?? '' } }, onDone)
  }
  return (
    <form
      className="grid gap-3 rounded-lg border border-line-3 bg-paper p-3"
      aria-label={metric ? t('strategy.metric.edit', { name: metric.name }) : parentId ? t('strategy.metric.addLever') : t('strategy.metric.add')}
      onSubmit={(e) => {
        e.preventDefault()
        submit()
      }}
    >
      <div className="grid gap-3 sm:grid-cols-[2fr_1fr]">
        <Labeled id={`${key}-name`} label={t('strategy.metric.name')}>
          <Input id={`${key}-name`} required autoFocus value={f.name} onChange={set('name')} placeholder={t('strategy.metric.nameHint')} className="h-9" />
        </Labeled>
        <Labeled id={`${key}-unit`} label={t('strategy.metric.unit')}>
          <Input id={`${key}-unit`} value={f.unit} onChange={set('unit')} placeholder={t('strategy.metric.unitHint')} className="h-9" />
        </Labeled>
      </div>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-5">
        <Labeled id={`${key}-start`} label={t('strategy.metric.start')}>
          <Input id={`${key}-start`} type="number" step="any" value={f.start_value} onChange={set('start_value')} className="h-9" />
        </Labeled>
        <Labeled id={`${key}-target`} label={t('strategy.metric.target')}>
          <Input id={`${key}-target`} type="number" step="any" required value={f.target_value} onChange={set('target_value')} className="h-9" />
        </Labeled>
        <Labeled id={`${key}-since`} label={t('strategy.metric.startOn')}>
          <input id={`${key}-since`} type="date" className={field} value={f.start_on} onChange={set('start_on')} />
        </Labeled>
        <Labeled id={`${key}-due`} label={t('strategy.metric.due')}>
          <input id={`${key}-due`} type="date" className={field} value={f.due_on} onChange={set('due_on')} />
        </Labeled>
        <Labeled id={`${key}-dir`} label={t('strategy.metric.direction')}>
          <select id={`${key}-dir`} className={field} value={f.direction} onChange={set('direction')}>
            <option value="up">{t('strategy.metric.up')}</option>
            <option value="down">{t('strategy.metric.down')}</option>
          </select>
        </Labeled>
      </div>
      <FormErrors />
      <div className="flex gap-2">
        <Button type="submit" className="h-9">{t('common.save')}</Button>
        <Button type="button" variant="ghost" className="h-9" onClick={onDone}>{t('common.cancel')}</Button>
      </div>
    </form>
  )
}

function History({ o }: { o: ObjectivePanel }) {
  const i18n = useI18n()
  const { t } = i18n
  return (
    <section aria-labelledby="historico" className="mt-8 grid gap-2">
      <h2 id="historico" className="text-lg font-semibold tracking-tight">{t('strategy.history.title')}</h2>
      {!o.history.length && <p className="text-sm text-muted-foreground">{t('strategy.history.empty')}</p>}
      <ol className="grid gap-1.5 text-sm">
        {o.history.map((e) => {
          const { label, from, to } = strategyLogText(i18n, e)
          return (
            <li key={e.seq} className="flex flex-wrap gap-x-2 text-ink-2">
              <span className="text-xs text-ink-3 tabular-nums">{fmtYear(i18n, e.at.slice(0, 10))}</span>
              <span className="font-medium">{label}</span>
              {e.label && <span className="text-ink-3">{e.label}</span>}
              {(from || to) && <span>{from ? `${from} → ${to || t('log.empty')}` : to}</span>}
              <span className="text-xs text-ink-3">· {e.by} · {viaText(i18n, e.via)}</span>
            </li>
          )
        })}
      </ol>
    </section>
  )
}
