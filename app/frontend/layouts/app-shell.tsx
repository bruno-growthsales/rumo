import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'
import { Link, router, usePage } from '@inertiajs/react'
import { toast } from 'sonner'
import { Bell, ChartNoAxesColumn, Check, Globe, Info, ListChecks, LogOut, Monitor, Moon, Plus, Settings, SquareKanban, Sun, Target, UserRound } from 'lucide-react'
import { Toaster } from '@/components/ui/sonner'
import { Tooltip, TooltipContent, TooltipProvider, TooltipTrigger } from '@/components/ui/tooltip'
import { Button } from '@/components/ui/button'
import { Select, SelectContent, SelectItem, SelectSeparator, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Checkbox } from '@/components/ui/checkbox'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuSub, DropdownMenuSubContent, DropdownMenuSubTrigger, DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { NotificationsBell } from '@/components/rumo/notifications'
import { InvitationsPanel } from '@/components/rumo/invitations'
import { Logo } from '@/components/rumo/logo'
import { ShortcutsDialog } from '@/components/rumo/shortcuts-dialog'
import { send } from '@/lib/actions'
import { Avatar } from '@/components/rumo/person'
import { useI18n, type Key } from '@/lib/i18n'
import { getTheme, setTheme, type Theme } from '@/lib/theme'
import { useShortcuts, type Shortcut } from '@/lib/shortcuts'
import { cn } from '@/lib/utils'
import type { View } from '@/types'

export type Tab = View | 'ajustes'

// Menu principal: quatro entradas. Cada uma junta telas parecidas, que aparecem como abas
// discretas no cabeçalho da página. As URLs de cada tela continuam as mesmas (links e avisos
// apontam para elas); a entrada ativa sai da tela aberta.
type Section = { key: 'metas' | 'trabalho' | 'meu' | 'painel'; label: Key; icon: typeof Target; views: View[] }
export const SECTIONS: Section[] = [
  { key: 'metas', label: 'nav.goals', icon: Target, views: [] },
  { key: 'trabalho', label: 'nav.work', icon: SquareKanban, views: ['quadro', 'cronograma'] },
  { key: 'meu', label: 'nav.myWork', icon: ListChecks, views: ['fazer', 'decidir', 'medir'] },
  { key: 'painel', label: 'nav.panel', icon: ChartNoAxesColumn, views: ['bi', 'equipe'] },
]
const VIEW_LABEL: Record<View, Key> = { quadro: 'nav.board', cronograma: 'gantt.tab', fazer: 'nav.do', decidir: 'nav.decide', medir: 'nav.measure', bi: 'nav.bi', equipe: 'team.tab' }
export const sectionOf = (tab: Tab | 'metas') => SECTIONS.find((x) => (tab === 'metas' ? x.key === 'metas' : x.views.includes(tab as View)))

// Abas da entrada ativa, lidas pelo PageHeading (fica no cabeçalho da página, não numa segunda barra).
type SubTabs = { label: string; items: { value: View; label: string; href: string }[]; current: Tab | 'metas' }
const SubTabsContext = createContext<SubTabs | null>(null)

// all: visão "Todos os projetos". projectId continua sendo um projeto de verdade, usado
// em Configurações, Perfil e Avisos, que sempre pedem um projeto concreto.
// noIce: nenhum projeto da tela usa ICE, então a aba Decidir some. combined: projetos escolhidos.
// tab "metas": as metas da empresa, acima dos projetos. shortcuts: atalhos próprios da página.
type Props = { projectId: number; all?: boolean; combined?: number[]; noIce?: boolean; newLabel?: string; tab: Tab | 'metas'; onNewProblem?: () => void; shortcuts?: Shortcut[]; children: ReactNode }

const NO_SHORTCUTS: Shortcut[] = []

// Toasts das mensagens do servidor (notice/alert).
export function useFlashToasts() {
  const { flash } = usePage()
  useEffect(() => {
    if (flash.notice) toast.success(flash.notice)
    if (flash.alert) toast.error(flash.alert)
  }, [flash])
}

