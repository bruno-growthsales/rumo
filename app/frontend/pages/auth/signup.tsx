import { Form, Link } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'

export default function Signup() {
  return (
    <AuthLayout title="Criar conta" subtitle="Leva um minuto. Depois você cria seu primeiro projeto.">
      <Form action="/cadastro" method="post" className="grid gap-4">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="name">Nome</Label>
              <Input id="name" name="name" autoComplete="name" required autoFocus aria-invalid={!!errors.name} />
              {errors.name && <p className="text-xs text-terra-2">{errors.name}</p>}
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="email">E-mail</Label>
              <Input id="email" name="email_address" type="email" autoComplete="email" required aria-invalid={!!errors.email_address} />
              {errors.email_address && <p className="text-xs text-terra-2">{errors.email_address}</p>}
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="password">Senha</Label>
              <Input id="password" name="password" type="password" autoComplete="new-password" minLength={8} required aria-invalid={!!errors.password} aria-describedby="pw-hint" />
              <p id="pw-hint" className={errors.password ? 'text-xs text-terra-2' : 'text-xs text-muted-foreground'}>{errors.password || 'Pelo menos 8 caracteres.'}</p>
            </div>
            <Button type="submit" className="h-10" disabled={processing}>
              Criar conta
            </Button>
            <p className="text-center text-sm text-ink-3">
              Já tem conta?{' '}
              <Link href="/session/new" className="font-medium text-ink underline-offset-2 hover:underline">
                Entrar
              </Link>
            </p>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
