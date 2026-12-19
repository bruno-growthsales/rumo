import type { IceNames, Prio, Quadrant, Scores } from '@/types'
import { Slider } from '@/components/ui/slider'
import { Input } from '@/components/ui/input'
import { MOSCOW, decide, nota, quadrant, score } from '@/lib/rumo'
import { useI18n, type I18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'

export type Ice = [number, number, number]
type Criterion = 'impact' | 'confidence' | 'ease' | 'urgency' | 'risk_reduction'
const INDEX: Partial<Record<Criterion, number>> = { impact: 0, confidence: 1, ease: 2 }
// Critérios de 1 a 10 que cada método usa (o RICE soma alcance e esforço; a matriz deixa a confiança
// de fora; o WSJF usa o impacto como valor para o negócio e divide pelo esforço; o MoSCoW só tem a categoria).
const SLIDERS: Record<Prio['method'], Criterion[]> = {
  ice: ['impact', 'confidence', 'ease'],
  rice: ['impact', 'confidence'],
  matrix: ['impact', 'ease'],
  wsjf: ['impact', 'urgency', 'risk_reduction'],
  moscow: [],
}
const getC = (v: Scores, k: Criterion) => (k === 'urgency' ? (v.urgency ?? 0) : k === 'risk_reduction' ? (v.riskReduction ?? 0) : v.ice[INDEX[k]!])
const setC = (v: Scores, k: Criterion, x: number): Scores => {
  if (k === 'urgency') return { ...v, urgency: x || null }
  if (k === 'risk_reduction') return { ...v, riskReduction: x || null }
  const next = [...v.ice] as Ice
  next[INDEX[k]!] = x
  return { ...v, ice: next }
}
const meaningIdx = (v: number) => (v <= 3 ? 0 : v <= 7 ? 1 : 2)
// Número digitado com vírgula ou ponto; vazio fica sem valor.
const parse = (text: string) => {
  const n = parseFloat(text.replace(',', '.'))
  return Number.isFinite(n) && n > 0 ? n : null
}

// Faltam campos do método para dar nota (aviso do formulário).
export const missingScores = (v: Scores, prio: Prio) =>
  (prio.method === 'moscow' && !v.moscow) ||
  SLIDERS[prio.method].some((k) => !getC(v, k)) ||
  (prio.method === 'rice' && (!v.reach || !v.effort)) ||
  (prio.method === 'wsjf' && !v.effort)

// Texto da decisão: na matriz, o nome do quadrante; no MoSCoW, a categoria (já dizem a decisão).
export function verdict({ t }: I18n, v: Scores, prio: Prio) {
  if (prio.method === 'moscow' && v.moscow) return t(`moscow.${v.moscow}`)
  const q = prio.method === 'matrix' ? quadrant(v) : null
  return q ? t(`quadrants.${q}`) : t(`decisions.${decide(v, prio)}`)
}

// Campos de nota no método do projeto e a nota ao vivo, como no design.
// names: o nome que o projeto deu a cada critério (o que ele prioriza).
export function ScoreFields({ value, onChange, prio, disabled, names = {} }: { value: Scores; onChange: (v: Scores) => void; prio: Prio; disabled?: boolean; names?: IceNames }) {
  const i18n = useI18n()
  const { t, list, locale } = i18n
  const n = score(value, prio)
  const wsjf = prio.method === 'wsjf'
  // No WSJF o impacto é o valor para o negócio e o esforço é o tamanho do trabalho.
  const criterion = (key: Criterion | 'reach' | 'effort') => (wsjf && key === 'impact' ? 'value' : wsjf && key === 'effort' ? 'jobSize' : key)
  const label = (key: Criterion | 'reach' | 'effort') => names[key] || list(`criteria.${criterion(key)}` as Key)[0]
  if (prio.method === 'moscow') return <MoscowFields value={value} onChange={onChange} disabled={disabled} />
  const numberField = (key: 'reach' | 'effort', step: string) => {
    const hint = list(`criteria.${criterion(key)}` as Key)[1]
    const v = value[key]
    return (
      <label key={key} className="grid content-start gap-2 text-sm">
        <span className="font-medium">{label(key)}</span>
        <Input
          type="number"
          inputMode="decimal"
          min={0}
          step={step}
          disabled={disabled}
          aria-label={label(key)}
          value={v ?? ''}
          onChange={(e) => onChange({ ...value, [key]: key === 'reach' ? (parse(e.target.value) ? Math.round(parse(e.target.value)!) : null) : parse(e.target.value) })}
        />
        <span className="min-h-8 text-xs leading-snug text-muted-foreground">{hint}</span>
      </label>
    )
  }
  const two = prio.method === 'rice' || wsjf
  return (
    <div className="grid gap-4">
      <div className={cn('grid gap-x-6 gap-y-4', prio.method === 'ice' ? 'sm:grid-cols-[1fr_1fr_1fr_auto]' : 'sm:grid-cols-[1fr_1fr_auto]')}>
        {prio.method === 'rice' && numberField('reach', '1')}
        {SLIDERS[prio.method].map((key) => {
          const meanings = list(`criteria.${criterion(key)}` as Key).slice(1)
          const name = label(key)
          const v = getC(value, key)
          return (
            <div key={key} className="grid content-start gap-2">
              <div className="flex items-baseline justify-between gap-2 text-sm">
                <span className="font-medium">{name}</span>
                <span className="tabular-nums text-ink-3">{v ? (prio.method === 'rice' && key === 'confidence' ? `${v * 10}%` : v) : '–'}</span>
              </div>
              <Slider min={0} max={10} step={1} value={[v]} disabled={disabled} aria-label={name} onValueChange={([x]) => onChange(setC(value, key, x))} />
              <span className="min-h-8 text-xs leading-snug text-muted-foreground">{v ? meanings[meaningIdx(v)] : t('sol.noScore')}</span>
            </div>
          )
        })}
        {two && numberField('effort', '0.5')}
        <div className={cn('grid content-start gap-1 sm:min-w-20 sm:text-right', two && 'sm:col-start-3 sm:row-start-1 sm:row-span-2')}>
          <span className="text-xs text-muted-foreground">{t(`prioritization.short.${prio.method}`)}</span>
          <span className={cn('font-editorial text-4xl leading-none tabular-nums', !n && 'text-muted-2')}>{nota(n, prio, locale)}</span>
          {n > 0 && <span className="text-xs text-ink-3">{verdict(i18n, value, prio)}</span>}
        </div>
      </div>
      {wsjf && <p className="text-xs text-muted-foreground">{t('prioritization.wsjfHint')}</p>}
      {prio.method === 'matrix' && <MatrixGrid value={value} names={names} />}
    </div>
  )
}

// MoSCoW: uma categoria por ideia, com a dica do que cada uma quer dizer. Clicar de novo tira a categoria.
function MoscowFields({ value, onChange, disabled }: { value: Scores; onChange: (v: Scores) => void; disabled?: boolean }) {
  const { t } = useI18n()
  return (
    <div className="grid gap-2 sm:grid-cols-4" role="radiogroup" aria-label={t('prioritization.score.moscow')}>
      {MOSCOW.map((m) => {
        const on = value.moscow === m
        return (
          <button
            key={m}
            type="button"
            role="radio"
            aria-checked={on}
            disabled={disabled}
            onClick={() => onChange({ ...value, moscow: on ? null : m })}
            className={cn('grid content-start gap-1 rounded-md border px-3 py-2 text-left text-sm', on ? 'border-brand bg-brand-50 text-brand' : 'border-line bg-paper text-ink hover:border-ink-3')}
          >
            <span className="font-medium">{t(`moscow.${m}`)}</span>
            <span className={cn('text-xs leading-snug', on ? 'text-brand' : 'text-muted-foreground')}>{t(`moscowHints.${m}`)}</span>
          </button>
        )
      })}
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

// Selo da categoria para listas e cards: o quadrante (Impacto × Esforço) ou a categoria do MoSCoW.
export function CategoryTag({ value, prio, className }: { value: Scores; prio: Prio; className?: string }) {
  const { t } = useI18n()
  const q = prio.method === 'matrix' ? quadrant(value) : null
  const m = prio.method === 'moscow' ? value.moscow : null
  if (!q && !m) return null
  const strong = q === 'quick_win' || m === 'must'
  return (
    <span data-testid="category-tag" className={cn('inline-flex shrink-0 items-center rounded-full border border-line px-2 py-0.5 text-xs text-ink-3', strong && 'border-brand text-brand', className)}>
      {q ? t(`quadrants.${q}`) : t(`moscow.${m!}`)}
    </span>
  )
}
