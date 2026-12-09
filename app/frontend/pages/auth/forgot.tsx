import { Form, Link } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { useI18n } from '@/lib/i18n'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Turnstile } from '@/components/rumo/turnstile'

export default function Forgot() {
  const { t } = useI18n()
  return (
    <AuthLayout title={t('auth.forgotTitle')} subtitle={t('auth.forgotSubtitle')}>
      <Form action="/passwords" method="post" className="grid gap-4">
        {({ processing }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="email">{t('auth.email')}</Label>
              <Input id="email" name="email_address" type="email" autoComplete="email" required autoFocus />
            </div>
            <Turnstile processing={processing} />
            <Button type="submit" className="h-10" disabled={processing}>
              {t('auth.sendLink')}
            </Button>
            <Link href="/session/new" className="text-center text-sm text-ink-3 underline-offset-2 hover:underline">
              {t('auth.backToLogin')}
            </Link>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
