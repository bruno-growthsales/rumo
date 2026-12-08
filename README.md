<p align="center"><img src="public/icon.svg" width="64" height="64" alt=""></p>

<h1 align="center">Rumo</h1>

<p align="center">Problems, ideas and solutions, in stages — with the whole team looking at the same board.</p>

<p align="center"><b>English</b> · <a href="README.pt-BR.md">Português</a> · <a href="README.es.md">Español</a></p>

---

**Idea → Planning → In progress → Measuring → Done**

Rumo helps teams pick the right problems, prioritize ideas with ICE scoring, run the chosen solutions with owners and due dates, and check whether the goal was actually hit.

## Features

- **Board** in Kanban or list view, with filters by status, decision, stage, area and person. Manual ordering by drag and drop.
- **Decide**: ideas ranked by ICE score (Impact, Confidence, Ease), as an average (0–10) or a product (0–1000).
- **Do**: who does what and by when, with steps, owners and "blocked" flags.
- **Measure**: goal versus actual result, over a measurement period.
- **BI**: overview by area, stage, person, decision and delays.
- **Stage gates**: a card only moves forward when it has what the stage needs (e.g. KPI, goal and measurement period before execution).
- **Chained history**: every change becomes a record holding the SHA-256 of the previous one. Tampering with the database breaks the chain and Rumo shows it. Export the chain as signed JSON and verify it anywhere.
- **Comments and @mentions**, with notifications.
- **Real time**: whoever has the board open sees other people's changes instantly.
- **Notifications** in the app and by email (due dates, new owner, stage change, blocked, measurement end, mentions).
- **Roles**: admin, manager, contributor and viewer.
- **ICE spreadsheet import** (CSV, headers in English, Portuguese or Spanish).
- **Configurable board**: custom stage names and colors, list columns per project.
- **Three languages** (English, Portuguese, Spanish), **dark theme**, installable on phones (PWA).

## Stack

| Layer | Choice |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript via [Inertia.js](https://inertia-rails.dev) 3 |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix) |
| Database | PostgreSQL 17 (with `pg_trgm` for search) |
| Jobs, cache, WebSocket | Solid Queue, Solid Cache, Solid Cable (same Postgres) |
| Real time | Inertia live props over Action Cable |
| Tests | Minitest, Capybara + Cuprite |
| Deploy | Docker / Kamal |

## Running locally

Requirements: Ruby 4.0, Node 26, Docker.

```bash
docker compose up -d db     # Postgres on localhost:5432
bin/setup                   # gems, JS packages, database
bin/rails db:seed           # sample data
bin/dev                     # Rails + Vite on http://localhost:3000
```

Sample login: `ana@exemplo.com` / `senha-de-teste` (defined in `db/seeds.rb`, for development only).

Database settings can be overridden with `DB_HOST`, `DB_PORT`, `DB_USER` and `DB_PASSWORD`; in production use `DATABASE_URL`.

### Tests and checks

```bash
bin/rails test           # Ruby tests
bin/rails test:system    # browser tests (headless Chrome)
npm run check            # TypeScript
bin/rubocop              # style
bin/brakeman             # security
```

### Verifying an exported history

```bash
bin/rails "rumo:verify[rumo-history.json]"
```

## Configuration

Everything is configured through environment variables — no secrets live in the repository (`config/credentials.yml.enc` and `*.key` are ignored). See [`.env.example`](.env.example): in production you need at least `SECRET_KEY_BASE` (`bin/rails secret`) and `DATABASE_URL`; `APP_HOST` and `SMTP_*` enable email.

## Code map

```
app/models/
  card.rb              stages, gates (requirements) and field history
  solution.rb, step.rb ideas/solutions, steps and owners
  ice.rb               ICE score and decision
  activity_log.rb      chained history (SHA-256), read-only
  activity_export.rb   signed export and verification
  permission.rb        what each role can do
  notifications.rb     notices computed from card state, history and comments
  project_snapshot.rb  project data shaped for the screens
config/locales/        server-side translations (pt-BR, en, es)
app/frontend/
  locales/             UI translations; pt-BR.ts is the source, en.ts and es.ts are type-checked against it
  pages/               Inertia pages
  components/rumo/     board, card drawer, solution editor, filters, views
  components/ui/       shadcn/ui components
  lib/rumo.ts          domain rules mirrored on the client
```

## Translations

Every UI string lives in `app/frontend/locales/` and `config/locales/`. To add a language, copy `en.ts` and `en.yml`, translate them, and add the locale to `User::LOCALES` — TypeScript will flag any missing key. History records store neutral keys and values, so each person reads the same history in their own language.

## License

Rumo is open source under the [Apache License 2.0](LICENSE): you may use, modify and distribute it, including commercially, as long as you keep the copyright notice and the [NOTICE](NOTICE) file.

Copyright 2026 Bruno Santanna.

Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).
