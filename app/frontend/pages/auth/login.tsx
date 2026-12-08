import { Form, Link } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'

export default function Login() {
  return (
    <AuthLayout title="Entrar" subtitle="Problemas, ideias e soluções, em etapas.">
      <Form action="/session" method="post" className="grid gap-4">
        {({ processing }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="email">E-mail</Label>
              <Input id="email" name="email_address" type="email" autoComplete="username" required autoFocus />
            </div>
            <div className="grid gap-1.5">
              <div className="flex items-baseline justify-between">
                <Label htmlFor="password">Senha</Label>
                <Link href="/passwords/new" className="text-xs text-muted-foreground underline-offset-2 hover:underline">
                  Esqueci a senha
                </Link>
              </div>
              <Input id="password" name="password" type="password" autoComplete="current-password" required />
            </div>
            <Button type="submit" className="h-10" disabled={processing}>
              Entrar
            </Button>
            <p className="text-center text-sm text-ink-3">
              Ainda não tem conta?{' '}
              <Link href="/cadastro/new" className="font-medium text-ink underline-offset-2 hover:underline">
                Criar conta
              </Link>
            </p>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
