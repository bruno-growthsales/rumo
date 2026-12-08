<p align="center"><img src="public/icon.svg" width="64" height="64" alt=""></p>

<h1 align="center">Rumo</h1>

<p align="center">Problemas, ideias e soluções em etapas, com o time inteiro olhando para o mesmo quadro.</p>

<p align="center"><a href="README.md">English</a> · <b>Português</b> · <a href="README.es.md">Español</a></p>

---

**Ideia → Planejamento → Executando → Em medição → Finalizado**

O Rumo ajuda o time a escolher os problemas certos, priorizar ideias com a nota ICE, executar as soluções escolhidas com responsável e prazo, e conferir se a meta foi atingida de verdade.

## Funcionalidades

- **Quadro** em Kanban ou lista, com filtro por situação, decisão, etapa, área e pessoa. Ordem manual arrastando os cards.
- **Decidir**: ideias ranqueadas pela nota ICE (Impacto, Confiança, Facilidade), em média (0 a 10) ou produto (0 a 1000).
- **Fazer**: quem faz o quê e até quando, com passos, responsáveis e travas.
- **Medir**: meta contra resultado, com período de medição.
- **BI**: visão por área, etapa, pessoa, decisão e atrasos.
- **Travas por etapa**: um card só avança quando tem o que a etapa pede (ex.: KPI, meta e período antes de executar).
- **Histórico encadeado**: cada mudança vira um registro com o SHA-256 do anterior. Se alguém alterar o banco na mão, a sequência quebra e o Rumo avisa. Exporte a cadeia em JSON assinado e confira em qualquer lugar.
- **Comentários e @menções**, com notificação.
- **Tempo real**: quem está com o quadro aberto vê as mudanças dos outros na hora.
- **Notificações** no app e por e-mail (prazos, novo responsável, mudança de etapa, trava, fim da medição, menções).
- **Tipos de cadastro**: administrador, gestor, colaborador e leitor.
- **Importação de planilha ICE** (CSV, cabeçalhos em português, inglês ou espanhol).
- **Quadro configurável**: nomes e cores das etapas e colunas da lista por projeto.
- **Três idiomas** (português, inglês e espanhol), **tema escuro** e instalável no celular (PWA).

## Stack

| Camada | Escolha |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript via [Inertia.js](https://inertia-rails.dev) 3 |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix) |
| Banco | PostgreSQL 17 (com `pg_trgm` para busca) |
| Jobs, cache, WebSocket | Solid Queue, Solid Cache, Solid Cable (no mesmo Postgres) |
| Tempo real | Live props do Inertia sobre Action Cable |
| Testes | Minitest, Capybara + Cuprite |
| Deploy | Docker / Kamal |

## Rodando localmente

Pré-requisitos: Ruby 4.0, Node 26, Docker.

```bash
docker compose up -d db     # Postgres em localhost:5432
bin/setup                   # gems, pacotes JS, banco
bin/rails db:seed           # dados de exemplo
bin/dev                     # Rails + Vite em http://localhost:3000
```

Login de exemplo: `ana@exemplo.com` / `senha-de-teste` (definido em `db/seeds.rb`, só para desenvolvimento).

As configurações do banco podem ser trocadas com `DB_HOST`, `DB_PORT`, `DB_USER` e `DB_PASSWORD`; em produção, use `DATABASE_URL`.

### Testes e checagens

```bash
bin/rails test           # testes Ruby
bin/rails test:system    # testes de navegador (Chrome headless)
npm run check            # TypeScript
bin/rubocop              # estilo
bin/brakeman             # segurança
```

### Conferindo um histórico exportado

```bash
bin/rails "rumo:verify[rumo-historico.json]"
```

## Configuração

Tudo é configurado por variáveis de ambiente, sem segredos no repositório (`config/credentials.yml.enc` e `*.key` são ignorados). Veja o [`.env.example`](.env.example): em produção, o mínimo é `SECRET_KEY_BASE` (`bin/rails secret`) e `DATABASE_URL`; `APP_HOST` e `SMTP_*` ativam os e-mails.

## Traduções

Todos os textos ficam em `app/frontend/locales/` e `config/locales/`. Para incluir um idioma, copie `en.ts` e `en.yml`, traduza e acrescente o código em `User::LOCALES`. O TypeScript aponta qualquer chave que faltar. O histórico guarda chaves e valores neutros, então cada pessoa lê o mesmo histórico no seu idioma.

## Licença

O Rumo é open source sob a [Apache License 2.0](LICENSE): pode usar, modificar e distribuir, inclusive para fins comerciais, desde que mantenha o aviso de copyright e o arquivo [NOTICE](NOTICE).

Copyright 2026 Bruno Santanna.

Contribuições são bem-vindas: veja o [CONTRIBUTING.md](CONTRIBUTING.md).
