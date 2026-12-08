import { useState } from 'react'
import { Deferred, Form, Head, Link, router, usePage } from '@inertiajs/react'
import { ShieldAlert, ShieldCheck, Trash2 } from 'lucide-react'
import type { Color, IceMode, Member, Permission, Role } from '@/types'
import { AppShell, PageHeading } from '@/layouts/app-shell'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Switch } from '@/components/ui/switch'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Faces } from '@/components/rumo/person'
import { send } from '@/lib/actions'
import { COLORS } from '@/lib/rumo'
import { cn } from '@/lib/utils'

type Props = {
  tab: 'perfil' | 'avisos' | 'usuarios' | 'areas' | 'projeto'
  permission: Permission
  project: { id: number; name: string; iceMode: IceMode; areas: { id: number; name: string; uses: number }[]; members: Member[] }
  roles: Record<Role, [string, string]>
  colors: Color[]
  notificationKinds: Record<string, [string, string]>
  preferences: Record<string, { bell: boolean; mail: boolean }>
  audit?: { intact: boolean; count: number }
  templates: string[]
}

export default function Settings(props: Props) {
  const { tab, permission, project } = props
  const tabs = [
    ['perfil', 'Perfil'],
    ['avisos', 'Notificações'],
    ...(permission.admin ? [['usuarios', 'Usuários'], ['areas', 'Áreas'], ['projeto', 'Projeto']] : []),
  ]
  return (
    <AppShell projectId={project.id} tab="ajustes">
      <Head title="Configurações" />
      <PageHeading question="Configurações" answer={project.name} />
      <nav aria-label="Seções" className="mb-6 flex flex-wrap gap-1 border-b">
        {tabs.map(([v, label]) => (
          <Link key={v} href={`/projects/${project.id}/configuracoes/${v}`} preserveScroll aria-current={tab === v ? 'page' : undefined} className={cn('-mb-px border-b-2 px-3 py-2 text-sm', tab === v ? 'border-ink font-medium text-ink' : 'border-transparent text-muted-foreground hover:text-ink')}>
            {label}
          </Link>
        ))}
      </nav>
      <div className="max-w-[880px]">
        {tab === 'perfil' && <Profile {...props} />}
        {tab === 'avisos' && <Notices {...props} />}
        {tab === 'usuarios' && <Users {...props} />}
        {tab === 'areas' && <Areas {...props} />}
        {tab === 'projeto' && <ProjectTab {...props} />}
      </div>
    </AppShell>
  )
}

function Profile({ roles, colors, project, permission }: Props) {
  const user = usePage().props.auth!.user
  const [color, setColor] = useState<Color>(user.color)
  return (
    <Form action="/profile" method="patch" options={{ preserveScroll: true }} className="grid gap-5 rounded-xl border bg-paper-3 p-5">
      {({ processing, errors }) => (
        <>
          <div className="flex items-center gap-3">
            <span className="inline-flex size-12 items-center justify-center rounded-full text-base font-semibold" style={{ background: COLORS[color].bg, color: COLORS[color].fg }}>
              {user.initials}
            </span>
            <div>
              <h2 className="font-semibold">{user.name}</h2>
              <p className="text-sm text-muted-foreground">
                {permission.role ? roles[permission.role][0] : ''} em {project.name}
              </p>
            </div>
          </div>
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="grid gap-1.5">
              <Label htmlFor="p-name">Nome</Label>
              <Input id="p-name" name="name" defaultValue={user.name} required />
              {errors.name && <p className="text-xs text-terra-2">{errors.name}</p>}
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="p-job">Cargo</Label>
              <Input id="p-job" name="job" defaultValue={user.job ?? ''} />
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="p-email">E-mail</Label>
              <Input id="p-email" name="email_address" type="email" defaultValue={user.email} required />
              {errors.email_address && <p className="text-xs text-terra-2">{errors.email_address}</p>}
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="p-pass">Nova senha</Label>
              <Input id="p-pass" name="password" type="password" autoComplete="new-password" placeholder="Deixe em branco para manter" />
              {errors.password && <p className="text-xs text-terra-2">{errors.password}</p>}
            </div>
          </div>
          <fieldset>
            <legend className="mb-2 text-sm font-medium">Cor das iniciais</legend>
            <input type="hidden" name="color" value={color} />
            <div className="flex flex-wrap gap-2">
              {colors.map((c) => (
                <button key={c} type="button" aria-pressed={color === c} aria-label={COLORS[c].label} onClick={() => setColor(c)} className={cn('size-9 rounded-full ring-offset-2', color === c && 'ring-2 ring-ink')} style={{ background: COLORS[c].bg, border: `2px solid ${COLORS[c].dot}` }} />
              ))}
            </div>
          </fieldset>
          <div>
            <Button type="submit" disabled={processing}>
              Salvar perfil
            </Button>
          </div>
        </>
      )}
    </Form>
  )
}

