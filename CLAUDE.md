# Rumo

Gestão de problemas, ideias e soluções em etapas (Ideia → Planejamento → Executando → Em medição → Finalizado). Open source sob Apache 2.0 (uso comercial permitido; manter `NOTICE`). Contribuições por DCO (`git commit -s`), sem CLA.

## Stack

- Rails 8.1 em Ruby 4.0, PostgreSQL 17 (Solid Cache, Queue e Cable no mesmo Postgres; `pg_trgm` para busca), deploy com Kamal.
- Banco local: container `rumo-db-1` (`docker compose up -d db`, porta 5432, usuário/senha `rumo`). Dev, testes e testes de navegador usam esse servidor; não crie outro.
- Frontend: Inertia + React 19 + TypeScript, com Vite (`app/frontend`), Tailwind 4 e shadcn/ui (`app/frontend/components/ui`, alias `@/`).
- Autenticação gerada pelo Rails (`Authentication` concern, `Current.user`), sem Devise.

## Comandos

- `bin/dev`: Rails e Vite juntos (`Procfile.dev`). Acesse por `localhost`, porque `127.0.0.1` redireciona pra ele.
- `bin/rails test` e `bin/rails test:system`: testes (Minitest, fixtures, execução em paralelo; testes de navegador com Capybara + Cuprite).
- `bin/rubocop`, `bin/brakeman`, `bin/bundler-audit`: os mesmos passos da CI.
- `npm run check`: checagem de tipos do TypeScript.

Antes de dar uma tarefa como concluída, rode testes (incluindo `test:system`), rubocop e `npm run check`.

## Sessões em paralelo

Duas sessões nunca editam a mesma pasta. A segunda trabalha num git worktree: `claude --worktree <nome>` cria `.claude/worktrees/<nome>` na branch `worktree-<nome>`.

- O `.worktreeinclude` copia os arquivos locais fora do git (`.env`, `CLAUDE.local.md`, `.claude/settings.local.json`).
- Ao abrir o worktree, rode `bin/setup --skip-server`: instala os pacotes JS e cria bancos próprios (`rumo_development_<nome>`, `rumo_test_<nome>`) no mesmo container `rumo-db-1`.
- `bin/dev` no worktree escolhe portas próprias e mostra a URL.
- Ao terminar, apague os bancos (`bin/rails db:drop`) antes de remover o worktree.
- Nunca reescreva o histórico nem faça force-push com outra sessão ativa no repositório.

## Idioma

- A interface existe em **pt-BR, en e es**. Nenhum texto visível fica fixo no código.
  - Frontend: `app/frontend/locales/pt-BR.ts` é a referência; `en.ts` e `es.ts` são conferidos pelo TypeScript (chave faltando = erro). Use `useI18n()` (`t`, `fmt`, `range`, `dates`).
  - Backend: `config/locales/{pt-BR,en,es}.yml` para flash, e-mails, erros e nomes de áreas dos modelos de projeto.
  - Idioma por pessoa (`users.locale`), senão o do navegador, senão pt-BR (`ApplicationController#chosen_locale`).
- Rotas visíveis continuam em português (`cadastro`, `configuracoes`), fuso Brasília.
- Código, classes, colunas e enums ficam em inglês (`Card#stage`: `idea`, `planning`...). Valores de domínio são chaves (`hit`/`missed`, decisões `start`/`wait`/`skip`/`none`); o rótulo vem da tradução.
- Comentários em português, curtos, explicando o porquê.

## Domínio

