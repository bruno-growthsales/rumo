import { Form, Link } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { useI18n } from '@/lib/i18n'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Turnstile } from '@/components/rumo/turnstile'

export default function Signup() {
  const { t } = useI18n()
  return (
    <AuthLayout title={t('auth.createAccount')} subtitle={t('auth.signupSubtitle')}>
      <Form action="/cadastro" method="post" className="grid gap-4">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="name">{t('auth.name')}</Label>
              <Input id="name" name="name" autoComplete="name" required autoFocus aria-invalid={!!errors.name} />
              {errors.name && <p className="text-xs text-danger-2">{errors.name}</p>}
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="email">{t('auth.email')}</Label>
              <Input id="email" name="email_address" type="email" autoComplete="email" required aria-invalid={!!errors.email_address} />
              {errors.email_address && <p className="text-xs text-danger-2">{errors.email_address}</p>}
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="password">{t('auth.password')}</Label>
              <Input id="password" name="password" type="password" autoComplete="new-password" minLength={8} required aria-invalid={!!errors.password} aria-describedby="pw-hint" />
              <p id="pw-hint" className={errors.password ? 'text-xs text-danger-2' : 'text-xs text-muted-foreground'}>{errors.password || t('auth.minPassword')}</p>
            </div>
            <Turnstile processing={processing} />
            <Button type="submit" className="h-10" disabled={processing}>
              {t('auth.createAccount')}
            </Button>
            <p className="text-center text-sm text-ink-3">
              {t('auth.haveAccount')}{' '}
              <Link href="/session/new" className="font-medium text-ink underline-offset-2 hover:underline">
                {t('auth.login')}
              </Link>
            </p>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
