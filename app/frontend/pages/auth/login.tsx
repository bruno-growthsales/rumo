import { Form, Link, usePage } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { useI18n } from '@/lib/i18n'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Turnstile } from '@/components/rumo/turnstile'

export default function Login() {
  const { t } = useI18n()
  const { signupOpen } = usePage().props as { signupOpen?: boolean }
  return (
    <AuthLayout title={t('auth.login')} subtitle={t('auth.loginSubtitle')}>
      <Form action="/session" method="post" className="grid gap-4">
        {({ processing }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="email">{t('auth.email')}</Label>
              <Input id="email" name="email_address" type="email" autoComplete="username" required autoFocus />
            </div>
            <div className="grid gap-1.5">
              <div className="flex items-baseline justify-between">
                <Label htmlFor="password">{t('auth.password')}</Label>
                <Link href="/passwords/new" className="text-xs text-muted-foreground underline-offset-2 hover:underline">
                  {t('auth.forgot')}
                </Link>
              </div>
              <Input id="password" name="password" type="password" autoComplete="current-password" required />
            </div>
            <Turnstile processing={processing} />
            <Button type="submit" className="h-10" disabled={processing}>
              {t('auth.login')}
            </Button>
            {signupOpen && (
              <p className="text-center text-sm text-ink-3">
                {t('auth.noAccount')}{' '}
                <Link href="/cadastro/new" className="font-medium text-ink underline-offset-2 hover:underline">
                  {t('auth.createAccount')}
                </Link>
              </p>
            )}
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
