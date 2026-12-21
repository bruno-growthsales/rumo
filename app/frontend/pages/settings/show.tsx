import { useRef, useState } from 'react'
import { toast } from 'sonner'
import { Deferred, Form, Head, Link, router, usePage } from '@inertiajs/react'
import { Camera, Download, Info, KeyRound, LogOut, Mail, ShieldAlert, ShieldCheck, Trash2, X } from 'lucide-react'
import type { Board, Color, Flow, IceMode, LockMode, Prioritization, LogEntry, Member, PendingInvitation, Permission, Role } from '@/types'
import { AppShell, PageHeading } from '@/layouts/app-shell'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Switch } from '@/components/ui/switch'
import { Checkbox } from '@/components/ui/checkbox'
import { Dialog, DialogClose, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Avatar, Faces } from '@/components/rumo/person'
import { BoardEditor } from '@/components/rumo/board-editor'
import { ImportPreview } from '@/components/rumo/import-preview'
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip'
import { logText, viaText } from '@/components/rumo/log-text'
import { send } from '@/lib/actions'
import { COLORS, stageName } from '@/lib/rumo'
import { useI18n, type I18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'

type Tab = 'perfil' | 'avisos' | 'usuarios' | 'areas' | 'quadro' | 'projeto' | 'historico' | 'sistema'
type SmtpAuth = 'plain' | 'login' | 'cram_md5'
type Smtp = {
  source: 'interface' | 'env' | 'none'
  setting: { address: string; port: number; username: string | null; authentication: SmtpAuth; enableStarttls: boolean; fromAddress: string | null; passwordSet: boolean; updatedAt: string | null; updatedBy: string | null } | null
  authentications: SmtpAuth[]
}
type AiProvider = 'anthropic' | 'openrouter'
type AiSource = 'interface' | 'env' | 'none'
// IA da instância. As chaves nunca vêm: só se estão salvas e de onde vem cada uma.
type AiSystem = {
  source: AiSource
  setting: { provider: AiProvider; modelFast: string | null; modelSmart: string | null; keysSet: Record<AiProvider, boolean>; updatedAt: string | null; updatedBy: string | null } | null
  available: boolean
  providers: AiProvider[]
  keys: Record<AiProvider, AiSource>
  defaults: Record<AiProvider, { fast: string; smart: string }>
}
type Props = {
  tab: Tab
  permission: Permission
  project: { id: number; name: string; iceMode: IceMode; prioritization: Prioritization; flow: Flow; lockMode: LockMode; staleDays: number; board: Board; requireRootCause: boolean; areas: { id: number; name: string; uses: number }[]; members: Member[]; invitations: PendingInvitation[] }
  roles: Role[]
  colors: Color[]
  stageColors: Color[]
  listColumns: string[]
  notificationKinds: string[]
  mailOnlyKinds: string[]
  preferences: Record<string, { bell: boolean; mail: boolean }>
  audit?: { intact: boolean; count: number; head: string | null }
  log?: { entries: LogEntry[]; page: number; pages: number; total: number } | null
  templates: string[]
  systemAdmin: boolean
  instantInvite: boolean
  smtp?: Smtp
  aiSystem?: AiSystem
  flows: Flow[]
  lockModes: LockMode[]
  prioritizations: Prioritization[]
  apiTokens: ApiToken[]
  mcpUrl: string
  ai: AiSettings | null
}
// Só vem com chave de IA na instância e para quem administra o projeto.
type AiSettings = { enabled: boolean; limitUsd: number | null; limitCents: number | null; spentCents: number; calls: number; exceeded: boolean }
type ApiToken = { id: number; name: string; agent: boolean; createdAt: string; lastUsedAt: string | null }

export default function Settings(props: Props) {
  const { t } = useI18n()
  const { tab, permission, project } = props
  const tabs: Tab[] = ['perfil', 'avisos', ...(permission.admin ? (['usuarios', 'areas', 'quadro', 'projeto', 'historico'] as Tab[]) : []), ...(props.systemAdmin ? (['sistema'] as Tab[]) : [])]
  return (
    <AppShell projectId={project.id} tab="ajustes">
      <Head title={t('settings.title')} />
      <div className="mx-auto w-full max-w-[1040px]">
        <PageHeading question={t('settings.title')} answer={project.name} />
        <nav aria-label={t('settings.sections')} className="mb-8 flex max-w-full gap-1 overflow-x-auto rounded-lg bg-paper-2 p-1 sm:inline-flex">
          {tabs.map((v) => (
            <Link key={v} href={`/projects/${project.id}/configuracoes/${v}`} preserveScroll aria-current={tab === v ? 'page' : undefined} className={cn('inline-flex h-8 shrink-0 items-center rounded-md px-3 text-sm whitespace-nowrap transition-colors', tab === v ? 'bg-paper-3 font-medium text-ink shadow-sm' : 'text-muted-foreground hover:text-ink')}>
              {t(`settings.tabs.${v}`)}
            </Link>
          ))}
        </nav>
        <div>
          {tab === 'perfil' && <Profile {...props} />}
          {tab === 'avisos' && <Notices {...props} />}
          {tab === 'usuarios' && <Users {...props} />}
          {tab === 'areas' && <Areas {...props} />}
          {tab === 'quadro' && <BoardTab {...props} />}
          {tab === 'projeto' && <ProjectTab {...props} />}
          {tab === 'historico' && <HistoryTab {...props} />}
          {tab === 'sistema' && props.smtp && <SystemTab smtp={props.smtp} />}
          {tab === 'sistema' && props.aiSystem && <AiSystemTab ai={props.aiSystem} />}
        </div>
      </div>
    </AppShell>
  )
}

const roleLabel = (i18n: I18n, r: Role) => i18n.list(`roles.${r}` as Key)

function Profile({ colors, project, permission, apiTokens, mcpUrl }: Props) {
  const i18n = useI18n()
  const { t } = i18n
  const { auth, locales } = usePage().props
  const user = auth!.user
  const [color, setColor] = useState<Color>(user.color)
  const [locale, setLocale] = useState(user.locale ?? '')
  const [email, setEmail] = useState(user.email)
  const [ini, setIni] = useState(user.avatarInitials ?? '')
  // Área da própria pessoa neste projeto: grava na hora, fora do formulário do perfil.
  const myArea = project.members.find((m) => m.id === user.id)?.areaId ?? null
  // Trocar o e-mail pede a senha atual (o servidor confere).
  const emailChanged = email.trim().toLowerCase() !== user.email
  const role = permission.role ? roleLabel(i18n, permission.role) : null
  return (
    <div className="grid gap-8">
      <ProfilePhoto color={color} initials={ini.replace(/\s+/g, '').toUpperCase() || user.autoInitials} />
      <Form action="/profile" method="patch" options={{ preserveScroll: true }} resetOnSuccess={['password_challenge']} className="grid gap-5">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-4 sm:grid-cols-2">
              <div className="grid content-start gap-1.5">
                <Label htmlFor="p-name">{t('auth.name')}</Label>
                <Input id="p-name" name="name" defaultValue={user.name} required />
                {errors.name && <p className="text-xs text-danger-2">{errors.name}</p>}
              </div>
              <div className="grid content-start gap-1.5">
                <Label htmlFor="p-email">{t('auth.email')}</Label>
                <Input id="p-email" name="email_address" type="email" value={email} onChange={(e) => setEmail(e.target.value)} required />
                {errors.email_address && <p className="text-xs text-danger-2">{errors.email_address}</p>}
              </div>
              {(emailChanged || errors.password_challenge) && (
                <div className="grid content-start gap-1.5 sm:col-start-2">
                  <Label htmlFor="p-email-current">{t('settings.profile.currentPassword')}</Label>
                  <Input id="p-email-current" name="password_challenge" type="password" autoComplete="current-password" required={emailChanged} aria-describedby="p-email-hint" />
                  <p id="p-email-hint" className="text-xs text-muted-foreground">
                    {t('settings.profile.emailHint')}
                  </p>
                  {errors.password_challenge && <p className="text-xs text-danger-2">{errors.password_challenge}</p>}
                </div>
              )}
              <div className="grid content-start gap-1.5">
                <Label htmlFor="p-job">{t('settings.profile.job')}</Label>
                <Input id="p-job" name="job" defaultValue={user.job ?? ''} />
              </div>
              <div className="grid content-start gap-1.5">
                <Label htmlFor="p-area">{t('settings.profile.area')}</Label>
                <Select value={myArea ? String(myArea) : 'none'} onValueChange={(v) => send('patch', `/projects/${project.id}/membership`, { area_id: v === 'none' ? null : v })}>
                  <SelectTrigger id="p-area" className="w-full" aria-label={t('settings.profile.area')}>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">{t('common.noArea')}</SelectItem>
                    {project.areas.map((a) => (
                      <SelectItem key={a.id} value={String(a.id)}>
                        {a.name}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                <p className="text-xs text-muted-foreground">{t('settings.profile.areaHint', { project: project.name })}</p>
              </div>
              <div className="grid content-start gap-1.5">
                <Label htmlFor="p-initials">{t('settings.profile.initials')}</Label>
                <Input id="p-initials" name="avatar_initials" value={ini} maxLength={3} placeholder={user.autoInitials} autoComplete="off" onChange={(e) => setIni(e.target.value)} aria-describedby="p-initials-hint" />
                <p id="p-initials-hint" className="text-xs text-muted-foreground">
                  {t('settings.profile.initialsHint')}
                </p>
                {errors.avatar_initials && <p className="text-xs text-danger-2">{errors.avatar_initials}</p>}
              </div>
              <div className="grid content-start gap-1.5">
                <Label htmlFor="p-locale">{t('settings.profile.language')}</Label>
                <input type="hidden" name="locale" value={locale} />
                <Select value={locale || 'auto'} onValueChange={(v) => setLocale(v === 'auto' ? '' : v)}>
                  <SelectTrigger id="p-locale" className="w-full" aria-label={t('settings.profile.language')}>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="auto">{t('nav.auto')}</SelectItem>
                    {locales.map((l) => (
                      <SelectItem key={l} value={l}>
                        {t(`locales.${l}` as Key)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            </div>
            <fieldset>
              <legend className="mb-2 text-sm font-medium">{t('settings.profile.color')}</legend>
              <input type="hidden" name="color" value={color} />
              <div className="flex flex-wrap gap-2">
                {colors.map((c) => (
                  <button key={c} type="button" aria-pressed={color === c} aria-label={t(`colors.${c}`)} onClick={() => setColor(c)} className={cn('size-9 rounded-full ring-offset-2 ring-offset-paper', color === c && 'ring-2 ring-ink')} style={{ background: COLORS[c].bg, border: `2px solid ${COLORS[c].dot}` }} />
                ))}
              </div>
            </fieldset>
            <div>
              <Button type="submit" disabled={processing}>
                {t('settings.profile.save')}
              </Button>
            </div>
          </>
        )}
      </Form>
      <PasswordForm />
      <McpTokens tokens={apiTokens} url={mcpUrl} />
      {role && (
        <section className="border-t pt-6">
          <h2 className="font-semibold">{t('settings.profile.roleTitle', { role: role[0] })}</h2>
          <p className="mt-1 text-sm text-ink-3">{role[1]}</p>
        </section>
      )}
      <LeaveProject project={project} />
    </div>
  )
}

// Reduz a foto no navegador (quadrado de 256px): o envio fica pequeno e o servidor só confere.
async function shrinkPhoto(file: File): Promise<File> {
  const bitmap = await createImageBitmap(file)
  const side = Math.min(bitmap.width, bitmap.height)
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 256
  canvas.getContext('2d')!.drawImage(bitmap, (bitmap.width - side) / 2, (bitmap.height - side) / 2, side, side, 0, 0, 256, 256)
  bitmap.close()
  const toBlob = (type: string, quality: number) => new Promise<Blob | null>((ok) => canvas.toBlob(ok, type, quality))
  // Navegador sem WebP devolve PNG; aí JPEG fica menor.
  const webp = await toBlob('image/webp', 0.85)
  const blob = webp?.type === 'image/webp' ? webp : await toBlob('image/jpeg', 0.88)
  if (!blob) throw new Error('photo')
  return new File([blob], `avatar.${blob.type.split('/')[1]}`, { type: blob.type })
}

function ProfilePhoto({ color, initials }: { color: Color; initials: string }) {
  const { t } = useI18n()
  const user = usePage().props.auth!.user
  const [busy, setBusy] = useState(false)
  const input = useRef<HTMLInputElement>(null)
  const label = user.avatarUrl ? t('settings.profile.changePhoto') : t('settings.profile.addPhoto')
  const pick = async (file?: File) => {
    if (!file) return
    setBusy(true)
    try {
      const avatar = await shrinkPhoto(file)
      router.post('/profile/avatar', { _method: 'patch', avatar }, { preserveScroll: true, onFinish: () => setBusy(false) })
    } catch {
      setBusy(false)
      toast.error(t('settings.profile.photoError'))
    }
  }
  return (
    <div className="flex flex-wrap items-center gap-4">
      <button type="button" onClick={() => input.current?.click()} disabled={busy} className="group relative rounded-full" aria-label={label}>
        <Avatar person={{ ...user, color, initials }} className="size-16 text-xl" />
        <span className="absolute inset-0 flex items-center justify-center rounded-full bg-black/45 text-white opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100">
          <Camera className="size-5" aria-hidden="true" />
        </span>
      </button>
      <div className="min-w-0 flex-1">
        <h2 className="text-lg font-semibold">{user.name}</h2>
        <p className="text-xs text-muted-foreground">{t('settings.profile.photoHint')}</p>
        <div className="mt-2 flex flex-wrap gap-2">
          <Button type="button" variant="outline" size="sm" disabled={busy} onClick={() => input.current?.click()}>
            <Camera /> {label}
          </Button>
          {user.avatarUrl && (
            <Button type="button" variant="ghost" size="sm" disabled={busy} onClick={() => send('delete', '/profile/avatar')}>
              <Trash2 /> {t('settings.profile.removePhoto')}
            </Button>
          )}
        </div>
      </div>
      <input
        ref={input}
        type="file"
        accept="image/png,image/jpeg,image/webp"
        className="hidden"
        onChange={(e) => {
          pick(e.target.files?.[0])
          e.target.value = ''
        }}
      />
    </div>
  )
}

// Troca de senha à parte: sempre pede a atual e a confirmação da nova.
function PasswordForm() {
  const { t } = useI18n()
  return (
    <Form action="/profile" method="patch" options={{ preserveScroll: true }} resetOnSuccess className="grid gap-4 border-t pt-6">
      {({ processing, errors }) => (
        <>
          <div>
            <h2 className="font-semibold">{t('settings.profile.password')}</h2>
            <p className="text-sm text-muted-foreground">{t('settings.profile.passwordHint')}</p>
          </div>
          <div className="grid gap-4 sm:grid-cols-3">
            <div className="grid content-start gap-1.5">
              <Label htmlFor="p-current">{t('settings.profile.currentPassword')}</Label>
              <Input id="p-current" name="password_challenge" type="password" autoComplete="current-password" required />
              {errors.password_challenge && <p className="text-xs text-danger-2">{errors.password_challenge}</p>}
            </div>
            <div className="grid content-start gap-1.5">
              <Label htmlFor="p-pass">{t('settings.profile.newPassword')}</Label>
              <Input id="p-pass" name="password" type="password" autoComplete="new-password" minLength={8} required />
              {errors.password && <p className="text-xs text-danger-2">{errors.password}</p>}
            </div>
            <div className="grid content-start gap-1.5">
              <Label htmlFor="p-pass2">{t('settings.profile.confirmPassword')}</Label>
              <Input id="p-pass2" name="password_confirmation" type="password" autoComplete="new-password" minLength={8} required />
              {errors.password_confirmation && <p className="text-xs text-danger-2">{errors.password_confirmation}</p>}
            </div>
          </div>
          <div>
            <Button type="submit" variant="outline" disabled={processing}>
              {t('settings.profile.changePassword')}
            </Button>
          </div>
        </>
      )}
    </Form>
  )
}

// Qualquer membro pode sair; o servidor recusa se for o último administrador.
function LeaveProject({ project }: { project: Props['project'] }) {
  const { t } = useI18n()
  return (
    <section className="border-t pt-6">
      <h2 className="font-semibold">{t('settings.leave.title')}</h2>
      <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.leave.hint', { project: project.name })}</p>
      <Dialog>
        <DialogTrigger asChild>
          <Button variant="outline">
            <LogOut /> {t('settings.leave.button')}
          </Button>
        </DialogTrigger>
        <DialogContent className="bg-paper-3 sm:max-w-[440px]">
          <DialogHeader>
            <DialogTitle>{t('settings.leave.confirm', { project: project.name })}</DialogTitle>
            <DialogDescription>{t('settings.leave.hint', { project: project.name })}</DialogDescription>
          </DialogHeader>
          <DialogFooter>
            <DialogClose asChild>
              <Button variant="ghost">{t('common.cancel')}</Button>
            </DialogClose>
            <Button variant="destructive" onClick={() => router.delete(`/projects/${project.id}/membership`)}>
              {t('settings.leave.confirmBtn')}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </section>
  )
}

function Notices({ notificationKinds, mailOnlyKinds, preferences }: Props) {
  const i18n = useI18n()
  const { t } = i18n
  const user = usePage().props.auth!.user
  return (
    <section className="rounded-xl border bg-paper-3">
      <div className="grid grid-cols-[1fr_80px_80px] gap-3 border-b px-5 py-3 text-xs text-muted-foreground">
        <span>{t('settings.notices.forUser', { name: user.name })}</span>
        <span className="text-center">{t('settings.notices.bell')}</span>
        <span className="text-center">{t('settings.notices.mail')}</span>
      </div>
      {notificationKinds.map((kind) => {
        const [name, text] = i18n.list(`notices.prefs.${kind}` as Key)
        return (
          <div key={kind} className="grid grid-cols-[1fr_80px_80px] items-center gap-3 border-b px-5 py-3 last:border-0">
            <span>
              <span className="block text-sm font-medium">{name}</span>
              <span className="block text-xs text-muted-foreground">{text}</span>
            </span>
            {(['bell', 'mail'] as const).map((ch) => (
              <span key={ch} className="flex justify-center">
                {/* Tipo só de e-mail (resumo semanal): não há aviso no sino para ligar. */}
                {ch === 'bell' && mailOnlyKinds.includes(kind) ? (
                  <span className="text-xs text-muted-foreground" title={t('settings.notices.mailOnly')}>
                    —<span className="sr-only">{t('settings.notices.mailOnly')}</span>
                  </span>
                ) : (
                  <Switch checked={preferences[kind][ch]} aria-label={t(ch === 'bell' ? 'settings.notices.bellOf' : 'settings.notices.mailOf', { name })} onCheckedChange={(v) => send('patch', '/notification_preferences', { kind, [ch]: v })} />
                )}
              </span>
            ))}
          </div>
        )
      })}
    </section>
  )
}

function Users({ project, roles, instantInvite }: Props) {
  const i18n = useI18n()
  const { t } = i18n
  const page = usePage()
  const me = page.props.auth!.user.id
  const access = page.flash.access
  const [role, setRole] = useState<Role>('colaborador')
  const [instant, setInstant] = useState(instantInvite)
  const roleSelect = (value: Role, onChange: (v: string) => void, label: string) => (
    <Select value={value} onValueChange={onChange}>
      <SelectTrigger className="w-full bg-paper" aria-label={label}>
        <SelectValue />
      </SelectTrigger>
      <SelectContent>
        {roles.map((k) => (
          <SelectItem key={k} value={k}>
            {roleLabel(i18n, k)[0]}
          </SelectItem>
        ))}
      </SelectContent>
    </Select>
  )
  return (
    <div className="grid gap-6">
      {access && <TemporaryAccess {...access} />}
      <section className="overflow-x-auto rounded-xl border bg-paper-3">
        <div className="min-w-[680px]">
          <div className="grid grid-cols-[36px_1fr_1fr_150px_150px_40px] gap-3 border-b px-4 py-2 text-xs text-muted-foreground">
            <span />
            <span>{t('settings.users.name')}</span>
            <span>{t('settings.users.email')}</span>
            <span>{t('settings.users.area')}</span>
            <RoleHeading roles={roles} />
            <span />
          </div>
          {project.members.map((m) => (
            <div key={m.id} className="grid grid-cols-[36px_1fr_1fr_150px_150px_40px] items-center gap-3 border-b px-4 py-2 last:border-0">
              <Faces people={[m]} />
              <span className="truncate text-sm">{m.name}</span>
              <span className="truncate text-xs text-muted-foreground">{m.email}</span>
              <Select value={m.areaId ? String(m.areaId) : 'none'} onValueChange={(v) => send('patch', `/projects/${project.id}/memberships/${m.membershipId}`, { area_id: v === 'none' ? null : v })}>
                <SelectTrigger className="w-full bg-paper" aria-label={t('settings.users.areaOf', { name: m.name })}>
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">{t('common.noArea')}</SelectItem>
                  {project.areas.map((a) => (
                    <SelectItem key={a.id} value={String(a.id)}>
                      {a.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
              {roleSelect(m.role, (v) => send('patch', `/projects/${project.id}/memberships/${m.membershipId}`, { role: v }), t('settings.users.roleOf', { name: m.name }))}
              {m.id !== me ? (
                <Button variant="ghost" size="icon-sm" aria-label={t('settings.users.removeFrom', { name: m.name })} onClick={() => send('delete', `/projects/${project.id}/memberships/${m.membershipId}`)}>
                  <Trash2 />
                </Button>
              ) : (
                <span />
              )}
            </div>
          ))}
        </div>
      </section>

      {project.invitations.length > 0 && (
        <section aria-labelledby="pendentes-titulo" className="rounded-xl border bg-paper-3">
          <div className="border-b px-4 py-3">
            <h2 id="pendentes-titulo" className="font-semibold">{t('settings.users.pending')}</h2>
            <p className="text-sm text-muted-foreground">{t('settings.users.pendingHint')}</p>
          </div>
          {/* Só o e-mail digitado: nome e cor de quem já tem conta ficam ocultos até o aceite. */}
          <ul>
            {project.invitations.map((inv) => (
              <li key={inv.id} className="flex flex-wrap items-center gap-3 border-b px-4 py-2 last:border-0">
                <span className="min-w-0 flex-1 truncate text-sm">{inv.email}</span>
                <span className="text-xs text-muted-foreground">{roleLabel(i18n, inv.role)[0]}</span>
                {instantInvite && (
                  <Button variant="outline" size="sm" aria-label={t('settings.users.activateFor', { email: inv.email })} onClick={() => send('post', `/projects/${project.id}/memberships/${inv.id}/activate`)}>
                    <KeyRound /> {t('settings.users.activate')}
                  </Button>
                )}
                <Button variant="ghost" size="sm" aria-label={t('settings.users.cancelInviteFor', { email: inv.email })} onClick={() => send('delete', `/projects/${project.id}/memberships/${inv.id}`)}>
                  <X /> {t('settings.users.cancelInvite')}
                </Button>
              </li>
            ))}
          </ul>
        </section>
      )}

      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="mb-1 font-semibold">{t('settings.users.add')}</h2>
        <p className="mb-4 text-sm text-muted-foreground">{instant ? t('settings.users.instantHint') : t('settings.users.addHint')}</p>
        <Form action={`/projects/${project.id}/memberships`} method="post" options={{ preserveScroll: true }} resetOnSuccess className="grid gap-3 sm:grid-cols-[1fr_1fr_170px_auto] sm:items-end">
          {({ processing, errors }) => (
            <>
              <div className="grid gap-1.5">
                <Label htmlFor="m-name">{t('settings.users.name')}</Label>
                <Input id="m-name" name="name" />
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="m-email">{t('settings.users.email')}</Label>
                <Input id="m-email" name="email" type="email" required />
                {(errors.email_address || errors.user_id) && <p className="text-xs text-danger-2">{errors.email_address || t('settings.users.alreadyIn')}</p>}
              </div>
              <div className="grid gap-1.5">
                <RoleHeading roles={roles} label />
                <input type="hidden" name="role" value={role} />
                {roleSelect(role, (v) => setRole(v as Role), t('settings.users.newRole'))}
              </div>
              <Button type="submit" disabled={processing}>
                {instant ? t('settings.users.instantBtn') : t('settings.users.addBtn')}
              </Button>
              {instantInvite && (
                <div className="flex items-center gap-2 sm:col-span-full">
                  {instant && <input type="hidden" name="instant" value="1" />}
                  <Checkbox id="m-instant" checked={instant} onCheckedChange={(v) => setInstant(!!v)} />
                  <Label htmlFor="m-instant" className="font-normal">{t('settings.users.instant')}</Label>
                </div>
              )}
            </>
          )}
        </Form>
      </section>

    </div>
  )
}

// Senha provisória recém-criada: aparece uma vez só, para passar à pessoa por mensagem.
function TemporaryAccess({ email, password }: { email: string; password: string }) {
  const { t } = useI18n()
  const text = t('settings.users.accessMessage', { url: window.location.origin, email, password })
  const copy = () => navigator.clipboard?.writeText(text).then(() => toast.success(t('settings.mcp.copied')))
  return (
    <section role="status" className="grid gap-2 rounded-xl border border-brand bg-brand-50 p-4">
      <p className="text-sm font-medium text-ink">{t('settings.users.accessTitle', { email })}</p>
      <div className="flex max-w-[560px] gap-2">
        <Input readOnly value={password} aria-label={t('settings.users.tempPassword')} className="bg-paper font-mono" />
        <Button type="button" onClick={copy}>{t('settings.users.copyMessage')}</Button>
      </div>
      <p className="text-xs text-ink-3">{t('settings.users.accessHint')}</p>
    </section>
  )
}

// "Tipo de cadastro" com um ícone que explica cada tipo ao passar o mouse ou focar.
function RoleHeading({ roles, label }: { roles: Role[]; label?: boolean }) {
  const i18n = useI18n()
  const { t } = i18n
  return (
    <span className={cn('inline-flex items-center gap-1', label && 'text-sm leading-none font-medium')}>
      {t('settings.users.role')}
      <Tooltip>
        <TooltipTrigger asChild>
          <button type="button" className="-my-1 inline-flex size-5 items-center justify-center rounded-full text-muted-foreground hover:text-ink" aria-label={t('settings.users.rolesInfo')}>
            <Info className="size-3.5" aria-hidden="true" />
          </button>
        </TooltipTrigger>
        <TooltipContent side="bottom" className="max-w-[320px] p-3">
          <dl className="grid gap-2 text-left">
            {roles.map((k) => {
              const [name, text] = roleLabel(i18n, k)
              return (
                <div key={k}>
                  <dt className="font-semibold">{name}</dt>
                  <dd className="opacity-80">{text}</dd>
                </div>
              )
            })}
          </dl>
        </TooltipContent>
      </Tooltip>
    </span>
  )
}

function Areas({ project }: Props) {
  const { t } = useI18n()
  const [name, setName] = useState('')
  return (
    <section className="rounded-xl border bg-paper-3 p-5">
      <ul className="divide-y">
        {project.areas.map((a) => (
          <AreaRow key={a.id} projectId={project.id} area={a} />
        ))}
      </ul>
      <form
        className="mt-4 flex gap-2"
        onSubmit={(e) => {
          e.preventDefault()
          if (name.trim()) send('post', `/projects/${project.id}/areas`, { name }, { onSuccess: () => setName('') })
        }}
      >
        <Input placeholder={t('settings.areas.new')} value={name} onChange={(e) => setName(e.target.value)} aria-label={t('settings.areas.new')} />
        <Button type="submit">{t('common.add')}</Button>
      </form>
      <p className="mt-3 text-xs text-muted-foreground">{t('settings.areas.hint')}</p>
    </section>
  )
}

function AreaRow({ projectId, area }: { projectId: number; area: { id: number; name: string; uses: number } }) {
  const { t } = useI18n()
  const [v, setV] = useState(area.name)
  return (
    <li className="flex items-center gap-3 py-2">
      <Input value={v} onChange={(e) => setV(e.target.value)} onBlur={() => v.trim() && v !== area.name && send('patch', `/projects/${projectId}/areas/${area.id}`, { name: v })} aria-label={t('settings.areas.nameOf', { name: area.name })} className="max-w-[320px]" />
      <span className="flex-1 text-xs text-muted-foreground">{area.uses ? t('n.uses', { count: area.uses }) : t('settings.areas.noUse')}</span>
      <Button variant="ghost" size="icon-sm" disabled={area.uses > 0} aria-label={t('settings.areas.removeName', { name: area.name })} onClick={() => send('delete', `/projects/${projectId}/areas/${area.id}`)}>
        <Trash2 />
      </Button>
    </li>
  )
}

// Nomes e cores das etapas e colunas da lista, por projeto.
function BoardTab({ project, stageColors, listColumns }: Props) {
  return <BoardEditor projectId={project.id} board={project.board} stageColors={stageColors} allColumns={listColumns} ice={project.prioritization} />
}

// Tokens pessoais do MCP. O token em texto só aparece logo depois de criado (flash).
function McpTokens({ tokens, url }: { tokens: ApiToken[]; url: string }) {
  const { t, fmt } = useI18n()
  const { flash } = usePage()
  const fresh = flash.apiToken
  const copy = (text: string) => navigator.clipboard?.writeText(text).then(() => toast.success(t('settings.mcp.copied')))
  const command = `claude mcp add --transport http rumo ${url} --header "Authorization: Bearer ${fresh?.token ?? '<token>'}"`
  return (
    <section className="grid gap-4 border-t pt-6" aria-labelledby="mcp-title">
      <div>
        <h2 id="mcp-title" className="font-semibold">{t('settings.mcp.title')}</h2>
        <p className="mt-1 text-sm text-ink-3">{t('settings.mcp.hint')}</p>
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="mcp-url">{t('settings.mcp.url')}</Label>
        <div className="flex max-w-[560px] gap-2">
          <Input id="mcp-url" readOnly value={url} className="font-mono text-xs" />
          <Button type="button" variant="outline" onClick={() => copy(url)}>{t('settings.mcp.copy')}</Button>
        </div>
      </div>
      {fresh && (
        <div className="grid gap-2 rounded-xl border border-brand bg-brand-50 p-4" role="status">
          <p className="text-sm font-medium text-ink">{t('settings.mcp.newToken')}</p>
          <div className="flex gap-2">
            <Input readOnly value={fresh.token} aria-label={t('settings.mcp.newToken')} className="bg-paper font-mono text-xs" />
            <Button type="button" onClick={() => copy(fresh.token)}>{t('settings.mcp.copy')}</Button>
          </div>
          <p className="text-xs text-ink-3">{t('settings.mcp.howTo')}</p>
          <code className="block overflow-x-auto rounded-md bg-paper p-2 font-mono text-xs whitespace-pre">{command}</code>
        </div>
      )}
      {tokens.length === 0 ? (
        <p className="text-sm text-muted-foreground">{t('settings.mcp.empty')}</p>
      ) : (
        <ul className="divide-y rounded-xl border bg-paper-3">
          {tokens.map((tk) => (
            <li key={tk.id} className="flex flex-wrap items-center gap-x-4 gap-y-1 px-4 py-3 text-sm">
              <span className="min-w-0 flex-1 truncate font-medium">{tk.name}</span>
              {tk.agent && <span className="rounded-full border px-2 py-0.5 text-xs text-ink-3">{t('settings.mcp.agentBadge')}</span>}
              <span className="text-xs text-muted-foreground">{t('settings.mcp.created', { date: fmt(tk.createdAt) })}</span>
              <span className="text-xs text-muted-foreground">{tk.lastUsedAt ? t('settings.mcp.lastUsed', { date: fmt(tk.lastUsedAt) }) : t('settings.mcp.never')}</span>
              <Button variant="ghost" size="sm" className="text-danger-2" aria-label={t('settings.mcp.revokeOf', { name: tk.name })} onClick={() => router.delete(`/api_tokens/${tk.id}`, { preserveScroll: true })}>
                {t('settings.mcp.revoke')}
              </Button>
            </li>
          ))}
        </ul>
      )}
      <Form action="/api_tokens" method="post" options={{ preserveScroll: true }} resetOnSuccess className="flex max-w-[560px] flex-wrap items-end gap-2">
        {({ processing, errors }) => (
          <>
            <div className="grid min-w-[220px] flex-1 gap-1.5">
              <Label htmlFor="mcp-name">{t('settings.mcp.name')}</Label>
              <Input id="mcp-name" name="name" required maxLength={60} placeholder={t('settings.mcp.namePlaceholder')} aria-invalid={!!errors.name} />
              {errors.name && <p className="text-xs text-danger-2">{errors.name}</p>}
            </div>
            <Button type="submit" variant="outline" disabled={processing}>{t('settings.mcp.create')}</Button>
            {/* Token de agente: rotina agendada, sem pessoa conferindo; o histórico mostra a origem IA. */}
            <Label htmlFor="mcp-agent" className="flex basis-full items-start gap-2 text-sm font-normal text-ink-2">
              <Checkbox id="mcp-agent" name="agent" value="1" className="mt-0.5" />
              <span>{t('settings.mcp.agent')}<span className="block text-xs text-ink-3">{t('settings.mcp.agentHint')}</span></span>
            </Label>
          </>
        )}
      </Form>
    </section>
  )
}

function ProjectTab({ project, flows, lockModes, prioritizations, ai }: Props) {
  const { t } = useI18n()
  const [confirm, setConfirm] = useState('')
  return (
    <div className="grid gap-6">
      <Form action={`/projects/${project.id}`} method="patch" headers={{ 'X-Rumo-Via': 'settings' }} options={{ preserveScroll: true }} className="grid gap-4 rounded-xl border bg-paper-3 p-5">
        {({ processing }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-name">{t('settings.project.name')}</Label>
              <Input id="pr-name" name="name" defaultValue={project.name} required />
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-ice">{t('settings.project.ice')}</Label>
              <select id="pr-ice" name="ice_mode" defaultValue={project.iceMode} className="h-9 max-w-[360px] rounded-md border border-input bg-paper px-2 text-sm text-ink">
                <option value="media">{t('settings.project.media')}</option>
                <option value="produto">{t('settings.project.produto')}</option>
              </select>
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-flow">{t('settings.project.flow')}</Label>
              <select id="pr-flow" name="flow" defaultValue={project.flow} className="h-9 max-w-[560px] rounded-md border border-input bg-paper px-2 text-sm text-ink">
                {flows.map((f) => (
                  <option key={f} value={f}>{t(`settings.project.flows.${f}`)}</option>
                ))}
              </select>
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-lock">{t('settings.project.lock')}</Label>
              <select id="pr-lock" name="lock_mode" defaultValue={project.lockMode} aria-describedby="pr-lock-hint" className="h-9 max-w-[560px] rounded-md border border-input bg-paper px-2 text-sm text-ink">
                {lockModes.map((m) => (
                  <option key={m} value={m}>{t(`settings.project.locks.${m}`)}</option>
                ))}
              </select>
              <p id="pr-lock-hint" className="text-xs text-muted-foreground">{t('settings.project.lockHint')}</p>
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-stale">{t('team.staleDays')}</Label>
              <Input id="pr-stale" name="status_stale_days" type="number" min={1} max={60} defaultValue={project.staleDays} aria-describedby="pr-stale-hint" className="max-w-[120px]" />
              <p id="pr-stale-hint" className="text-xs text-muted-foreground">{t('team.staleDaysHint')}</p>
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-prio">{t('prioritization.label')}</Label>
              <select id="pr-prio" name="prioritization" defaultValue={project.prioritization} aria-describedby="pr-prio-hint" className="h-9 max-w-[560px] rounded-md border border-input bg-paper px-2 text-sm text-ink">
                {prioritizations.map((m) => (
                  <option key={m} value={m}>{t(`prioritization.methods.${m}`)}</option>
                ))}
              </select>
              <p id="pr-prio-hint" className="text-xs text-muted-foreground">{t('prioritization.hint')}</p>
            </div>
            <div className="flex items-start gap-2">
              <input type="hidden" name="require_root_cause" value="0" />
              <input id="pr-root-cause" type="checkbox" name="require_root_cause" value="1" defaultChecked={project.requireRootCause} className="mt-0.5 size-4 accent-brand" />
              <div className="grid gap-0.5">
                <Label htmlFor="pr-root-cause">{t('why.require')}</Label>
                <p className="text-xs text-muted-foreground">{t('why.requireHint')}</p>
              </div>
            </div>
            <div>
              <Button type="submit" disabled={processing}>
                {t('common.save')}
              </Button>
            </div>
          </>
        )}
      </Form>

      {ai && <AiSection projectId={project.id} ai={ai} />}

      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="font-semibold">{t('settings.project.import')}</h2>
        <p className="mt-1 mb-3 text-sm text-muted-foreground">{t('settings.project.importHint')}</p>
        <ImportPreview projectId={project.id} />
        <a href={`/projects/${project.id}/import/template`} className="mt-2 inline-block text-sm text-brand underline-offset-2 hover:underline">
          {t('settings.project.template')}
        </a>
      </section>

      <section className="rounded-xl border border-danger-100 bg-danger-50 p-5">
        <h2 className="font-semibold text-danger-2">{t('settings.project.remove')}</h2>
        <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.project.removeHint')}</p>
        <div className="flex flex-wrap gap-2">
          <Input value={confirm} onChange={(e) => setConfirm(e.target.value)} aria-label={t('settings.project.confirmName')} className="max-w-[320px] bg-paper" />
          <Button variant="destructive" disabled={confirm !== project.name} onClick={() => router.delete(`/projects/${project.id}`)}>
            {t('settings.project.remove')}
          </Button>
        </div>
      </section>
    </div>
  )
}

// IA do projeto: só admin liga, com aviso de que os dados vão para um provedor externo.
function AiSection({ projectId, ai }: { projectId: number; ai: AiSettings }) {
  const { t } = useI18n()
  const usd = (cents: number) => (cents / 100).toFixed(2)
  return (
    <section className="rounded-xl border bg-paper-3 p-5" aria-labelledby="ai-title">
      <h2 id="ai-title" className="font-semibold">{t('ai.title')}</h2>
      <p className="mt-1 text-sm text-muted-foreground">{t('ai.hint')}</p>
      <p className="mt-3 flex gap-2 rounded-md border bg-paper p-3 text-sm text-ink-3">
        <ShieldAlert className="mt-0.5 size-4 shrink-0" aria-hidden /> {t('ai.warning')}
      </p>
      <Form action={`/projects/${projectId}`} method="patch" headers={{ 'X-Rumo-Via': 'settings' }} options={{ preserveScroll: true }} className="mt-4 grid gap-4">
        {({ processing }) => (
          <>
            <div className="flex items-center gap-2">
              <input type="hidden" name="ai_enabled" value="0" />
              <input id="pr-ai" type="checkbox" name="ai_enabled" value="1" defaultChecked={ai.enabled} className="size-4 accent-brand" />
              <Label htmlFor="pr-ai">{t('ai.enable')}</Label>
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-ai-limit">{t('ai.limit')}</Label>
              <Input id="pr-ai-limit" name="ai_monthly_limit_usd" inputMode="decimal" defaultValue={ai.limitUsd ?? ''} aria-describedby="pr-ai-limit-hint" className="max-w-[160px]" />
              <p id="pr-ai-limit-hint" className="text-xs text-muted-foreground">{t('ai.limitHint')}</p>
            </div>
            <div>
              <Button type="submit" disabled={processing}>
                {t('common.save')}
              </Button>
            </div>
          </>
        )}
      </Form>
      <div className="mt-4 border-t pt-3 text-sm">
        <span className="text-muted-foreground">{t('ai.usage')}: </span>
        <span className="font-medium text-ink">{t('ai.usageValue', { spent: usd(ai.spentCents), calls: ai.calls })}</span>
        {ai.limitCents != null && <span className="text-muted-foreground"> {t('ai.ofLimit', { limit: usd(ai.limitCents) })}</span>}
        {ai.exceeded && <p className="mt-1 text-danger-2">{t('ai.exceeded')}</p>}
      </div>
    </section>
  )
}

function HistoryTab({ project, log }: Props) {
  const i18n = useI18n()
  const { t, fmt } = i18n
  const stage = (n: number) => stageName(i18n, project, n)
  const page = log?.page ?? 1
  const go = (p: number) => router.visit(`/projects/${project.id}/configuracoes/historico?page=${p}`, { preserveScroll: false, only: ['log'] })
  return (
    <div className="grid gap-6">
      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="mb-2 font-semibold">{t('settings.history.title')}</h2>
        <Deferred data="audit" fallback={<p className="text-sm text-muted-foreground">{t('settings.history.checking')}</p>}>
          <Audit />
        </Deferred>
        <div className="mt-4 flex flex-wrap items-center gap-3">
          <Button variant="outline" asChild>
            <a href={`/projects/${project.id}/historico.json`}>
              <Download /> {t('settings.history.export')}
            </a>
          </Button>
        </div>
        <p className="mt-2 text-xs text-muted-foreground">{t('settings.history.exportHint')}</p>
      </section>

      <section className="overflow-x-auto rounded-xl border bg-paper-3">
        {!log?.entries.length ? (
          <p className="p-5 text-sm text-muted-foreground">{t('settings.history.empty')}</p>
        ) : (
          <table className="w-full min-w-[720px] text-left text-sm">
            <thead className="border-b text-xs text-muted-foreground">
              <tr>
                <th className="px-4 py-2 font-normal">#</th>
                <th className="px-4 py-2 font-normal">{t('common.dates')}</th>
                <th className="px-4 py-2 font-normal">{t('settings.history.card')}</th>
                <th className="px-4 py-2 font-normal">{t('card.history')}</th>
                <th className="px-4 py-2 font-normal">{t('settings.users.name')}</th>
              </tr>
            </thead>
            <tbody>
              {log.entries.map((e) => {
                const x = logText(i18n, e, stage)
                return (
                  <tr key={e.seq} className="border-b last:border-0 align-top">
                    <td className="px-4 py-2 text-xs text-muted-foreground tabular-nums" title={e.digest}>{e.seq}</td>
                    <td className="px-4 py-2 text-xs whitespace-nowrap">{fmt(e.at)}, {e.at.slice(11, 16)}</td>
                    <td className="max-w-[240px] truncate px-4 py-2 text-xs">
                      {e.cardId ? <Link href={`/projects/${project.id}?card=${e.cardId}`} className="hover:underline">{e.cardTitle}</Link> : '–'}
                    </td>
                    <td className="px-4 py-2 text-xs">
                      <span className="font-medium">{x.label}</span>
                      {x.from ? <span className="text-ink-3"> · {x.from} → </span> : x.to ? <span className="text-ink-3"> · </span> : null}
                      {x.to && <span className="text-ink-3">{x.to}</span>}
                    </td>
                    <td className="px-4 py-2 text-xs whitespace-nowrap text-muted-foreground">{e.by} · {viaText(i18n, e.via)}</td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        )}
      </section>
      {log && log.pages > 1 && (
        <nav className="flex items-center gap-3" aria-label={t('common.page', { page, pages: log.pages })}>
          <Button variant="outline" size="sm" disabled={page <= 1} onClick={() => go(page - 1)}>
            {t('common.previous')}
          </Button>
          <span className="text-sm text-muted-foreground">{t('common.page', { page, pages: log.pages })}</span>
          <Button variant="outline" size="sm" disabled={page >= log.pages} onClick={() => go(page + 1)}>
            {t('common.next')}
          </Button>
        </nav>
      )}
    </div>
  )
}

function Audit() {
  const { t } = useI18n()
  const { audit } = usePage<{ audit: { intact: boolean; count: number; head: string | null } }>().props
  return (
    <div className="grid gap-1">
      {audit.intact ? (
        <p className="flex items-center gap-2 text-sm text-ok-fg">
          <ShieldCheck className="size-4" aria-hidden="true" /> {t('settings.history.intact', { count: audit.count })}
        </p>
      ) : (
        <p className="flex items-center gap-2 text-sm text-danger-2">
          <ShieldAlert className="size-4" aria-hidden="true" /> {t('settings.history.broken')}
        </p>
      )}
      {audit.head && <p className="font-mono text-xs break-all text-muted-foreground">{t('settings.history.head', { hash: audit.head })}</p>}
    </div>
  )
}

// SMTP da instância (só admin do sistema). A senha nunca vem do servidor: em branco mantém a salva.
function SystemTab({ smtp }: { smtp: Smtp }) {
  const { t, fmt } = useI18n()
  const email = usePage().props.auth!.user.email
  const s = smtp.setting
  const [auth, setAuth] = useState<SmtpAuth>(s?.authentication ?? 'plain')
  const [starttls, setStarttls] = useState(s?.enableStarttls ?? true)
  const [removePassword, setRemovePassword] = useState(false)
  return (
    <div className="grid gap-6">
      <Form action="/smtp_setting" method="patch" options={{ preserveScroll: true }} resetOnSuccess={['password']} onSuccess={() => setRemovePassword(false)} className="grid gap-5 rounded-xl border bg-paper-3 p-5">
        {({ processing, errors }) => (
          <>
            <div>
              <h2 className="font-semibold">{t('settings.system.smtp')}</h2>
              <p className="mt-1 text-sm text-ink-3">{t('settings.system.smtpHint')}</p>
              <p className="mt-2 text-sm" data-testid="smtp-source">
                {t('settings.system.source')} <span className="font-medium">{t(`settings.system.sources.${smtp.source}`)}</span>
              </p>
              {s?.updatedAt && <p className="text-xs text-muted-foreground">{t('settings.system.updated', { name: s.updatedBy ?? '–', date: fmt(s.updatedAt) })}</p>}
            </div>
            <div className="grid gap-4 sm:grid-cols-[1fr_120px]">
              <div className="grid gap-1.5">
                <Label htmlFor="smtp-address">{t('settings.system.address')}</Label>
                <Input id="smtp-address" name="address" defaultValue={s?.address ?? ''} placeholder={t('settings.system.addressHint')} required />
                {errors.address && <p className="text-xs text-danger-2">{errors.address}</p>}
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="smtp-port">{t('settings.system.port')}</Label>
                <Input id="smtp-port" name="port" type="number" min={1} max={65535} defaultValue={s?.port ?? 587} required />
                {errors.port && <p className="text-xs text-danger-2">{errors.port}</p>}
              </div>
            </div>
            <div className="grid gap-4 sm:grid-cols-2">
              <div className="grid gap-1.5">
                <Label htmlFor="smtp-username">{t('settings.system.username')}</Label>
                <Input id="smtp-username" name="username" autoComplete="off" defaultValue={s?.username ?? ''} />
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="smtp-password">{t('settings.system.password')}</Label>
                <Input id="smtp-password" name="password" type="password" autoComplete="new-password" disabled={removePassword} placeholder={s?.passwordSet ? t('settings.system.keepPassword') : t('settings.system.noPassword')} />
                {s?.passwordSet && (
                  <label className="flex min-h-9 items-center gap-2 text-sm">
                    <Checkbox checked={removePassword} onCheckedChange={(v) => setRemovePassword(v === true)} />
                    {t('settings.system.removePassword')}
                  </label>
                )}
                <input type="hidden" name="remove_password" value={removePassword ? '1' : '0'} />
              </div>
              <div className="grid gap-1.5">
                <Label>{t('settings.system.authentication')}</Label>
                <input type="hidden" name="authentication" value={auth} />
                <Select value={auth} onValueChange={(v) => setAuth(v as SmtpAuth)}>
                  <SelectTrigger className="w-full bg-paper" aria-label={t('settings.system.authentication')}>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {smtp.authentications.map((a) => (
                      <SelectItem key={a} value={a}>
                        {t(`settings.system.auths.${a}`)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="smtp-from">{t('settings.system.from')}</Label>
                <Input id="smtp-from" name="from_address" defaultValue={s?.fromAddress ?? ''} aria-describedby="smtp-from-hint" />
                <p id="smtp-from-hint" className="text-xs text-muted-foreground">{t('settings.system.fromHint')}</p>
                {errors.from_address && <p className="text-xs text-danger-2">{errors.from_address}</p>}
              </div>
            </div>
            <div className="flex items-start gap-3">
              <input type="hidden" name="enable_starttls" value={starttls ? '1' : '0'} />
              <Switch id="smtp-starttls" checked={starttls} onCheckedChange={setStarttls} aria-describedby="smtp-starttls-hint" />
              <div>
                <Label htmlFor="smtp-starttls">{t('settings.system.starttls')}</Label>
                <p id="smtp-starttls-hint" className="text-xs text-muted-foreground">{t('settings.system.starttlsHint')}</p>
              </div>
            </div>
            <div>
              <Button type="submit" disabled={processing}>
                {t('settings.system.save')}
              </Button>
            </div>
          </>
        )}
      </Form>

      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="font-semibold">{t('settings.system.test')}</h2>
        <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.system.testHint', { email })}</p>
        <Button variant="outline" disabled={smtp.source === 'none'} onClick={() => send('post', '/smtp_setting/test')}>
          <Mail /> {t('settings.system.test')}
        </Button>
      </section>

      {smtp.source === 'interface' && (
        <section className="rounded-xl border bg-paper-3 p-5">
          <h2 className="font-semibold">{t('settings.system.remove')}</h2>
          <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.system.removeHint')}</p>
          <Dialog>
            <DialogTrigger asChild>
              <Button variant="outline">
                <Trash2 /> {t('settings.system.remove')}
              </Button>
            </DialogTrigger>
            <DialogContent className="bg-paper-3 sm:max-w-[440px]">
              <DialogHeader>
                <DialogTitle>{t('settings.system.removeConfirm')}</DialogTitle>
                <DialogDescription>{t('settings.system.removeHint')}</DialogDescription>
              </DialogHeader>
              <DialogFooter>
                <DialogClose asChild>
                  <Button variant="ghost">{t('common.cancel')}</Button>
                </DialogClose>
                <DialogClose asChild>
                  <Button variant="destructive" onClick={() => send('delete', '/smtp_setting')}>
                    {t('settings.system.remove')}
                  </Button>
                </DialogClose>
              </DialogFooter>
            </DialogContent>
          </Dialog>
        </section>
      )}
    </div>
  )
}

const AI_ENV_KEYS: Record<AiProvider, string> = { anthropic: 'ANTHROPIC_API_KEY', openrouter: 'OPENROUTER_API_KEY' }

// IA da instância (só admin do sistema). Cada chave é só de escrita: o campo nasce vazio,
// em branco mantém a salva e a tela só mostra se ela existe, quando e por quem foi salva.
function AiSystemTab({ ai }: { ai: AiSystem }) {
  const { t, fmt } = useI18n()
  const s = ai.setting
  const [provider, setProvider] = useState<AiProvider>(s?.provider ?? ai.providers[0])
  const keyFields = ai.providers.map((p) => `${p}_api_key`)
  return (
    <div className="mt-6 grid gap-6">
      <Form action="/ai_setting" method="patch" headers={{ 'X-Rumo-Via': 'settings' }} options={{ preserveScroll: true }} resetOnSuccess={keyFields} resetOnError={keyFields} className="grid gap-5 rounded-xl border bg-paper-3 p-5">
        {({ processing, errors }) => (
          <>
            <div>
              <h2 className="font-semibold">{t('settings.system.ai.title')}</h2>
              <p className="mt-1 text-sm text-ink-3">{t('settings.system.ai.hint')}</p>
              <p className="mt-2 text-sm" data-testid="ai-source">
                {t('settings.system.source')} <span className="font-medium">{t(`settings.system.ai.sources.${ai.source}`)}</span>
              </p>
            </div>
            <div className="grid gap-4 sm:grid-cols-3">
              <div className="grid gap-1.5">
                <Label>{t('settings.system.ai.provider')}</Label>
                <input type="hidden" name="provider" value={provider} />
                <Select value={provider} onValueChange={(v) => setProvider(v as AiProvider)}>
                  <SelectTrigger className="w-full bg-paper" aria-label={t('settings.system.ai.provider')}>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {ai.providers.map((p) => (
                      <SelectItem key={p} value={p}>
                        {t(`settings.system.ai.providers.${p}`)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                {errors.provider && <p className="text-xs text-danger-2">{errors.provider}</p>}
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="ai-model-fast">{t('settings.system.ai.modelFast')}</Label>
                <Input id="ai-model-fast" name="model_fast" autoComplete="off" defaultValue={s?.modelFast ?? ''} placeholder={ai.defaults[provider].fast} aria-describedby="ai-model-hint" />
                {errors.model_fast && <p className="text-xs text-danger-2">{errors.model_fast}</p>}
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="ai-model-smart">{t('settings.system.ai.modelSmart')}</Label>
                <Input id="ai-model-smart" name="model_smart" autoComplete="off" defaultValue={s?.modelSmart ?? ''} placeholder={ai.defaults[provider].smart} aria-describedby="ai-model-hint" />
                {errors.model_smart && <p className="text-xs text-danger-2">{errors.model_smart}</p>}
              </div>
            </div>
            <p id="ai-model-hint" className="-mt-3 text-xs text-muted-foreground">{t('settings.system.ai.modelHint')}</p>
            <div className="grid gap-4 sm:grid-cols-2">
              {ai.providers.map((p) => {
                const field = `${p}_api_key`
                const saved = ai.keys[p] === 'interface'
                return (
                  <div key={p} className="grid content-start gap-1.5">
                    <Label htmlFor={`ai-key-${p}`}>{t(`settings.system.ai.keys.${p}`)}</Label>
                    <Input id={`ai-key-${p}`} name={field} type="password" autoComplete="new-password" spellCheck={false} placeholder={saved ? t('settings.system.ai.keepKey') : t('settings.system.ai.newKey')} aria-describedby={`ai-key-${p}-status`} />
                    <p id={`ai-key-${p}-status`} className="text-xs text-muted-foreground" data-testid={`ai-key-${p}`}>
                      {saved ? t('settings.system.ai.keySet', { date: s?.updatedAt ? fmt(s.updatedAt) : '–', name: s?.updatedBy ?? '–' }) : ai.keys[p] === 'env' ? t('settings.system.ai.keyEnv', { name: AI_ENV_KEYS[p] }) : t('settings.system.ai.keyNone')}
                    </p>
                    {errors[field as keyof typeof errors] && <p className="text-xs text-danger-2">{errors[field as keyof typeof errors]}</p>}
                  </div>
                )
              })}
            </div>
            <p className="text-xs text-muted-foreground">{t('settings.system.ai.writeOnly')}</p>
            <div>
              <Button type="submit" disabled={processing}>
                {t('settings.system.ai.save')}
              </Button>
            </div>
          </>
        )}
      </Form>

      {ai.providers
        .filter((p) => ai.keys[p] === 'interface')
        .map((p) => (
          <section key={p} className="rounded-xl border bg-paper-3 p-5">
            <h2 className="font-semibold">{t(`settings.system.ai.keys.${p}`)}</h2>
            <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.system.ai.removeKeyHint')}</p>
            <ConfirmButton label={t('settings.system.ai.removeKey')} title={t('settings.system.ai.removeKeyConfirm', { name: t(`settings.system.ai.keys.${p}`) })} description={t('settings.system.ai.removeKeyHint')} onConfirm={() => send('delete', '/ai_setting/key', { provider: p }, { via: 'settings' })} />
          </section>
        ))}

      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="font-semibold">{t('settings.system.ai.test')}</h2>
        <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.system.ai.testHint')}</p>
        <Button variant="outline" disabled={!ai.available} onClick={() => send('post', '/ai_setting/test', {}, { via: 'settings' })}>
          <KeyRound /> {t('settings.system.ai.test')}
        </Button>
      </section>

      {ai.source === 'interface' && (
        <section className="rounded-xl border bg-paper-3 p-5">
          <h2 className="font-semibold">{t('settings.system.ai.remove')}</h2>
          <p className="mt-1 mb-3 text-sm text-ink-3">{t('settings.system.ai.removeHint')}</p>
          <ConfirmButton label={t('settings.system.ai.remove')} title={t('settings.system.ai.removeConfirm')} description={t('settings.system.ai.removeHint')} onConfirm={() => send('delete', '/ai_setting', {}, { via: 'settings' })} />
        </section>
      )}
    </div>
  )
}

// Botão que só age depois de confirmar num diálogo.
function ConfirmButton({ label, title, description, onConfirm }: { label: string; title: string; description: string; onConfirm: () => void }) {
  const { t } = useI18n()
  return (
    <Dialog>
      <DialogTrigger asChild>
        <Button variant="outline">
          <Trash2 /> {label}
        </Button>
      </DialogTrigger>
      <DialogContent className="bg-paper-3 sm:max-w-[440px]">
        <DialogHeader>
          <DialogTitle>{title}</DialogTitle>
          <DialogDescription>{description}</DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="ghost">{t('common.cancel')}</Button>
          </DialogClose>
          <DialogClose asChild>
            <Button variant="destructive" onClick={onConfirm}>
              {label}
            </Button>
          </DialogClose>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  )
}
