import type { IceMode, IceNames } from '@/types'
import { Slider } from '@/components/ui/slider'
import { decision, iceScore, nota } from '@/lib/rumo'
import { useI18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'

export type Ice = [number, number, number]
const KEYS = ['impact', 'confidence', 'ease'] as const
const meaningIdx = (v: number) => (v <= 3 ? 0 : v <= 7 ? 1 : 2)

// Três sliders numa linha (1 a 10; 0 = sem nota) e a nota ao vivo, como no design.
// names: o nome que o projeto deu a cada critério (o que ele prioriza).
export function IceSliders({ value, onChange, mode, disabled, names = {} }: { value: Ice; onChange: (v: Ice) => void; mode: IceMode; disabled?: boolean; names?: IceNames }) {
  const { t, list, locale } = useI18n()
  const score = iceScore(value, mode)
  return (
    <div className="grid gap-x-6 gap-y-4 sm:grid-cols-[1fr_1fr_1fr_auto]">
      {KEYS.map((key, i) => {
        const [standard, ...meanings] = list(`criteria.${key}` as Key)
        const name = names[key] || standard
        const v = value[i]
        return (
          <div key={key} className="grid content-start gap-2">
            <div className="flex items-baseline justify-between gap-2 text-sm">
              <span className="font-medium">{name}</span>
              <span className="tabular-nums text-ink-3">{v || '–'}</span>
            </div>
            <Slider
              min={0}
              max={10}
              step={1}
              value={[v]}
              disabled={disabled}
              aria-label={name}
              onValueChange={([n]) => {
                const next = [...value] as Ice
                next[i] = n
                onChange(next)
              }}
            />
            <span className="min-h-8 text-xs leading-snug text-muted-foreground">{v ? meanings[meaningIdx(v)] : t('sol.noScore')}</span>
          </div>
        )
      })}
      <div className="grid content-start gap-1 sm:min-w-20 sm:text-right">
        <span className="text-xs text-muted-foreground">ICE</span>
        <span className={cn('font-editorial text-4xl leading-none tabular-nums', !score && 'text-muted-2')}>{nota(score, mode, locale)}</span>
        {score > 0 && <span className="text-xs text-ink-3">{t(`decisions.${decision(score, mode)}`)}</span>}
      </div>
    </div>
  )
}
