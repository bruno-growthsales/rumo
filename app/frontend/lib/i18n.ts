import { usePage } from '@inertiajs/react'
import { ptBR } from '@/locales/pt-BR'
import { en } from '@/locales/en'
import { es } from '@/locales/es'

// Troca os literais do pt-BR por string, para en/es terem a mesma forma.
type Widen<T> = T extends string ? string : T extends readonly unknown[] ? { readonly [K in keyof T]: Widen<T[K]> } : { readonly [K in keyof T]: Widen<T[K]> }
export type Messages = Widen<typeof ptBR>
export type Locale = 'pt-BR' | 'en' | 'es'

type Plural = { readonly one: string; readonly other: string }
// Caminhos até um texto (string, plural ou lista).
type Path<T, P extends string = ''> = {
  [K in keyof T & string]: T[K] extends string | Plural | readonly unknown[] ? `${P}${K}` : Path<T[K], `${P}${K}.`>
}[keyof T & string]
export type Key = Path<Messages>

export const DICTS: Record<Locale, Messages> = { 'pt-BR': ptBR, en, es }

type Vars = Record<string, string | number | null | undefined>

export function translator(locale: Locale) {
  const dict = DICTS[locale] ?? ptBR
  const get = (key: string): unknown => key.split('.').reduce<unknown>((o, k) => (o as Record<string, unknown> | undefined)?.[k], dict)
  const fill = (s: string, vars: Vars = {}) => s.replace(/\{(\w+)\}/g, (_, k) => String(vars[k] ?? ''))

  function t(key: Key, vars?: Vars): string {
    const v = get(key)
    if (typeof v === 'string') return fill(v, vars)
    if (v && typeof v === 'object' && 'one' in v) {
      const p = v as Plural
      return fill(Number(vars?.count) === 1 ? p.one : p.other, vars)
    }
    return key
  }
  // Listas: rótulos de papéis, critérios, preferências.
  const list = (key: Key) => (get(key) as readonly string[]) ?? []

  const fmt = (iso?: string | null) => (iso ? `${Number(iso.slice(8, 10))} ${dict.months[Number(iso.slice(5, 7)) - 1]}` : '')
  const range = (a?: string | null, b?: string | null) => {
    if (!a || a === b) return fmt(b)
    if (!b) return fill(dict.fmt.since, { date: fmt(a) })
    if (a.slice(0, 7) === b.slice(0, 7)) return fill(dict.fmt.rangeSameMonth, { from: String(Number(a.slice(8, 10))), to: fmt(b) })
    return fill(dict.fmt.range, { from: fmt(a), to: fmt(b) })
  }
  // Datas ISO dentro de textos do histórico viram "8 dez".
  const dates = (text?: string | null) => (text ? text.replace(/(\d{4}-\d{2}-\d{2})(?:\/(\d{4}-\d{2}-\d{2}))?/g, (_, a, b) => (b ? range(a, b) : fmt(a))) : '')
  const list2 = (items: string[]) => items.join(', ')

  return { t, list, fmt, range, dates, join: list2, locale, dict }
}

export type I18n = ReturnType<typeof translator>

export function useI18n(): I18n {
  const { locale } = usePage().props as { locale?: Locale }
  return translator((locale as Locale) || 'pt-BR')
}