function Notices({ notificationKinds, preferences }: Props) {
  const user = usePage().props.auth!.user
  return (
    <section className="rounded-xl border bg-paper-3">
      <div className="grid grid-cols-[1fr_80px_80px] gap-3 border-b px-5 py-3 text-xs text-muted-foreground">
        <span>O que chega pra {user.name}</span>
        <span className="text-center">No sino</span>
        <span className="text-center">Por e-mail</span>
      </div>
      {Object.entries(notificationKinds).map(([kind, [name, text]]) => (
        <div key={kind} className="grid grid-cols-[1fr_80px_80px] items-center gap-3 border-b px-5 py-3 last:border-0">
          <span>
            <span className="block text-sm font-medium">{name}</span>
            <span className="block text-xs text-muted-foreground">{text}</span>
          </span>
          {(['bell', 'mail'] as const).map((ch) => (
            <span key={ch} className="flex justify-center">
              <Switch checked={preferences[kind][ch]} aria-label={`${name}: ${ch === 'bell' ? 'no sino' : 'por e-mail'}`} onCheckedChange={(v) => send('patch', '/notification_preferences', { kind, [ch]: v })} />
            </span>
          ))}
        </div>
      ))}
    </section>
  )
}

function Users({ project, roles }: Props) {
  const me = usePage().props.auth!.user.id
  const roleSelect = (value: Role, onChange: (v: string) => void, label: string) => (
    <Select value={value} onValueChange={onChange}>
      <SelectTrigger className="w-full bg-paper" aria-label={label}>
        <SelectValue />
      </SelectTrigger>
      <SelectContent>
        {Object.entries(roles).map(([k, [name]]) => (
          <SelectItem key={k} value={k}>
            {name}
          </SelectItem>
        ))}
      </SelectContent>
    </Select>
  )
  const [role, setRole] = useState<Role>('colaborador')
  return (
    <div className="grid gap-6">
      <section className="overflow-x-auto rounded-xl border bg-paper-3">
        <div className="min-w-[680px]">
          <div className="grid grid-cols-[36px_1fr_1fr_150px_150px_40px] gap-3 border-b px-4 py-2 text-xs text-muted-foreground">
            <span />
            <span>Nome</span>
            <span>E-mail</span>
            <span>Área</span>
            <span>Tipo de cadastro</span>
            <span />
          </div>
          {project.members.map((m) => (
            <div key={m.id} className="grid grid-cols-[36px_1fr_1fr_150px_150px_40px] items-center gap-3 border-b px-4 py-2 last:border-0">
              <Faces people={[m]} />
              <span className="truncate text-sm">{m.name}</span>
              <span className="truncate text-xs text-muted-foreground">{m.email}</span>
              <Select value={m.areaId ? String(m.areaId) : 'none'} onValueChange={(v) => send('patch', `/projects/${project.id}/memberships/${m.membershipId}`, { area_id: v === 'none' ? null : v })}>
                <SelectTrigger className="w-full bg-paper" aria-label={`Área de ${m.name}`}>
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Sem área</SelectItem>
                  {project.areas.map((a) => (
                    <SelectItem key={a.id} value={String(a.id)}>
                      {a.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
              {roleSelect(m.role, (v) => send('patch', `/projects/${project.id}/memberships/${m.membershipId}`, { role: v }), `Tipo de cadastro de ${m.name}`)}
              {m.id !== me ? (
                <Button variant="ghost" size="icon-sm" aria-label={`Remover ${m.name} do projeto`} onClick={() => send('delete', `/projects/${project.id}/memberships/${m.membershipId}`)}>
                  <Trash2 />
                </Button>
              ) : (
                <span />
              )}
            </div>
          ))}
        </div>
      </section>

      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="mb-1 font-semibold">Cadastrar pessoa</h2>
        <p className="mb-4 text-sm text-muted-foreground">Quem ainda não tem conta recebe um e-mail para criar a senha.</p>
        <Form action={`/projects/${project.id}/memberships`} method="post" options={{ preserveScroll: true }} resetOnSuccess className="grid gap-3 sm:grid-cols-[1fr_1fr_170px_auto] sm:items-end">
          {({ processing, errors }) => (
            <>
              <div className="grid gap-1.5">
                <Label htmlFor="m-name">Nome</Label>
                <Input id="m-name" name="name" />
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="m-email">E-mail</Label>
                <Input id="m-email" name="email" type="email" required />
                {(errors.email_address || errors.user_id) && <p className="text-xs text-terra-2">{errors.email_address || 'Já está no projeto'}</p>}
              </div>
              <div className="grid gap-1.5">
                <Label>Tipo de cadastro</Label>
                <input type="hidden" name="role" value={role} />
                {roleSelect(role, (v) => setRole(v as Role), 'Tipo de cadastro da nova pessoa')}
              </div>
              <Button type="submit" disabled={processing}>
                Cadastrar
              </Button>
            </>
          )}
        </Form>
      </section>

      <section>
        <h2 className="mb-2 font-semibold">Tipos de cadastro</h2>
        <dl className="grid gap-2 sm:grid-cols-2">
          {Object.entries(roles).map(([k, [name, text]]) => (
            <div key={k} className="rounded-lg border bg-paper-3 p-3">
              <dt className="text-sm font-medium">{name}</dt>
              <dd className="text-xs text-ink-3">{text}</dd>
            </div>
          ))}
        </dl>
      </section>
    </div>
  )
}

function Areas({ project }: Props) {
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
        <Input placeholder="Nova área" value={name} onChange={(e) => setName(e.target.value)} aria-label="Nova área" />
        <Button type="submit">Adicionar</Button>
      </form>
      <p className="mt-3 text-xs text-muted-foreground">Área em uso pode ser renomeada, mas não removida.</p>
    </section>
  )
}

function AreaRow({ projectId, area }: { projectId: number; area: { id: number; name: string; uses: number } }) {
  const [v, setV] = useState(area.name)
  return (
    <li className="flex items-center gap-3 py-2">
      <Input value={v} onChange={(e) => setV(e.target.value)} onBlur={() => v.trim() && v !== area.name && send('patch', `/projects/${projectId}/areas/${area.id}`, { name: v })} aria-label={`Nome da área ${area.name}`} className="max-w-[320px]" />
      <span className="flex-1 text-xs text-muted-foreground">{area.uses ? `${area.uses} ${area.uses === 1 ? 'uso' : 'usos'}` : 'sem uso'}</span>
      <Button variant="ghost" size="icon-sm" disabled={area.uses > 0} aria-label={`Remover ${area.name}`} onClick={() => send('delete', `/projects/${projectId}/areas/${area.id}`)}>
        <Trash2 />
      </Button>
    </li>
  )
}

function ProjectTab({ project }: Props) {
  const [confirm, setConfirm] = useState('')
  return (
    <div className="grid gap-6">
      <Form action={`/projects/${project.id}`} method="patch" options={{ preserveScroll: true }} className="grid gap-4 rounded-xl border bg-paper-3 p-5">
        {({ processing }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="pr-name">Nome do projeto</Label>
              <Input id="pr-name" name="name" defaultValue={project.name} required />
            </div>
            <div className="grid gap-1.5">
              <Label>Cálculo da nota ICE</Label>
              <select name="ice_mode" defaultValue={project.iceMode} className="h-9 max-w-[360px] rounded-md border border-input bg-paper px-2 text-sm" aria-label="Cálculo da nota ICE">
                <option value="media">Média dos três critérios (0 a 10)</option>
                <option value="produto">Produto I × C × F (0 a 1000)</option>
              </select>
            </div>
            <div>
              <Button type="submit" disabled={processing}>
                Salvar
              </Button>
            </div>
          </>
        )}
      </Form>

      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="mb-2 font-semibold">Histórico</h2>
        <Deferred data="audit" fallback={<p className="text-sm text-muted-foreground">Conferindo a sequência…</p>}>
          <Audit />
        </Deferred>
      </section>

      <section className="rounded-xl border border-terra-100 bg-terra-50 p-5">
        <h2 className="font-semibold text-terra-2">Remover projeto</h2>
        <p className="mt-1 mb-3 text-sm text-ink-3">Apaga cards, soluções e histórico. Não tem volta. Digite o nome do projeto para confirmar.</p>
        <div className="flex flex-wrap gap-2">
          <Input value={confirm} onChange={(e) => setConfirm(e.target.value)} aria-label="Nome do projeto para confirmar" className="max-w-[320px] bg-paper" />
          <Button variant="destructive" disabled={confirm !== project.name} onClick={() => router.delete(`/projects/${project.id}`)}>
            Remover projeto
          </Button>
        </div>
      </section>
    </div>
  )
}

function Audit() {
  const { audit } = usePage<{ audit: { intact: boolean; count: number } }>().props
  return audit.intact ? (
    <p className="flex items-center gap-2 text-sm text-ok-fg">
      <ShieldCheck className="size-4" aria-hidden="true" /> Sequência íntegra. {audit.count} registros, nenhum alterado.
    </p>
  ) : (
    <p className="flex items-center gap-2 text-sm text-terra-2">
      <ShieldAlert className="size-4" aria-hidden="true" /> Atenção: há registro fora da sequência.
    </p>
  )
}
