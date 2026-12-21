import { useState } from 'react'
import { Head, Link } from '@inertiajs/react'
import { Plus, Sparkles } from 'lucide-react'
import { AppShell, PageHeading } from '@/layouts/app-shell'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Empty } from '@/components/rumo/bits'
import { ConfirmButton, FormErrors, InlineText, ProgressBar, ProposedBadge, StatusBadge, fmtYear, go, useNum } from '@/components/rumo/strategy'
import { useI18n } from '@/lib/i18n'
import type { ObjectiveBrief, StrategyOverview } from '@/types'

type Props = { strategy: StrategyOverview; projectId: number; allProjects?: boolean }

export default function StrategyIndex({ strategy, projectId, allProjects }: Props) {
  const { t } = useI18n()
  const { canEdit, pillars, withoutPillar, pendingBatches } = strategy
  const empty = !pillars.length && !withoutPillar.length
  return (
    <AppShell projectId={projectId} all={!!allProjects} tab="metas">
      <Head title={t('strategy.title')} />
      <PageHeading question={t('strategy.title')} answer={t('strategy.subtitle')} help={canEdit ? undefined : t('strategy.readOnly')} />
      {canEdit && pendingBatches.length > 0 && <Batches batches={pendingBatches} />}
      {empty && <Empty>{canEdit ? t('strategy.emptyEdit') : t('strategy.empty')}</Empty>}
      <div className="grid gap-8">
        {pillars.map((p) => (
          <section key={p.id} aria-labelledby={`pilar-${p.id}`} className="grid gap-3">
            <div className="flex items-center gap-2">
              <h2 id={`pilar-${p.id}`} className="text-lg font-semibold tracking-tight">
                <InlineText value={p.name} label={t('strategy.pillar.rename', { name: p.name })} editable={canEdit} onSave={(name) => go('patch', `/metas/pilares/${p.id}`, { pillar: { name } })} />
              </h2>
              {canEdit && <ConfirmButton label={t('strategy.pillar.remove', { name: p.name })} confirm={t('common.confirmRemove')} onConfirm={() => go('delete', `/metas/pilares/${p.id}`)} />}
            </div>
            <Objectives list={p.objectives} />
            {canEdit && <NewObjective pillarId={p.id} pillarName={p.name} />}
          </section>
        ))}
        {withoutPillar.length > 0 && (
          <section aria-labelledby="sem-pilar" className="grid gap-3">
            <h2 id="sem-pilar" className="text-lg font-semibold tracking-tight text-ink-3">
              {t('strategy.pillar.none')}
            </h2>
            <Objectives list={withoutPillar} />
          </section>
        )}
        {canEdit && <NewPillar />}
      </div>
    </AppShell>
  )
}

function Objectives({ list }: { list: ObjectiveBrief[] }) {
  if (!list.length) return null
  return (
    <ul className="grid gap-2">
      {list.map((o) => (
        <ObjectiveRow key={o.id} o={o} />
      ))}
    </ul>
  )
}

function ObjectiveRow({ o }: { o: ObjectiveBrief }) {
  const i18n = useI18n()
  const { t } = i18n
  const { num } = useNum()
  const main = o.keyResults[0]
  const pct = Math.round((o.progress ?? 0) * 100)
  return (
    <li className="rounded-xl border border-line bg-paper-3 p-4">
      <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
        <Link href={`/metas/${o.id}`} className="min-w-0 flex-1 text-[15px] font-medium hover:underline">
          {o.title}
        </Link>
        {o.proposed && <ProposedBadge />}
        <StatusBadge status={o.status} />
      </div>
      <div className="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-ink-3">
        <span>{o.owner?.name ?? t('strategy.objective.noOwner')}</span>
        <span>{o.dueOn ? fmtYear(i18n, o.dueOn) : t('strategy.objective.noDue')}</span>
        {main ? (
          <span className="tabular-nums">
            <span className="font-medium text-ink">{num(main.currentValue, main.unit)}</span> · {t('strategy.metric.path', { start: num(main.startValue), target: num(main.targetValue, main.unit) })} · {t('strategy.metric.remaining')} {num(main.remaining, main.unit)}
          </span>
        ) : (
          <span>{t('strategy.objective.noMetric')}</span>
        )}
      </div>
      {o.progress !== null && (
        <div className="mt-3 flex items-center gap-3">
          <ProgressBar value={o.progress} label={t('strategy.objective.progress', { pct })} />
          <span className="shrink-0 text-right text-xs tabular-nums text-ink-3" title={t('strategy.objective.progressHint')}>{t('strategy.objective.progress', { pct })}</span>
        </div>
      )}
    </li>
  )
}