// Tema e idioma: usados no menu da conta e nas páginas de login.
export function PreferenceItems() {
  const { t, locale } = useI18n()
  const { auth, locales } = usePage().props
  const [theme, setThemeState] = useState<Theme>(getTheme())
  const pick = (v: Theme) => {
    setTheme(v)
    setThemeState(v)
  }
  const themes: [Theme, Key, typeof Sun][] = [['light', 'nav.light', Sun], ['dark', 'nav.dark', Moon], ['system', 'nav.system', Monitor]]
  return (
    <>
      <DropdownMenuSub>
        <DropdownMenuSubTrigger>
          <Moon /> {t('nav.theme')}
        </DropdownMenuSubTrigger>
        <DropdownMenuSubContent>
          {themes.map(([v, label, Icon]) => (
            <DropdownMenuItem key={v} onSelect={() => pick(v)}>
              <Icon /> {t(label)} {theme === v && <Check className="ml-auto" />}
            </DropdownMenuItem>
          ))}
        </DropdownMenuSubContent>
      </DropdownMenuSub>
      {auth && (
        <DropdownMenuSub>
          <DropdownMenuSubTrigger>
            <Globe /> {t('nav.language')}
          </DropdownMenuSubTrigger>
          <DropdownMenuSubContent>
            {locales.map((l) => (
              <DropdownMenuItem key={l} onSelect={() => send('patch', '/profile', { locale: l })}>
                {t(`locales.${l}` as Key)} {locale === l && <Check className="ml-auto" />}
              </DropdownMenuItem>
            ))}
          </DropdownMenuSubContent>
        </DropdownMenuSub>
      )}
    </>
  )
}

