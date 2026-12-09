# Deploying Rumo

Rumo ships as a single Docker image. The same image serves the web app, runs background jobs (Solid Queue inside Puma) and pushes real-time updates (Solid Cable). Everything lives in PostgreSQL, so you don't need Redis.

There are two ways to run it:

- **[Kamal](https://kamal-deploy.org)**: deploy to any Linux server you reach over SSH. You get automatic HTTPS and zero-downtime deploys. This is the recommended way.
- **Docker Compose**: try the production image on your own machine.

## Try the production image locally

```sh
SECRET_KEY_BASE=$(bin/rails secret) docker compose --profile app up --build
```

Open http://localhost:3000 and create an account. Compose runs the app over plain HTTP (`APP_PROTOCOL=http`) and uses the `db` service as its database.

## Deploy with Kamal

### What you need

- A Linux server (1 GB of RAM is enough to start) that you can reach as `root`, or as a user in the `docker` group, with an SSH key. Kamal installs Docker if it is missing.
- A domain or subdomain with an `A` record that points to the server. Ports 80 and 443 must be open: kamal-proxy gets the certificate from Let's Encrypt.
- Docker on your machine, to build the image.
- Optional: an SMTP account for password resets, invitations and notifications.

### 1. Configure

```sh
cp .env.production.example .env.production
```

Fill in `.env.production`. It is git-ignored, and `config/deploy.yml` reads it, so you never edit versioned files.

| Variable | Required | What it is |
|---|---|---|
| `KAMAL_SERVER` | yes | Server IP or hostname |
| `APP_HOST` | yes | Public domain, such as `rumo.example.com` |
| `SECRET_KEY_BASE` | yes | `bin/rails secret` |
| `POSTGRES_PASSWORD` | without `DATABASE_URL` | Password for the Postgres container on the server (`openssl rand -hex 24`) |
| `DATABASE_URL` | for a managed database | Example: `postgres://user:pass@host:5432/rumo_production?sslmode=require` |
| `MAIL_FROM` | no | Sender of the emails. Defaults to `no-reply@APP_HOST` |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | no | Without SMTP, no emails are sent. You can also set SMTP in the interface instead ([Email (SMTP)](#email-smtp)) |
| `ALLOW_SIGNUP` | no | `false` closes sign-up on the login screen: accounts only come in by invitation. Defaults to open |
| `TURNSTILE_SITE_KEY`, `TURNSTILE_SECRET_KEY` | no | [Cloudflare Turnstile](https://developers.cloudflare.com/turnstile/) on sign-in, sign-up and password reset. Off unless both are set |
| `KAMAL_SSH_USER` | no | Defaults to `root` |
| `KAMAL_ARCH` | no | `amd64` (default) or `arm64` |
| `KAMAL_IMAGE`, `KAMAL_REGISTRY`, `KAMAL_REGISTRY_USER`, `KAMAL_REGISTRY_PASSWORD` | no | External registry. Without it, Kamal uses a local registry and sends the image over SSH |

Check the result with `bin/kamal config`.

### 2. First deploy

```sh
bin/kamal setup
```

This installs Docker on the server and starts PostgreSQL (unless you set `DATABASE_URL`). Then it builds the image, starts the app behind kamal-proxy and requests the certificate. On boot the app runs `db:prepare`, which creates the four databases (`rumo_production`, `_cache`, `_queue` and `_cable`) and runs the migrations.

Open `https://APP_HOST`. The first account you create is a regular user; create a project to become its admin. To configure email in the interface, make yourself a [system admin](#system-admins).

### 3. Next deploys

```sh
bin/kamal deploy
```

### Everyday commands

| Command | What it does |
|---|---|
| `bin/kamal logs` | Follow the app logs |
| `bin/kamal console` | Rails console in production |
| `bin/kamal dbc` | `psql` on the production database |
| `bin/kamal rollback <version>` | Go back to a previous image |
| `bin/kamal accessory logs db` | Postgres logs |

## Email (SMTP)

Rumo sends invitations, password resets and deadline notifications by email. There are two ways to configure the SMTP server:

- **In the interface** (recommended): a system admin opens any project, goes to **Settings > System** and fills in server, port, user, password, authentication, STARTTLS and sender. The settings apply to the whole instance and take effect on the next email, without a restart. **Send test email** sends a message to your own address right away and shows the error if it fails.
- **Environment variables**: `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` and `MAIL_FROM`, as in the table above.

When both exist, the interface wins. **Remove settings** in the same tab deletes the saved configuration and goes back to the environment variables. The tab shows which source is in use.

Notes:

- The password is write-only: the page never shows it. Leave the field blank to keep the saved one.
- Port 465 uses direct TLS (SMTPS); other ports use STARTTLS when it is turned on.
- The password is stored encrypted with Active Record Encryption. The keys are derived from `SECRET_KEY_BASE`, so there is nothing else to configure. **If you rotate `SECRET_KEY_BASE`, the saved password can no longer be read: enter it again in Settings > System** (emails fail until you do).

### System admins

A system admin manages instance-wide settings, such as SMTP. This is separate from the per-project roles (admin, gestor, colaborador, leitor): being admin of a project doesn't make you a system admin. There is no screen to grant this role. Run the task on the server, for an account that already exists:

```sh
bin/kamal app exec "bin/rails 'rumo:system_admin[ana@example.com]'"
bin/kamal app exec "bin/rails 'rumo:system_admin:revoke[ana@example.com]'"
```

With Docker Compose or plain Docker, use `docker exec <container> bin/rails 'rumo:system_admin[ana@example.com]'`.

There is no environment variable that grants the role by email, and the first account is not made admin automatically. Rumo doesn't confirm email addresses and anyone can sign up, so whoever registered a listed address first (or changed their own email to it) would become system admin, and could then point SMTP at their own server and read password reset emails.

## Database and backups

- **Postgres on the server** (default): the data lives in `~/rumo-db/data` on the server.
- **Managed Postgres**: set `DATABASE_URL`. The cache, queue and cable databases go on the same server, with `_cache`, `_queue` and `_cable` added to the name. Use `CACHE_DATABASE_URL`, `QUEUE_DATABASE_URL` and `CABLE_DATABASE_URL` to put them somewhere else. The database user needs permission to create databases on the first deploy; otherwise, create all four yourself first.

### Automatic backups

Rumo backs up `rumo_production` every day at 3am (Brasília time), either to a folder on the server or to any S3-compatible storage (Cloudflare R2, Backblaze B2, AWS S3, Hetzner Object Storage or MinIO). Only that database matters: the cache, queue and cable databases rebuild themselves. Without `BACKUP_DIR` or `BACKUP_S3_BUCKET`, there are no automatic backups.

#### On the server

Set `BACKUP_DIR=/rails/backups`. Kamal mounts the `rumo_backups` Docker volume there, so the files outside the container survive deploys. Each file is readable only by the app user. `BACKUP_PASSPHRASE` and `BACKUP_KEEP_DAYS` work the same as below.

A backup on the same disk doesn't protect you if you lose the server: copy the files somewhere else from time to time (for example `docker cp` or `scp` from the volume's path, which `docker volume inspect rumo_backups` shows).

#### On S3-compatible storage

1. Create a **private** bucket and an access key that can only read, write and delete in that bucket.
2. Fill in `.env.production`:

   | Variable | Required | What it is |
   |---|---|---|
   | `BACKUP_S3_BUCKET` | yes | Bucket name |
   | `BACKUP_S3_ACCESS_KEY_ID`, `BACKUP_S3_SECRET_ACCESS_KEY` | yes | Access key |
   | `BACKUP_S3_ENDPOINT` | outside AWS | Example for R2: `https://<account>.r2.cloudflarestorage.com` |
   | `BACKUP_S3_REGION` | no | Defaults to `auto` (R2). Use the bucket region on AWS or B2 |
   | `BACKUP_PASSPHRASE` | recommended | Encrypts the file before upload (`openssl rand -hex 32`). **Keep a copy outside the server**: without it the backup can't be opened |
   | `BACKUP_KEEP_DAYS` | no | Deletes backups older than this. Defaults to `30`; `0` keeps everything. The newest backup is never deleted |
   | `BACKUP_S3_PREFIX` | no | Folder inside the bucket. Defaults to `rumo` |
   | `BACKUP_S3_FORCE_PATH_STYLE` | no | `true` for MinIO and other servers without bucket subdomains |

3. Deploy, then run the first backup by hand and check it is there:

   ```sh
   bin/kamal deploy
   bin/kamal app exec "bin/rails rumo:backup:now"
   bin/kamal app exec "bin/rails rumo:backup:list"
   ```

The backup is a `pg_dump` in custom format. With `BACKUP_PASSPHRASE`, it is encrypted in the same format as `openssl enc -aes-256-cbc -pbkdf2`, so you can open it with plain `openssl`, without Rumo. The image ships `pg_dump` 17: if you use a managed Postgres newer than 17, update `postgresql-client-17` in the `Dockerfile`.

### Restore a backup

Restoring replaces the data in the database. Practice it once on a test machine before you need it.

```sh
# 1. Download the file from the bucket (provider dashboard, aws s3 cp, rclone...)
# 2. Decrypt it (only if BACKUP_PASSPHRASE was set)
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -md sha256 \
  -in rumo_production-20261208T060000Z.dump.enc -out rumo.dump
# 3. Stop the app, restore, start it again
bin/kamal app stop
docker cp rumo.dump rumo-db:/tmp/rumo.dump     # on the server
docker exec rumo-db pg_restore -U rumo --clean --if-exists --no-owner -d rumo_production /tmp/rumo.dump
bin/kamal app boot
```

After restoring, check the activity history: `bin/kamal console`, then `Project.all.map { [_1.name, _1.activity_intact?] }`.

## Monitoring

### Errors and scheduled jobs

Set `SENTRY_DSN` to send errors from the app and from background jobs to [Sentry](https://sentry.io) or a compatible, self-hostable server such as [GlitchTip](https://glitchtip.com) or [Bugsink](https://www.bugsink.com). Without it, nothing is sent.

- Errors carry only the id of the person using the app. Emails, IPs, cookies and request bodies are not sent.
- Each task in `config/recurring.yml` becomes a cron monitor (Sentry Crons). Set an alert on the `database_backup` monitor: you get an email if a backup fails or does not run.
- Performance tracing is off. Turn it on with `SENTRY_TRACES_SAMPLE_RATE`, for example `0.1`.

### Uptime

Point an external uptime monitor (UptimeRobot, Better Stack, Uptime Kuma) at `https://APP_HOST/up`. It answers `200` when the app is running.

## Security notes

- The app only answers on `APP_HOST`, except for the `/up` health check. HTTP is redirected to HTTPS.
- Secrets reach the server through Kamal's env files and are never baked into the image.
- The SMTP password saved in the interface is encrypted in the database and never sent to the browser.
