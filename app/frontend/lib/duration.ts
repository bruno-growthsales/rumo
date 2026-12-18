// Tempo digitado como se fala: "45min", "45m", "1h30", "1h 30min", "90m", "1,5h", "1.5", "1:30".
// Número sem unidade vale horas. O servidor lê do mesmo jeito (app/models/duration.rb).
const H = '(?:h|hr|hrs|hora|horas|hour|hours)'
const M = '(?:m|min|mins|minuto|minutos|minute|minutes)'
const HOURS = new RegExp(`^(\\d+(?:\\.\\d+)?)\\s*${H}?$`)
const MINUTES = new RegExp(`^(\\d+)\\s*${M}$`)
const BOTH = new RegExp(`^(\\d+)\\s*${H}\\s*([0-5]?\\d)\\s*${M}?$`)
const CLOCK = /^(\d+):([0-5]\d)$/

// Minutos inteiros ou null quando não dá pra ler.
export function parseDuration(text: string): number | null {
  const s = text.trim().toLowerCase().replace(',', '.')
  let m: RegExpMatchArray | null
  if ((m = s.match(MINUTES))) return Number(m[1])
  if ((m = s.match(BOTH)) || (m = s.match(CLOCK))) return Number(m[1]) * 60 + Number(m[2])
  if ((m = s.match(HOURS))) return Math.round(Number(m[1]) * 60)
  return null
}

// Sempre h:min, sem zeros à toa: "45min", "2h", "1h20".
export function hm(minutes: number) {
  const total = Math.max(0, Math.round(minutes))
  const h = Math.floor(total / 60)
  const min = total % 60
  if (!h) return `${min}min`
  return min ? `${h}h${String(min).padStart(2, '0')}` : `${h}h`
}

// Horas decimais (como o servidor guarda) para minutos exatos.
export const minutesOf = (hours: number | null | undefined) => Math.round((hours ?? 0) * 60)