function NewObjective({ pillarId, pillarName }: { pillarId: number; pillarName: string }) {
  const { t } = useI18n()
  const [title, setTitle] = useState('')
  return (
    <form
      className="flex gap-2"
      onSubmit={(e) => {
        e.preventDefault()
        if (title.trim()) go('post', '/metas', { objective: { title, pillar_id: pillarId } }, () => setTitle(''))
      }}
    >
      <Input value={title} onChange={(e) => setTitle(e.target.value)} placeholder={t('strategy.objective.titleHint')} aria-label={`${t('strategy.objective.add')}: ${pillarName}`} className="h-9 max-w-xl bg-paper" />
      <Button type="submit" variant="outline" className="h-9" disabled={!title.trim()}>
        <Plus aria-hidden="true" /> {t('strategy.objective.add')}
      </Button>
    </form>
  )
}

function NewPillar() {
  const { t } = useI18n()
  const [name, setName] = useState('')
  return (
    <form
      className="grid max-w-md gap-1.5"
      onSubmit={(e) => {
        e.preventDefault()
        if (name.trim()) go('post', '/metas/pilares', { pillar: { name } }, () => setName(''))
      }}
    >
      <div className="flex gap-2">
        <Input value={name} onChange={(e) => setName(e.target.value)} placeholder={t('strategy.pillar.name')} aria-label={t('strategy.pillar.name')} className="h-9 bg-paper" />
        <Button type="submit" className="h-9" disabled={!name.trim()}>
          <Plus aria-hidden="true" /> {t('strategy.pillar.add')}
        </Button>
      </div>
      <FormErrors />
    </form>
  )
}

function Batches({ batches }: { batches: StrategyOverview['pendingBatches'] }) {
  const { t } = useI18n()
  return (
    <section aria-labelledby="propostas" className="mb-6 rounded-xl border border-dashed border-brand bg-brand-50 p-4">
      <h2 id="propostas" className="flex items-center gap-1.5 text-sm font-semibold text-brand">
        <Sparkles className="size-4" aria-hidden="true" /> {t('strategy.proposal.title')}
      </h2>
      <p className="mt-1 text-xs text-ink-3">{t('strategy.proposal.hint')}</p>
      <ul className="mt-3 grid gap-2">
        {batches.map((b) => (
          <li key={b.batchId ?? 'none'} className="flex flex-wrap items-center gap-2 text-sm">
            <span className="mr-auto">{t('strategy.proposal.batch', { id: b.batchId ?? t('strategy.proposal.noBatch'), count: b.count })}</span>
            {b.batchId && (
              <>
                <Button size="sm" variant="outline" className="h-7" onClick={() => go('post', '/metas/propostas/aceitar', { batch_id: b.batchId })}>
                  {t('strategy.proposal.acceptAll')}
                </Button>
                <ConfirmButton showLabel className="text-ink" label={t('strategy.proposal.undo')} confirm={t('strategy.proposal.undoConfirm')} onConfirm={() => go('post', '/metas/propostas/desfazer', { batch_id: b.batchId })} />
              </>
            )}
          </li>
        ))}
      </ul>
    </section>
  )
}