export function AppShell({ projectId, all = false, combined = [], noIce = false, newLabel, tab, onNewProblem, shortcuts = NO_SHORTCUTS, children }: Props) {
  const { t, locale } = useI18n()
  const { auth, projects = [] } = usePage().props
  useFlashToasts()
  const user = auth?.user
  const base = all ? '/projects/todos' : `/projects/${projectId}`
  const [combining, setCombining] = useState(false)
  // Um projeto só escolhido mostra o nome dele; vários, quantos são.
  const allLabel = combined.length === 1 ? (projects.find((p) => p.id === combined[0])?.name ?? '') : combined.length ? t('nav.combined', { count: combined.length }) : t('nav.allProjects')
  const views = (sec: Section) => sec.views.filter((v) => !(noIce && v === 'decidir'))
  const href = (v: View) => (v === 'quadro' ? base : `${base}/${v}`)
  const sectionHref = (sec: Section) => (sec.key === 'metas' ? '/metas' : href(views(sec)[0]))
  const active = sectionOf(tab)
  // Configurações: só quem administra o projeto (ou o sistema). Perfil e avisos ficam no menu da conta.
  const canSettings = !!projects.find((p) => p.id === projectId)?.admin || !!user?.systemAdmin
  const settingsHref = `/projects/${projectId}/configuracoes`
  const [helpOpen, setHelpOpen] = useState(false)
  // Teclas 1 a 4 seguem as entradas do menu (cada uma abre a primeira tela dela).
  const groups = useMemo(
    () => [
      { title: t('shortcuts.page'), items: shortcuts },
      {
        title: t('shortcuts.screens'),
        items: SECTIONS.map((sec, i) => ({ keys: [String(i + 1)], label: t('shortcuts.goTo', { screen: t(sec.label) }), run: () => router.visit(sectionHref(sec)) })),
      },
      { title: t('shortcuts.general'), items: [{ keys: ['?'], label: t('shortcuts.help'), run: () => setHelpOpen(true) }] },
    ],
    // sectionHref muda junto com base e noIce
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [shortcuts, base, noIce, locale],
  )
  const subTabs = useMemo<SubTabs | null>(() => {
    const list = active ? views(active) : []
    if (list.length < 2 || !active) return null
    return { label: t('nav.views', { section: t(active.label) }), current: tab, items: list.map((v) => ({ value: v, label: t(VIEW_LABEL[v]), href: href(v) })) }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [active, tab, base, noIce, locale])
  useShortcuts(groups)

  return (
    <TooltipProvider delayDuration={300}>
      <div className="min-h-screen bg-paper text-ink">
        <a href="#conteudo" className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-50 focus:rounded-md focus:bg-ink focus:px-3 focus:py-2 focus:text-paper">
          {t('nav.skip')}
        </a>
        <header className="sticky top-0 z-30 border-b border-line bg-chrome backdrop-blur-md">
          <div className="mx-auto flex max-w-[1600px] flex-wrap items-center gap-x-2 gap-y-1 px-4 py-2 sm:gap-x-3 md:px-6">
            <Link href="/" aria-label={t('nav.home')} className="shrink-0">
              <Logo compact />
            </Link>
            <Select value={all ? 'todos' : String(projectId)} onValueChange={(v) => (v === 'combinar' ? setCombining(true) : router.visit(v === 'novo' ? '/projects/new' : v === 'todos' ? '/projects/todos?p=' : `/projects/${v}`))}>
              <SelectTrigger className="h-8 w-[128px] border-transparent bg-transparent font-medium shadow-none hover:bg-paper-2 sm:w-[190px] dark:bg-transparent dark:hover:bg-paper-2" aria-label={`${t('nav.project')}: ${all ? allLabel : (projects.find((p) => p.id === projectId)?.name ?? '')}`}>
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {/* Como no protótipo: junta os cards de todos os projetos em que a pessoa é membro. */}
                {/* Com projetos escolhidos, o item mostra quantos; escolher "todos" volta a juntar todos. */}
                <SelectItem value="todos">{all ? allLabel : t('nav.allProjects')}</SelectItem>
                {projects.length > 1 && <SelectItem value="combinar">{t('nav.combine')}</SelectItem>}
                <SelectSeparator />
                {projects.map((p) => (
                  <SelectItem key={p.id} value={String(p.id)}>
                    {p.name}
                  </SelectItem>
                ))}
                <SelectSeparator />
                <SelectItem value="novo">{t('nav.newProject')}</SelectItem>
              </SelectContent>
            </Select>
            <span aria-hidden="true" className="hidden h-5 w-px bg-line-3 md:block" />
            <nav aria-label={t('nav.screens')} className="order-last -mx-1 flex w-[calc(100%+0.5rem)] md:order-none md:mx-0 md:w-auto">
              {SECTIONS.map((sec) => {
                const on = active?.key === sec.key
                const Icon = sec.icon
                const to = sectionHref(sec)
                const here = (sec.key === 'metas' && tab === 'metas') || (sec.key !== 'metas' && to === href(tab as View))
                return (
                  <Link
                    key={sec.key}
                    href={to}
                    preserveScroll={sec.key !== 'metas'}
                    aria-current={on ? (here ? 'page' : 'true') : undefined}
                    className={cn(
                      'relative inline-flex h-9 flex-1 items-center justify-center gap-1.5 rounded-md px-2 text-sm whitespace-nowrap text-ink-4 transition-colors hover:bg-paper-2 hover:text-ink md:flex-none md:px-3',
                      on && 'font-medium text-ink after:absolute after:inset-x-2 after:-bottom-[9px] after:h-0.5 after:rounded-full after:bg-brand md:after:inset-x-3',
                    )}
                  >
                    <Icon className={cn('hidden size-4 sm:block', on ? 'text-brand' : 'text-ink-4')} aria-hidden="true" /> {t(sec.label)}
                  </Link>
                )
              })}
            </nav>
            <div className="ml-auto flex items-center gap-0.5">
              <NotificationsBell />
              {canSettings && (
                <Tooltip>
                  <TooltipTrigger asChild>
                    <Link
                      href={settingsHref}
                      aria-label={t('nav.settings')}
                      aria-current={tab === 'ajustes' ? 'page' : undefined}
                      className={cn('inline-flex size-10 items-center justify-center rounded-full text-ink-4 transition-colors hover:bg-paper-2 hover:text-ink', tab === 'ajustes' && 'bg-paper-2 text-ink')}
                    >
                      <Settings className="size-[18px]" aria-hidden="true" />
                    </Link>
                  </TooltipTrigger>
                  <TooltipContent>{t('nav.settings')}</TooltipContent>
                </Tooltip>
              )}
              {user && (
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    {/* O nome começa pelas iniciais visíveis: quem usa controle por voz fala o que vê. */}
                    <button type="button" className="inline-flex size-10 items-center justify-center rounded-full" aria-label={`${user.initials}, ${t('nav.account', { name: user.name })}`}>
                      <Avatar person={user} className="size-8 text-xs" />
                    </button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end" className="w-60">
                    <DropdownMenuLabel className="font-normal">
                      <span className="block text-sm font-medium">{user.name}</span>
                      <span className="block truncate text-xs text-muted-foreground">{user.email}</span>
                    </DropdownMenuLabel>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem onSelect={() => router.visit(`/projects/${projectId}/configuracoes/perfil`)}>
                      <UserRound /> {t('nav.profile')}
                    </DropdownMenuItem>
                    <DropdownMenuItem onSelect={() => router.visit(`/projects/${projectId}/configuracoes/avisos`)}>
                      <Bell /> {t('nav.notifications')}
                    </DropdownMenuItem>
                    {canSettings && (
                      <DropdownMenuItem onSelect={() => router.visit(settingsHref)}>
                        <Settings /> {t('nav.settings')}
                      </DropdownMenuItem>
                    )}
                    <PreferenceItems />
                    <DropdownMenuSeparator />
                    <DropdownMenuItem onSelect={() => router.delete('/session')}>
                      <LogOut /> {t('nav.signOut')}
                    </DropdownMenuItem>
                  </DropdownMenuContent>
                </DropdownMenu>
              )}
              {onNewProblem && (
                <Button onClick={onNewProblem} className="ml-1.5 h-9" aria-label={newLabel ?? t('nav.newProblem')}>
                  <Plus aria-hidden="true" /> <span className="hidden sm:inline">{newLabel ?? t('nav.newProblem')}</span>
                </Button>
              )}
            </div>
          </div>
        </header>
        <main id="conteudo" className="mx-auto max-w-[1600px] px-4 pt-5 pb-10 md:px-6">
          <InvitationsPanel className="mb-6" />
          <SubTabsContext.Provider value={subTabs}>{children}</SubTabsContext.Provider>
        </main>
        <Toaster position="bottom-center" />
        <ShortcutsDialog open={helpOpen} groups={groups} onClose={() => setHelpOpen(false)} />
        <CombineDialog open={combining} projects={projects} selected={combined} onClose={() => setCombining(false)} />
      </div>
    </TooltipProvider>
  )
}

// Cabeçalho das telas: abas da entrada do menu (quando há mais de uma), a pergunta da tela
// e a resposta curta. Títulos contidos: quem manda na tela é o conteúdo.
export function PageHeading({ question, answer, help, children }: { question: string; answer: string; help?: string; children?: ReactNode }) {
  const sub = useContext(SubTabsContext)
  return (
    <div className="mb-5 grid gap-3">
      {sub && (
        <nav aria-label={sub.label} className="inline-flex h-8 w-fit items-center rounded-lg bg-paper-2 p-[3px]">
          {sub.items.map((x) => (
            <Link
              key={x.value}
              href={x.href}
              preserveScroll
              aria-current={sub.current === x.value ? 'page' : undefined}
              className={cn(
                'inline-flex h-full items-center rounded-md px-3 text-sm whitespace-nowrap text-ink-4 transition-colors hover:text-ink',
                sub.current === x.value && 'bg-paper-3 font-medium text-ink shadow-sm dark:bg-paper-4',
              )}
            >
              {x.label}
            </Link>
          ))}
        </nav>
      )}
      <div className="flex flex-wrap items-end justify-between gap-x-4 gap-y-3">
        <div className="min-w-0">
          <h1 className="text-[22px] leading-tight font-semibold tracking-[-0.02em] text-balance md:text-2xl">{question}</h1>
          <p className="mt-1 flex items-center gap-1 text-sm text-ink-4">
            {answer}
            {help && (
              <Tooltip>
                <TooltipTrigger asChild>
                  <button type="button" className="inline-flex size-6 items-center justify-center rounded-full text-ink-4 hover:text-ink" aria-label={help}>
                    <Info className="size-3.5" aria-hidden="true" />
                  </button>
                </TooltipTrigger>
                <TooltipContent className="max-w-[320px] whitespace-pre-line">{help}</TooltipContent>
              </Tooltip>
            )}
          </p>
        </div>
        {children}
      </div>
    </div>
  )
}

// Escolher quais projetos aparecem juntos em "Todos os projetos". A escolha vai na URL (?p=)
// e o servidor guarda na sessão, então as outras telas continuam com os mesmos projetos.
function CombineDialog({ open, projects, selected, onClose }: { open: boolean; projects: { id: number; name: string }[]; selected: number[]; onClose: () => void }) {
  const { t } = useI18n()
  const [ids, setIds] = useState<number[]>([])
  useEffect(() => {
    if (open) setIds(selected.length ? selected : projects.map((p) => p.id))
  }, [open, selected, projects])
  const toggle = (id: number) => setIds((x) => (x.includes(id) ? x.filter((y) => y !== id) : [...x, id]))
  const apply = () => {
    const allChosen = ids.length === projects.length
    router.visit(`/projects/todos?p=${allChosen ? '' : ids.join(',')}`)
    onClose()
  }
  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="bg-paper-3 sm:max-w-[440px]">
        <DialogHeader>
          <DialogTitle>{t('nav.combineTitle')}</DialogTitle>
          <DialogDescription>{t('nav.combineHint')}</DialogDescription>
        </DialogHeader>
        <ul className="grid max-h-[50vh] gap-1 overflow-y-auto">
          {projects.map((p) => (
            <li key={p.id} className="flex min-h-9 items-center gap-2.5">
              <Checkbox id={`cmb-${p.id}`} checked={ids.includes(p.id)} onCheckedChange={() => toggle(p.id)} />
              <label htmlFor={`cmb-${p.id}`} className="min-w-0 flex-1 truncate text-sm">{p.name}</label>
            </li>
          ))}
        </ul>
        <DialogFooter className="items-center">
          {!ids.length && <p className="mr-auto text-xs text-muted-foreground">{t('nav.combinePick')}</p>}
          <Button type="button" variant="ghost" onClick={() => setIds(projects.map((p) => p.id))}>{t('nav.combineAll')}</Button>
          <Button type="button" disabled={!ids.length} onClick={apply}>{t('nav.combineApply')}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  )
}
