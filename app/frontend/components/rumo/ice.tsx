import type { IceNames, Prio, Quadrant, Scores } from '@/types'
import { Slider } from '@/components/ui/slider'
import { Input } from '@/components/ui/input'
import { decide, nota, quadrant, score } from '@/lib/rumo'
import { useI18n, type I18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'

export type Ice = [number, number, number]
type Criterion = 'impact' | 'confidence' | 'ease'
const INDEX: Record<Criterion, number> = { impact: 0, confidence: 1, ease: 2 }
// Critérios de 1 a 10 que cada método usa (o RICE soma alcance e esforço; a matriz deixa a confiança de fora).
const SLIDERS: Record<Prio['method'], Criterion[]> = { ice: ['impact', 'confidence', 'ease'], rice: ['impact', 'confidence'], matrix: ['impact', 'ease'] }
const meaningIdx = (v: number) => (v <= 3 ? 0 : v <= 7 ? 1 : 2)
// Número digitado com vírgula ou ponto; vazio fica sem valor.
const parse = (text: string) => {
  const n = parseFloat(text.replace(',', '.'))
  return Number.isFinite(n) && n > 0 ? n : null
}

// Faltam campos do método para dar nota (aviso do formulário).
export const missingScores = (v: Scores, prio: Prio) =>
  SLIDERS[prio.method].some((k) => !v.ice[INDEX[k]]) || (prio.method === 'rice' && (!v.reach || !v.effort))

// Texto da decisão: na matriz, o nome do quadrante (que já diz a decisão).
export function verdict({ t }: I18n, v: Scores, prio: Prio) {
  const q = prio.method === 'matrix' ? quadrant(v) : null
  return q ? t(`quadrants.${q}`) : t(`decisions.${decide(v, prio)}`)
}

// Campos de nota no método do projeto e a nota ao vivo, como no design.
// names: o nome que o projeto deu a cada critério (o que ele prioriza).
export function ScoreFields({ value, onChange, prio, disabled, names = {} }: { value: Scores; onChange: (v: Scores) => void; prio: Prio; disabled?: boolean; names?: IceNames }) {
  const i18n = useI18n()
  const { t, list, locale } = i18n
  const n = score(value, prio)
  const label = (key: keyof IceNames) => names[key] || list(`criteria.${key}` as Key)[0]
  const numberField = (key: 'reach' | 'effort', step: string) => {
    const [standard, hint] = list(`criteria.${key}` as Key)
    const v = value[key]
    return (
      <label key={key} className="grid content-start gap-2 text-sm">
        <span className="font-medium">{names[key] || standard}</span>
        <Input
          type="number"
          inputMode="decimal"
          min={0}
          step={step}
          disabled={disabled}
          aria-label={names[key] || standard}
          value={v ?? ''}
          onChange={(e) => onChange({ ...value, [key]: key === 'reach' ? (parse(e.target.value) ? Math.round(parse(e.target.value)!) : null) : parse(e.target.value) })}
        />
        <span className="min-h-8 text-xs leading-snug text-muted-foreground">{hint}</span>
      </label>
    )
  }
  return (
    <div className="grid gap-4">
      <div className={cn('grid gap-x-6 gap-y-4', prio.method === 'ice' ? 'sm:grid-cols-[1fr_1fr_1fr_auto]' : 'sm:grid-cols-[1fr_1fr_auto]')}>
        {prio.method === 'rice' && numberField('reach', '1')}
        {SLIDERS[prio.method].map((key) => {
          const meanings = list(`criteria.${key}` as Key).slice(1)
          const name = label(key)
          const v = value.ice[INDEX[key]]
          return (
            <div key={key} className="grid content-start gap-2">
              <div className="flex items-baseline justify-between gap-2 text-sm">
                <span className="font-medium">{name}</span>
                <span className="tabular-nums text-ink-3">{v ? (prio.method === 'rice' && key === 'confidence' ? `${v * 10}%` : v) : '–'}</span>
              </div>
              <Slider
                min={0}
                max={10}
                step={1}
                value={[v]}
                disabled={disabled}
                aria-label={name}
                onValueChange={([x]) => {
                  const next = [...value.ice] as Ice
                  next[INDEX[key]] = x
                  onChange({ ...value, ice: next })
                }}
              />
              <span className="min-h-8 text-xs leading-snug text-muted-foreground">{v ? meanings[meaningIdx(v)] : t('sol.noScore')}</span>
            </div>
          )
        })}
        {prio.method === 'rice' && numberField('effort', '0.5')}
        <div className={cn('grid content-start gap-1 sm:min-w-20 sm:text-right', prio.method === 'rice' && 'sm:col-start-3 sm:row-start-1 sm:row-span-2')}>
          <span className="text-xs text-muted-foreground">{t(`prioritization.short.${prio.method}`)}</span>
          <span className={cn('font-editorial text-4xl leading-none tabular-nums', !n && 'text-muted-2')}>{nota(n, prio, locale)}</span>
          {n > 0 && <span className="text-xs text-ink-3">{verdict(i18n, value, prio)}</span>}
        </div>
      </div>
      {prio.method === 'matrix' && <MatrixGrid value={value} names={names} />}
    </div>
  )
}

// Matriz Impacto × Esforço 2×2: impacto alto em cima, esforço baixo (facilidade alta) à esquerda.
// O quadrante da ideia fica marcado.
export function MatrixGrid({ value, names = {} }: { value: Scores; names?: IceNames }) {
  const { t, list } = useI18n()
  const q = quadrant(value)
  const cells: Quadrant[] = ['quick_win', 'big_bet', 'filler', 'avoid']
  return (
    <div className="grid max-w-[360px] gap-1 text-xs" data-testid="matrix">
      <div className="grid grid-cols-2 gap-1" role="img" aria-label={q ? t(`quadrants.${q}`) : t('sol.noScore')}>
        {cells.map((cell) => (
          <span
            key={cell}
            className={cn('rounded-md border px-2 py-2 text-center', cell === q ? 'border-brand bg-brand-50 font-medium text-brand' : 'border-line bg-paper text-ink-3')}
          >
            {t(`quadrants.${cell}`)}
          </span>
        ))}
      </div>
      <span className="text-muted-foreground">
        {t('prioritization.matrixAxes', { impact: names.impact || list('criteria.impact' as Key)[0], ease: names.ease || list('criteria.ease' as Key)[0] })}
      </span>
    </div>
  )
}

// Selo do quadrante (Impacto × Esforço) para listas e cards.
export function QuadrantTag({ value, prio, className }: { value: Scores; prio: Prio; className?: string }) {
  const { t } = useI18n()
  const q = prio.method === 'matrix' ? quadrant(value) : null
  if (!q) return null
  return <span className={cn('inline-flex shrink-0 items-center rounded-full border border-line px-2 py-0.5 text-xs text-ink-3', q === 'quick_win' && 'border-brand text-brand', className)}>{t(`quadrants.${q}`)}</span>
}