- `Project` tem `Area`s, `Membership`s (papéis `admin`, `gestor`, `colaborador`, `leitor`) e `Card`s.
- `Card` é um problema que passa pelas etapas. As subtarefas são cards filhos (`parent_id`), numa lista só em árvore; a caixinha é `Card#check!` (finaliza em qualquer fluxo, desmarcar volta à etapa registrada). `Solution` é ideia (ICE): `Solution#use!` cria a subtarefa com `cards.solution_id`.
- Priorização ICE em `Ice`. O projeto escolhe o modo `media` ou `produto`, e a nota do card é a da melhor solução.
- `Project#flow`: `problems` (etapas com travas em `Card#requirements`) ou `tasks` (sem travas, `cards.due_date` próprio, subtarefa nasce em uso). `Project#prioritization` escolhe o método das ideias (`Prioritization::METHODS`: `ice`, `rice`, `matrix`, `wsjf`, `moscow` ou `none`); `none` tira a nota exigida e esconde a nota no cliente (`ctx.prioOf`). Cada card pode ligar ou desligar a nota (`cards.ice_enabled`, nulo segue o projeto: `Card#scored?`).
- "Todos os projetos" (`projects#index`) junta os projetos escolhidos em `?p=` (guardado em `session[:combined]`).
- MCP em `/mcp` (`McpController`, `app/mcp/rumo_mcp`): token pessoal (`ApiToken`, só o hash no banco), regras em `TaskApi`, origem `mcp` no histórico. Ação nova vai como método de modelo, usado pela interface e pelo `TaskApi`.
- Datas curtas ("8 dez", "8 Dec", "8 dic") vêm de `fmt`/`range` no cliente e de `Fmt` no servidor (e-mails).
- `Project#board`: nomes/cores das etapas e colunas da lista por projeto. Nome vazio = tradução padrão.
- Cronograma: aba `cronograma` (`views/gantt.tsx`, SVG próprio). `Gantt` calcula caminho crítico (CPM sobre bloqueios `fs` com folga) e conflitos (`Card#earliest_dates`); arrastar a barra chama `PATCH /cards/:id/dates`, que usa `TaskApi#set_dates` (o mesmo do MCP) e, com `push`, `Card#dependents_plan`/`push_dependents!`. MCP `get_gantt`.
- Jornada do objetivo: `ObjectiveJourney` junta `StrategyLog`, leituras e marcos dos cards ligados (ActivityLog/StatusUpdate); card de projeto alheio vira só contagem. MCP `get_journey`.
- Status e equipe: `StatusUpdate` (saúde `on_track`/`at_risk`/`off_track` e nota; só acrescenta, entra no histórico como `status.<saúde>`). `StatusRequestJob` (diário) pede status em card parado em Executando há `Project#status_stale_days` (aviso `status`). `TeamStatus` faz a conta por pessoa (MCP `team_status`); a aba Equipe (`views/team.tsx`) repete a regra no cliente.
- `CardLink`: ligações entre cards (`blocks` com tipo `fs`/`ss`/`ff`/`sf` e `lag_days`, `relates`, `duplicates`), também entre projetos se a pessoa edita os dois. Sem ciclo em `blocks`. `Card#blocked_by` vira requisito (`req.blocked_by`/`req.blocked_finish`) e o `lock_mode` decide a força; `Card#earliest_dates` só calcula datas.
- Embeddings: `CardEmbedding` guarda o vetor de significado do card (título, impacto, aprendizado e ideias; `Card::EMBEDDED_FIELDS`) em `vector(1536)` com índice HNSW (gem `neighbor`, imagem pgvector). `CardEmbeddingJob` recalcula quando esse texto muda (o `content_hash` evita repetir) e só em projeto com IA ligada; `Ai.embed` vai sempre pelo OpenRouter (`AI_MODEL_EMBED`, padrão `openai/text-embedding-3-large`, cortado e normalizado em 1536). `Card#similar_by_meaning` busca os vizinhos. Preencher os existentes: `bin/rails rumo:embed_cards`.
- Aviso de repetido: `Card.find_similar` junta título (`similar_to`, trigramas) e sentido (vetor do texto por `Ai.embed_query`, com cache curto e timeout de 4s; `SIMILAR_MEANING_MIN`). Sem IA, sem vetores ou com o provedor falhando, só o título. Tela (`cards#similar`) e MCP (`find_similar`, `similar` de `create_task`/`create_many`) usam ele e devolvem `source` (`title`/`meaning`).
- `Comment` com menções `@Nome` (notificação `mencao`). `IceImport` lê CSV; `ActivityExport` exporta e confere a cadeia (`bin/rails rumo:verify[arquivo]`).

## Regras que não podem quebrar

- **`ActivityLog` só acrescenta.** Cada registro leva o hash do anterior (`Project#activity_intact?` confere a cadeia). Nunca edite nem apague registros, nem crie log fora de `ActivityLog.record!`. Mudanças em campos do card entram no histórico via `Card::TRACKED`; campo novo que precisa de histórico vai pra lá. O histórico guarda **chaves e valores neutros** (`what: "field.kpi"`, datas ISO, etapa como número), nunca texto traduzido; o cliente traduz (`components/rumo/log-text.ts`).
- **Permissões passam por `Permission`.** Nos controllers, use `permission` e `deny!`; não confira papel direto na membership. O front recebe `Permission#to_h`.
- **Escopo por usuário:** busque projetos com `current_project` (que parte de `Current.user.projects`), nunca com `Project.find`.
- A origem de cada ação vem do header `X-Rumo-Via` (chaves em `ApplicationController::VIAS`: `board`, `card`, `do`...) e vai pro histórico como `Current.via`. Toda ação da interface deve mandar esse header; sem ele, o histórico fica sem origem.
- Atualização em tempo real via `inertia_broadcasts_to :project`. Modelo novo que aparece no quadro precisa dele.
- Não incluir comentário `claude code` nos PRs abertos.

## Segredos

- Nada de segredo no repositório: configuração só por variáveis de ambiente (`.env.example`). `config/credentials.yml.enc`, `*.key`, `.env*` são ignorados; não use `Rails.application.credentials`.
- O CI roda gitleaks; exceção conferida vai para `.gitleaks.toml`.

## Convenções

- Controllers respondem com Inertia. Erro de validação volta com `back_with_errors(record)`, e os dados globais (usuário, projetos, notificações) vêm de `inertia_share` no `ApplicationController`.
- Estilo Rails omakase: métodos curtos de uma linha (`def x = ...`), `normalizes`, `enum ... validate: true`, constantes congeladas.
- Prefira lógica no modelo a lógica em controller ou componente.
- Visual: tokens em `app/frontend/entrypoints/application.css` (papel/tinta, acento `--brand` anil, `--danger` só para atraso e erro) com variante `.dark`. Use as classes `bg-paper*`, `text-ink*`, `brand`, `danger`, nunca cores soltas.
