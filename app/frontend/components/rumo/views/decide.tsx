import { useState } from 'react'
import type { Card, Solution } from '@/types'
import { api } from '@/lib/actions'
import { byRankAcross, decision, iceText, ideasOf, nota, solScore } from '@/lib/rumo'
import { Button } from '@/components/ui/button'
import { cn } from '@/lib/utils'
import { Empty } from '../bits'
import { useProject } from '../context'

// Ideias na fila, da maior para a menor nota ICE. Só até o Planejamento (depois a decisão já foi);
// no fluxo de tarefas, só nos cards com ICE ligado. "Usar" cria a subtarefa e tira a ideia da fila.
export function Decide({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, locale } = ctx.i18n
  const [showLow, setShowLow] = useState(false)
  // Cada ideia usa o modo ICE do projeto do card; juntando projetos, a ordem usa a nota de 0 a 1.
  const modeOf = ctx.modeOf
  const ideas = cards
    .filter((c) => c.stage < 2 && (!c.task || c.ice))
    .flatMap((c) => ideasOf(c).map((s) => ({ c, s })))
    .sort(byRankAcross(modeOf))
  const top = ideas.filter(({ c, s }) => decision(solScore(s, modeOf(c)), modeOf(c)) !== 'skip')
  const low = ideas.filter((x) => !top.includes(x))

  if (!ideas.length) return <Empty hint={t('emptyState.decide')} action={{ label: t('emptyState.toBoard'), href: ctx.base }}>{t('decide.empty')}</Empty>

  const Row = ({ c, s, pos }: { c: Card; s: Solution; pos: number }) => {
    const mode = modeOf(c)
    const sc = solScore(s, mode)
    const d = decision(sc, mode)
    return (
      <div className="flex items-center gap-4 border-b py-3 last:border-0">
        <span className={cn('w-14 shrink-0 font-editorial text-[32px] leading-none tabular-nums', !sc && 'text-muted-2')}>{nota(sc, mode, locale)}</span>
        {/* Nome da ideia abre a ideia (notas); título do card abre o card. */}
        <div className="min-w-0 flex-1">
          <button type="button" onClick={() => ctx.editSolution(c, s)} className="block max-w-full truncate text-left text-[15px] font-medium hover:underline" aria-label={`${pos}. ${s.title}`}>
            {s.title}
          </button>
          <span className="block truncate text-sm text-muted-foreground">
            {/* Como no design: a decisão vem em texto, junto do card e da conta. */}
            <span className={cn(d === 'start' && 'text-ink', d === 'skip' && 'text-danger-2')}>{t(`decisions.${d}`)}</span> ·{' '}
            <button type="button" onClick={() => ctx.openCard(c.id)} className="text-left hover:text-ink hover:underline">
              {c.title}
            </button>
            {ctx.all && <> · {ctx.scopeOf(c).name}</>}
            {sc ? <span className="hidden md:inline"> · {iceText(s.ice, mode, locale)}</span> : <> · {t('decide.scoreTogether')}</>}
          </span>
        </div>
        {c.canEdit && (
          <Button variant="outline" size="sm" onClick={() => api.useIdea(s.id, 'decide')}>
            {t('sol.use')}
          </Button>
        )}
      </div>
    )
  }

  return (
    <div>
      {/* Primeira tela que fala só de ideias: deixa claro que ideia é a solução ainda não escolhida. */}
      <p className="mb-3 text-sm text-muted-foreground">{t('decide.ideaHint')}</p>
      <div className="border-t">
        {top.length ? top.map((x, i) => <Row key={x.s.id} {...x} pos={i + 1} />) : <p className="py-4 text-sm text-muted-foreground">{t('decide.noTop')}</p>}
      </div>
      {low.length > 0 && (
        <>
          <Button variant="ghost" size="sm" className="mt-3" onClick={() => setShowLow(!showLow)}>
            {showLow ? t('decide.hide') : t('decide.low', { count: low.length })}
          </Button>
          {showLow && <div className="mt-2 border-t opacity-90">{low.map((x, i) => <Row key={x.s.id} {...x} pos={top.length + i + 1} />)}</div>}
        </>
      )}
    </div>
  )
}
