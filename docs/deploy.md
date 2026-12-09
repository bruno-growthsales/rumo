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
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | no | Without SMTP, no emails are sent |
| `KAMAL_SSH_USER` | no | Defaults to `root` |
| `KAMAL_ARCH` | no | `amd64` (default) or `arm64` |
| `KAMAL_IMAGE`, `KAMAL_REGISTRY`, `KAMAL_REGISTRY_USER`, `KAMAL_REGISTRY_PASSWORD` | no | External registry. Without it, Kamal uses a local registry and sends the image over SSH |

Check the result with `bin/kamal config`.

### 2. First deploy

```sh
bin/kamal setup
```

This installs Docker on the server and starts PostgreSQL (unless you set `DATABASE_URL`). Then it builds the image, starts the app behind kamal-proxy and requests the certificate. On boot the app runs `db:prepare`, which creates the four databases (`rumo_production`, `_cache`, `_queue` and `_cable`) and runs the migrations.

Open `https://APP_HOST`. The first account you create is a regular user; create a project to become its admin.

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

## Database and backups

- **Postgres on the server** (default): the data lives in `~/rumo-db/data` on the server. Back up all four databases, for example with a daily cron on the server:

  ```sh
  for db in rumo_production rumo_production_cache rumo_production_queue rumo_production_cable; do
    docker exec rumo-db pg_dump -U rumo -Fc "$db" > "/root/backups/$db-$(date +%F).dump"
  done
  ```

  `rumo_production` is the one that matters: the cache and queue databases can be rebuilt.
- **Managed Postgres**: set `DATABASE_URL`. The cache, queue and cable databases go on the same server, with `_cache`, `_queue` and `_cable` added to the name. Use `CACHE_DATABASE_URL`, `QUEUE_DATABASE_URL` and `CABLE_DATABASE_URL` to put them somewhere else. The database user needs permission to create databases on the first deploy; otherwise, create all four yourself first.

## Security notes

- The app only answers on `APP_HOST`, except for the `/up` health check. HTTP is redirected to HTTPS.
- Secrets reach the server through Kamal's env files and are never baked into the image.
