<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
    <img src="docs/images/logo.svg" width="220" alt="Rumo">
  </picture>
</p>

<p align="center"><b>Problems, ideas and solutions, in stages, with the whole team looking at the same board.</b></p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-3346C8" alt="License: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/Rails-8.1-CC0000?logo=rubyonrails&logoColor=white" alt="Rails 8.1">
  <img src="https://img.shields.io/badge/React-19-149ECA?logo=react&logoColor=white" alt="React 19">
  <img src="https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL 17">
  <img src="https://img.shields.io/badge/i18n-EN%20%C2%B7%20PT--BR%20%C2%B7%20ES-555" alt="English, Portuguese, Spanish">
</p>

<p align="center"><b>English</b> · <a href="README.pt-BR.md">Português</a> · <a href="README.es.md">Español</a></p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/board-dark.png">
    <img src="docs/images/board.png" alt="Rumo board: problems moving from Idea to Done">
  </picture>
</p>

## Why Rumo

Most teams have a list of problems and a pile of ideas, and no clear way to tell what was chosen, who owns it, or whether it actually worked. Rumo turns that into a flow:

1. **Write down the problem**, not the solution.
2. **Collect ideas** and score them with ICE (Impact, Confidence, Ease).
3. **Decide** which ideas to run, give each one an owner and a due date.
4. **Measure** the result against a goal, over a set period.
5. **Close the loop**: hit or missed, it stays on record.

```mermaid
flowchart LR
    A[Idea] --> B[Planning] --> C[In progress] --> D[Measuring] --> E[Done]
    A -. "ICE score" .-> B
    B -. "KPI, goal, period" .-> C
    D -. "hit / missed" .-> E
```

Each stage has a gate: a card only moves on when it has what the next stage needs.

## Features

| | |
|---|---|
| **Board** | Kanban or list, filters by status, decision, stage, area and person. Manual ordering by drag and drop. |
| **Decide** | Ideas ranked by ICE score, as an average (0–10) or a product (0–1000). |
| **Do** | Who does what and by when, with steps, owners and "blocked" flags. |
| **Measure** | Goal versus actual result, over a measurement period. |
| **BI** | Overview by area, stage, person, decision and delays. |
| **Chained history** | Every change is a record holding the SHA-256 of the previous one. Editing the database by hand breaks the chain, and Rumo shows it. Export it as signed JSON and verify it anywhere. |
| **Collaboration** | Comments with @mentions, real-time updates, in-app and email notifications. |
| **Roles** | Admin, manager, contributor and viewer. |
| **Import** | ICE spreadsheet as CSV, headers in English, Portuguese or Spanish. |
| **Your board** | Custom stage names and colors, and list columns, per project. |
| **Tasks mode** | A project can work as a task list: cards move freely between stages, with owner, due date and subtasks, and show up in Do even without subtasks. ICE can be turned off per project and disappears from the screens. |
| **Projects together** | Choose which projects (or companies) show on the same board, with each one's permissions. |
| **MCP for AI** | Assistants such as Claude or Cursor query, analyze and act on tasks with a personal token (Settings › Profile), with your permissions and everything in the history. |
| **Everywhere** | Three languages, dark theme, installable on phones (PWA). |

<table>
  <tr>
    <td width="33%"><img src="docs/images/decide.png" alt="Decide: ideas ranked by ICE score"><p align="center"><sub>Decide: ideas ranked by ICE</sub></p></td>
    <td width="33%"><img src="docs/images/do.png" alt="Do: owners, steps and due dates"><p align="center"><sub>Do: owners, steps and due dates</sub></p></td>
    <td width="33%"><img src="docs/images/bi.png" alt="BI: overview by area, stage and person"><p align="center"><sub>BI: where the work stands</sub></p></td>
  </tr>
</table>

## Quick start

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

### MCP (AI assistants)

Assistants such as Claude Code, Claude (web and desktop) and Cursor query, analyze and act on tasks through Rumo's MCP server at `/mcp` (HTTP, JSON-RPC, stateless). It answers with the permissions of the token's owner, and every change goes into the history with the MCP origin.

1. In **Settings › Profile › MCP access**, create a token. It is shown only once: copy it right away. One token per place makes it easy to revoke just the one you need.
2. Connect the assistant:

**Claude Code** (`--scope user` makes it available in every project; without it, only in the current folder):

