import type { Card, Member, StatusEntry } from '@/types'
import { day, dueOf, involves, openSubs } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Avatar } from '../person'
import { Empty } from '../bits'
import { HealthBadge } from '../status-updates'
import { useProject, type Ctx } from '../context'

export type TeamRow = { member: Member; open: Card[]; doing: Card[]; late: Card[]; stale: Card[]; health: StatusEntry | null }

// Mesmas regras do TeamStatus (servidor): responde pelo card quem é responsável por ele
// ou por uma subtarefa aberta; o prazo de quem está só numa subtarefa é o dela.
const involved = (c: Card, id: number) => c.ownerId === id || openSubs(c).some((s) => involves(s, id))
export const dueFor = (c: Card, id: number) =>
  c.ownerId === id ? dueOf(c) : openSubs(c).filter((s) => involves(s, id)).map((s) => s.dueOn).filter(Boolean).sort()[0]
export const idleDays = (c: Card, today: string) => day(today) - day(c.lastActivityAt)

// Uma linha por pessoa da tela, com os cards abertos (já filtrados pela barra de filtros).
export function teamOf(cards: Card[], ctx: Ctx): TeamRow[] {
  // Subtarefa cujo card de cima também está na tela conta por ele (não duas vezes).
  const ids = new Set(cards.filter((c) => c.stage < 4).map((c) => c.id))
  const open = cards.filter((c) => c.stage < 4 && !(c.parentId && ids.has(c.parentId)))
  const staleAfter = (c: Card) => ctx.scopeOf(c).staleDays ?? ctx.project.staleDays
  return ctx.project.members
    .map((member) => {
      const mine = open.filter((c) => involved(c, member.id))
      const doing = mine.filter((c) => c.stage === 2)
      const late = mine.filter((c) => {
        const due = dueFor(c, member.id)
        return !!due && due < ctx.today
      })
      const stale = doing.filter((c) => idleDays(c, ctx.today) >= staleAfter(c))
      const health = mine.map((c) => c.status).filter((s): s is StatusEntry => !!s).sort((a, b) => b.at.localeCompare(a.at))[0] ?? null
      return { member, open: mine, doing, late, stale, health }
    })
    .sort((a, b) => b.late.length - a.late.length || b.stale.length - a.stale.length || b.open.length - a.open.length || a.member.name.localeCompare(b.member.name))
}

function List({ title, cards, empty, line, hot }: { title: string; cards: Card[]; empty?: string; line: (c: Card) => string; hot?: boolean }) {
  const ctx = useProject()
  return (
    <div className="min-w-0">
      <h3 className="mb-1 text-xs font-medium text-ink-4 md:sr-only">
        {title} <span className="tabular-nums">· {cards.length}</span>
      </h3>
      {cards.length === 0 && <p className="px-2 py-1.5 text-sm text-ink-4">{empty ?? '—'}</p>}
      <ul className="grid gap-0.5">
        {cards.map((c) => (
          <li key={c.id}>
            <button type="button" onClick={() => ctx.openCard(c.id)} className="grid w-full gap-0.5 rounded-md px-2 py-1 text-left hover:bg-paper-2">
              <span className="flex min-w-0 items-center gap-2 text-sm">
                <span className="truncate">{c.title}</span>
                {c.status && <HealthBadge health={c.status.health} className="ml-auto" />}
              </span>
              <span className={cn('truncate text-xs', hot ? 'text-danger-2' : 'text-muted-foreground')}>{line(c)}</span>
            </button>
          </li>
        ))}
      </ul>
    </div>
  )
}

// Equipe: por pessoa, o que está fazendo agora, o que atrasou, o que está parado,
// a saúde mais recente e a carga (cards abertos em que responde).
export function Team({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const rows = teamOf(cards, ctx)
  if (!rows.some((r) => r.open.length)) return <Empty hint={t('emptyState.team')} action={{ label: t('emptyState.toBoard'), href: ctx.base }}>{t('team.empty')}</Empty>
  const project = (c: Card) => (ctx.all ? ` · ${ctx.scopeOf(c).name}` : '')
  // Uma linha por pessoa, com as três colunas alinhadas (como uma tabela): dá para ler
  // a equipe de cima a baixo sem caixas em volta de cada um.
  const cols = 'md:grid-cols-[minmax(12rem,16rem)_1fr_1fr_1fr]'
  return (
    <div className="border-t border-line">
      <div aria-hidden="true" className={cn('hidden gap-4 border-b border-line py-2 text-xs font-medium text-ink-4 md:grid', cols)}>
        <span>{t('team.person')}</span>
        <span className="px-2">{t('team.doing')}</span>
        <span className="px-2">{t('team.late')}</span>
        <span className="px-2">{t('team.stale')}</span>
      </div>
      {rows.map(({ member, open, doing, late, stale, health }) => (
        <section key={member.id} aria-labelledby={`team-${member.id}`} className={cn('grid gap-3 border-b border-line py-3 md:gap-4', cols)}>
          <header className="flex items-start gap-3">
            <Avatar person={member} className="size-8 text-xs" />
            <div className="min-w-0">
              <h2 id={`team-${member.id}`} className="text-sm font-semibold">{member.name}</h2>
              <p className="text-xs text-ink-4">{t('team.load', { count: open.length })}</p>
              <p className="mt-1 flex items-center gap-1.5 text-xs text-ink-4">
                {health ? (
                  <>
                    <HealthBadge health={health.health} />
                    <span>{fmt(health.at)}</span>
                  </>
                ) : (
                  <span>{t('team.noStatus')}</span>
                )}
              </p>
            </div>
          </header>
          {open.length > 0 ? (
            <>
              <List title={t('team.doing')} cards={doing} empty={t('team.nothing')} line={(c) => {
                const due = dueFor(c, member.id)
                return (due ? t('execute.until', { date: fmt(due) }) : t('execute.noDue')) + project(c)
              }} />
              <List title={t('team.late')} cards={late} hot line={(c) => t('team.lateSince', { date: fmt(dueFor(c, member.id)) }) + project(c)} />
              <List title={t('team.stale')} cards={stale} line={(c) => t('team.idle', { count: idleDays(c, ctx.today) }) + project(c)} />
            </>
          ) : (
            <p className="px-2 py-1.5 text-sm text-ink-4 md:col-span-3">{t('team.free')}</p>
          )}
        </section>
      ))}
    </div>
  )
}
