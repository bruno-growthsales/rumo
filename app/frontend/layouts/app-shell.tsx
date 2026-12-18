import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { Link, router, usePage } from '@inertiajs/react'
import { toast } from 'sonner'
import { Check, Globe, Info, LogOut, Monitor, Moon, Plus, Settings, Sun, Target, UserRound } from 'lucide-react'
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

export const TABS = [
  { value: 'quadro', label: 'nav.board' },
  { value: 'decidir', label: 'nav.decide' },
  { value: 'fazer', label: 'nav.do' },
  { value: 'medir', label: 'nav.measure' },
  { value: 'bi', label: 'nav.bi' },
  { value: 'equipe', label: 'team.tab' },
  { value: 'cronograma', label: 'gantt.tab' },
  { value: 'ajustes', label: 'nav.settings' },
] as const satisfies readonly { value: string; label: Key }[]
export type Tab = (typeof TABS)[number]['value']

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
  const tabs = TABS.filter((x) => !(noIce && x.value === 'decidir'))
  const href = (v: Tab) => (v === 'ajustes' ? `/projects/${projectId}/configuracoes` : v === 'quadro' ? base : `${base}/${v}`)
  const [helpOpen, setHelpOpen] = useState(false)
  // Mapa de teclas: 0 leva às Metas e 1, 2, 3... seguem as abas visíveis (sem ICE, Decidir some
  // e as teclas andam junto). A lista do "?" é montada destes mesmos grupos.
  const tabKeys = tabs.map((x) => x.value).join()
  const groups = useMemo(
    () => [
      { title: t('shortcuts.page'), items: shortcuts },
      {
        title: t('shortcuts.screens'),
        items: [
          { keys: ['0'], label: t('shortcuts.goTo', { screen: t('nav.goals') }), run: () => router.visit('/metas') },
          ...tabs.map((x, i) => ({ keys: [String(i + 1)], label: t('shortcuts.goTo', { screen: t(x.label) }), run: () => router.visit(href(x.value)) })),
        ],
      },
      { title: t('shortcuts.general'), items: [{ keys: ['?'], label: t('shortcuts.help'), run: () => setHelpOpen(true) }] },
    ],
    // tabs e href mudam junto com tabKeys, base e projectId
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [shortcuts, tabKeys, base, projectId, locale],
  )
  useShortcuts(groups)

  return (
    <TooltipProvider delayDuration={300}>
      <div className="min-h-screen bg-paper text-ink">
        <a href="#conteudo" className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-50 focus:rounded-md focus:bg-ink focus:px-3 focus:py-2 focus:text-paper">
          {t('nav.board')}
        </a>
        <header className="sticky top-0 z-30 border-b border-line bg-chrome backdrop-blur-md">
          <div className="mx-auto flex max-w-[1600px] flex-wrap items-center gap-x-4 gap-y-2 px-4 py-2 md:px-6">
            <Link href="/" aria-label={t('nav.home')}>
              <Logo compact />
            </Link>
            <Select value={all ? 'todos' : String(projectId)} onValueChange={(v) => (v === 'combinar' ? setCombining(true) : router.visit(v === 'novo' ? '/projects/new' : v === 'todos' ? '/projects/todos?p=' : `/projects/${v}`))}>
              <SelectTrigger className="h-9 w-[150px] bg-paper-3 sm:w-[200px]" aria-label={`${t('nav.project')}: ${all ? allLabel : (projects.find((p) => p.id === projectId)?.name ?? '')}`}>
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
            <nav aria-label={t('nav.screens')} className="order-last flex w-full gap-1 overflow-x-auto rounded-lg bg-paper-2 p-1 [scrollbar-width:none] md:order-none md:w-auto">
              <Link
                href="/metas"
                aria-current={tab === 'metas' ? 'page' : undefined}
                className={cn(
                  'inline-flex h-8 shrink-0 items-center gap-1.5 rounded-md px-3 text-sm whitespace-nowrap text-muted-foreground transition-colors hover:text-ink',
                  tab === 'metas' && 'bg-paper-3 font-medium text-ink shadow-sm',
                )}
              >
                <Target className="size-3.5" aria-hidden="true" /> {t('nav.goals')}
              </Link>
              <span aria-hidden="true" className="my-1.5 w-px shrink-0 bg-line-3" />
              {tabs.map((x) => (
                <Link
                  key={x.value}
                  href={href(x.value)}
                  preserveScroll
                  aria-current={tab === x.value ? 'page' : undefined}
                  className={cn(
                    'inline-flex h-8 shrink-0 items-center rounded-md px-3 text-sm whitespace-nowrap text-muted-foreground transition-colors hover:text-ink',
                    tab === x.value && 'bg-paper-3 font-medium text-ink shadow-sm',
                  )}
                >
                  {t(x.label)}
                </Link>
              ))}
            </nav>
            <div className="ml-auto flex items-center gap-1">
              <NotificationsBell />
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
                      <Settings /> {t('nav.notifications')}
                    </DropdownMenuItem>
                    <PreferenceItems />
                    <DropdownMenuSeparator />
                    <DropdownMenuItem onSelect={() => router.delete('/session')}>
                      <LogOut /> {t('nav.signOut')}
                    </DropdownMenuItem>
                  </DropdownMenuContent>
                </DropdownMenu>
              )}
              {onNewProblem && (
                <Button onClick={onNewProblem} className="ml-1 h-9" aria-label={newLabel ?? t('nav.newProblem')}>
                  <Plus aria-hidden="true" /> <span className="hidden sm:inline">{newLabel ?? t('nav.newProblem')}</span>
                </Button>
              )}
            </div>
          </div>
        </header>
        <main id="conteudo" className="mx-auto max-w-[1600px] px-4 py-6 md:px-6">
          <InvitationsPanel className="mb-6" />
          {children}
        </main>
        <Toaster position="bottom-center" />
        <ShortcutsDialog open={helpOpen} groups={groups} onClose={() => setHelpOpen(false)} />
        <CombineDialog open={combining} projects={projects} selected={combined} onClose={() => setCombining(false)} />
      </div>
    </TooltipProvider>
  )
}

export function PageHeading({ question, answer, help, children }: { question: string; answer: string; help?: string; children?: ReactNode }) {
  return (
    <div className="mb-5 flex flex-wrap items-end justify-between gap-4">
      <div className="min-w-0">
        <h1 className="text-[26px] leading-tight font-bold tracking-[-0.03em] md:text-[34px]">{question}</h1>
        <p className="mt-1 flex items-center gap-1.5 text-[15px] text-ink-3">
          {answer}
          {help && (
            <Tooltip>
              <TooltipTrigger asChild>
                <button type="button" className="inline-flex size-6 items-center justify-center rounded-full text-muted-foreground hover:text-ink" aria-label={help}>
                  <Info className="size-4" aria-hidden="true" />
                </button>
              </TooltipTrigger>
              <TooltipContent className="max-w-[320px] whitespace-pre-line">{help}</TooltipContent>
            </Tooltip>
          )}
        </p>
      </div>
      {children}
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