```sh
claude mcp add --transport http rumo --scope user https://your-rumo/mcp --header "Authorization: Bearer rumo_..."
claude mcp list   # should show "✔ Connected"
```

To keep the token out of the command, use a `.mcp.json` in the project and export `RUMO_TOKEN` in your shell:

```json
{ "mcpServers": { "rumo": { "type": "http", "url": "https://your-rumo/mcp", "headers": { "Authorization": "Bearer ${RUMO_TOKEN}" } } } }
```

**Claude on the web or in the app** (Rumo must be reachable from the internet): Settings › Connectors › Add custom connector, with the URL `https://your-rumo/mcp`, **API key** authentication, the token as the key, sent as **Authorization: Bearer**.

**Claude Desktop through the config file** (needs Node.js): in Settings › Developer › Edit Config, add this and restart the app:

```json
{
  "mcpServers": {
    "rumo": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "https://your-rumo/mcp", "--header", "Authorization:${RUMO_AUTH}"],
      "env": { "RUMO_AUTH": "Bearer rumo_..." }
    }
  }
}
```

Tools: `list_projects`, `list_tasks`, `get_task`, `analyze`, `create_task`, `create_many`, `update_task`, `set_dates` (with `push_dependents`), `get_gantt`, `link_tasks`, `unlink_tasks`, `move_task`, `cancel_task`, `reopen_task`, `add_comment`, `add_subtask`, `update_subtask`, `set_step_done`, `team_status`, `post_status_update`, `get_journey`.

Time: `get_time_report` (days per stage, lead and cycle time, stale tasks and time per person, all derived from the history), `start_timer` and `stop_timer` (optional timer, one running per person).

## Configuration

Everything is configured through environment variables, and no secrets live in the repository (`config/credentials.yml.enc` and `*.key` are ignored). See [`.env.example`](.env.example): in production you need at least `SECRET_KEY_BASE` (`bin/rails secret`) and `DATABASE_URL`; `APP_HOST` and `SMTP_*` enable email. Deploy with Docker or [Kamal](https://kamal-deploy.org): see [docs/deploy.md](docs/deploy.md).

## Stack

| Layer | Choice |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript via [Inertia.js](https://inertia-rails.dev) |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix) |
| Database | PostgreSQL 17 (with `pg_trgm` for search) |
| Jobs, cache, WebSocket | Solid Queue, Solid Cache, Solid Cable (same Postgres) |
| Real time | Inertia live props over Action Cable |
| Tests | Minitest, Capybara + Cuprite |
| Deploy | Docker / Kamal |

## Code map

```
app/models/
  card.rb              stages, gates (requirements) and field history
  solution.rb, step.rb ideas/solutions, steps and owners
  ice.rb               ICE score and decision
  activity_log.rb      chained history (SHA-256), append-only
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

Every UI string lives in `app/frontend/locales/` and `config/locales/`. To add a language, copy `en.ts` and `en.yml`, translate them, and add the locale to `User::LOCALES`. TypeScript flags any missing key. History records store neutral keys and values, so each person reads the same history in their own language.

## Using Rumo: what is allowed

Rumo is open source under the [Apache License 2.0](LICENSE). In plain words (the license text is what counts):

**You can**
- Use it for free, inside your company or for personal projects, with no user limit.
- Use it commercially: host it for clients, offer it as a paid service, charge for setup, support or customization.
- Modify it, fork it, and keep your changes private or publish them.
- Redistribute it, original or modified, including inside a commercial product.

**You must**
- Keep the [LICENSE](LICENSE) and the [NOTICE](NOTICE) file in any copy you distribute.
- Mark the files you changed, so people can tell your version from the original.
- Keep existing copyright and attribution notices in the source.

**You can't**
- Use the **Rumo name or logo** to suggest that your product, fork or service is the official Rumo, or that it is endorsed by the project. The license does not grant trademark rights (section 6). Saying "based on Rumo" or "compatible with Rumo" is fine; a fork you distribute should have its own name and logo.
- Hold the authors liable: the software comes "as is", with no warranty (sections 7 and 8).

If you are unsure whether your use fits, open an issue and ask.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first. There is no CLA: sign each commit with the [DCO](https://developercertificate.org) (`git commit -s`).

## License

[Apache License 2.0](LICENSE). Copyright 2026 Bruno Santanna. The Rumo name and logo belong to Bruno Santanna and are not covered by the license.
