import type { LogEntry } from '@/types'
import type { I18n, Key } from '@/lib/i18n'

// Monta o texto de um registro do histórico no idioma de quem lê.
// Registros guardam chaves (what) e valores neutros (datas ISO, número da etapa).
export function logText(i18n: I18n, e: LogEntry, stage: (n: number) => string) {
  const { t, dates } = i18n
  const label = t(`log.${e.what}` as Key)
  const value = (v: string | null) => {
    if (v === null || v === '') return ''
    if (e.what === 'stage' || e.what === 'created') return stage(Number(v))
    if (e.what === 'field.hit') return t(`hits.${v}` as Key)
    if (e.what === 'solution.usage') return t(`log.usage.${v}` as Key)
    return dates(v)
  }
  const from = value(e.from)
  const to = value(e.to) || (e.from ? t('log.empty') : '')
  return { label: label.startsWith('log.') ? e.what : label, from, to }
}

export const viaText = ({ t }: I18n, via: string | null) => (via ? t(`log.via.${via}` as Key).replace(/^log\.via\./, '') : t('log.system'))
