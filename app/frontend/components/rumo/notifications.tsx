import { useEffect, useState } from 'react'
import { router, usePage } from '@inertiajs/react'
import { Bell } from 'lucide-react'
import type { Notice } from '@/types'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Button } from '@/components/ui/button'
import { api } from '@/lib/actions'
import { openQueue } from '@/lib/rumo'
import { useI18n, type I18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'

// Texto do aviso, montado a partir da chave e dos parâmetros vindos do servidor.
export function noticeText({ t }: I18n, n: Notice, stage: (i: number) => string) {
  switch (n.kind) {
    case 'prazo': {
      const d = n.params.days ?? 0
      return d === 0 ? t('notices.dueToday') : d < 0 ? t('notices.overdue', { count: -d }) : t('notices.dueIn', { count: d })
    }
    case 'trava': return t('notices.blocked')
    case 'falta': return t('notices.unassigned', { count: n.params.count })
    case 'medicao': return t('notices.measureOver')
    case 'resp': return t('notices.newOwner')
    case 'mencao': return t('notices.mention', { actor: n.actor })
    case 'status': return t('team.notice')
    case 'etapa': return t('notices.stage', { from: stage(n.params.from ?? 0), to: stage(n.params.to ?? 0) })
  }
}

export function NotificationsBell() {
  const i18n = useI18n()
  const { t, fmt } = i18n
  const page = usePage()
  const { notifications: loaded, unreadNotifications = 0, projects = [], auth } = page.props
  const [open, setOpen] = useState(false)
  // A lista é prop opcional: só vem quando o sino abre (e de novo se uma visita a tirar).
  useEffect(() => {
    if (open && !loaded) router.reload({ only: ['notifications'] })
  }, [open, loaded])
  const notifications = loaded ?? []
  // A fila só existe dentro de um projeto (precisa dos cards na tela).
  const onProject = /^\/projects\/\d+(\/(decidir|fazer|medir|bi|equipe|cronograma))?$/.test(page.url.split('?')[0])
  const projectId = Number(page.url.match(/^\/projects\/(\d+)/)?.[1]) || projects[0]?.id
  const unread = notifications.filter((n) => !n.seen)
  // Sem a lista, o contador vem do servidor em toda página.
  const unreadCount = loaded ? unread.length : unreadNotifications
  const stage = (i: number) => t(`stages.${['idea', 'planning', 'executing', 'measuring', 'finished', 'canceled'][i]}` as Key)
  // Como no design: pendências primeiro, depois as 20 novidades mais recentes.
  const groups = [
    { name: t('notices.needsYou'), items: notifications.filter((n) => n.group === 'need') },
    { name: t('notices.news'), items: notifications.filter((n) => n.group === 'news').slice(0, 20) },
  ].filter((g) => g.items.length)

  // Abrir um aviso marca só ele como lido; a visita ao card espera a marcação.
  const openNotice = (n: Notice) => {
    setOpen(false)
    const go = () => router.visit(`/projects/${n.project_id}?card=${n.card_id}`)
    if (n.seen) go()
    else api.markRead([n.key], go)
  }

  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <Button variant="ghost" size="icon" className="relative size-10" aria-label={unreadCount ? t('notices.unread', { count: unreadCount }) : t('notices.title')}>
          <Bell className="size-5" aria-hidden="true" />
          {unreadCount > 0 && <span className="absolute top-1.5 right-1.5 min-w-4 rounded-full bg-danger px-1 text-[10px] leading-4 font-semibold text-white">{unreadCount > 99 ? '99+' : unreadCount}</span>}
        </Button>
      </PopoverTrigger>
      <PopoverContent align="end" className="w-[min(400px,calc(100vw-24px))] p-0">
        <div className="flex items-center justify-between gap-3 border-b px-4 py-3">
          <h2 className="text-sm font-semibold">
            {t('notices.title')}
            {auth?.user && <span className="block text-xs font-normal text-muted-foreground">{auth.user.name}</span>}
          </h2>
          {unread.length > 0 && (
            <button type="button" className="text-xs text-muted-foreground underline-offset-2 hover:underline" onClick={() => api.markRead(unread.map((n) => n.key))}>
              {t('notices.markRead')}
            </button>
          )}
        </div>
        {!loaded ? (
          <p className="p-6 text-center text-sm text-muted-foreground" role="status">{t('common.loading')}</p>
        ) : notifications.length === 0 ? (
          <p className="p-6 text-center text-sm text-muted-foreground">{t('notices.empty')}</p>
        ) : (
          <div className="max-h-[60vh] overflow-y-auto pb-2">
            {groups.map((g) => (
              <section key={g.name} aria-label={g.name}>
                <h3 className="px-4 pt-3 pb-1 text-xs font-semibold text-muted-foreground">{g.name}</h3>
                <ul className="divide-y">
                  {g.items.map((n) => (
                    <li key={n.key}>
                      <button type="button" onClick={() => openNotice(n)} className="flex w-full gap-3 px-4 py-2.5 text-left hover:bg-paper-2">
                        <span role="img" aria-label={n.seen ? t('notices.read') : t('notices.notRead')} className={cn('mt-1.5 size-2 shrink-0 rounded-full', n.seen ? 'bg-transparent' : n.hot ? 'bg-danger' : 'bg-brand')} />
                        <span className="min-w-0 flex-1">
                          <span className={cn('block truncate text-sm', n.seen ? 'font-normal' : 'font-semibold')}>{n.title}</span>
                          <span className={cn('block text-xs', n.hot ? 'text-danger-2' : 'text-ink-3')}>{noticeText(i18n, n, stage)}</span>
                          <span className="block truncate text-xs text-muted-foreground">
                            {t(`notices.kinds.${n.kind}` as Key)} · {n.actor ? `${n.actor} · ${fmt(n.at)} · ` : ''}{n.sub}
                          </span>
                        </span>
                      </button>
                    </li>
                  ))}
                </ul>
              </section>
            ))}
          </div>
        )}
        {/* Rodapé do design: ajustar avisos e abrir a fila de pendências. */}
        <div className="flex flex-wrap items-center justify-between gap-2 border-t px-4 py-3">
          <Button variant="ghost" size="sm" onClick={() => projectId && router.visit(`/projects/${projectId}/configuracoes/avisos`)} disabled={!projectId}>
            {t('notices.adjust')}
          </Button>
          {onProject && (
            <Button variant="outline" size="sm" onClick={() => { setOpen(false); openQueue() }}>
              {t('queue.open')}
            </Button>
          )}
        </div>
      </PopoverContent>
    </Popover>
  )
}
