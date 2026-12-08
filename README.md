# Rumo

Gestão de problemas, ideias e soluções em etapas, com o time inteiro olhando para o mesmo quadro.

**Ideia → Planejamento → Executando → Em medição → Finalizado**

- **Quadro** em Kanban ou lista, com filtro por situação, decisão, etapa, área e pessoa.
- **Decidir**: ideias ranqueadas pela nota ICE (Impacto, Confiança, Facilidade).
- **Fazer**: quem faz o quê e até quando, com passos, responsáveis e travas.
- **Medir**: meta contra resultado, com período de medição.
- **BI**: visão por área, etapa, pessoa e atrasos.
- **Travas por etapa**: um card só avança quando tem o que a etapa pede (ex.: KPI, meta e período antes de executar).
- **Histórico encadeado**: cada mudança vira um registro com o hash do anterior. Se alguém alterar o banco na mão, a sequência quebra e o Rumo avisa.
- **Tempo real**: quem está com o quadro aberto vê as mudanças dos outros na hora.
- **Notificações** no sino e por e-mail (prazos, responsáveis, mudança de etapa, travas, fim da medição).
- **Tipos de cadastro**: administrador, gestor, colaborador e leitor.

## Stack

| Camada | Escolha |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript via [Inertia.js](https://inertia-rails.dev) 3 |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix), tokens em `app/frontend/entrypoints/application.css` |
| Banco | PostgreSQL 17 |
| Jobs, cache, WebSocket | Solid Queue, Solid Cache, Solid Cable (no mesmo Postgres) |
| Tempo real | Live props do Inertia sobre Action Cable |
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

### Testes e checagens

```bash
bin/rails test          # testes Ruby
npm run check           # TypeScript
bin/rubocop             # estilo
bin/brakeman            # segurança
```

## Organização do código

```
app/models/
  card.rb              etapas, travas (requirements) e histórico de campos
  solution.rb, step.rb ideias/soluções, passos e responsáveis
  ice.rb               cálculo e decisão da nota ICE
  activity_log.rb      histórico encadeado (SHA-256), somente leitura
  permission.rb        o que cada tipo de cadastro pode fazer
  notifications.rb     avisos calculados do estado dos cards
  project_snapshot.rb  dados do projeto no formato das telas
app/controllers/       um controller por recurso; respostas Inertia
app/frontend/
  pages/               páginas Inertia (projects/show, settings/show, auth/*)
  components/rumo/     quadro, gaveta do card, editor de solução, filtros, visões
  components/ui/       componentes shadcn/ui (não editar à mão sem motivo)
  lib/rumo.ts          regras de domínio espelhadas no cliente
```

## Licença

Rumo é **código-fonte disponível**, não "open source" no sentido da OSI: você pode usar, estudar, modificar e compartilhar para fins **não comerciais**, sob a [PolyForm Noncommercial 1.0.0](LICENSE.md). Uso comercial não é permitido sem autorização do autor.

Copyright (c) 2026 Bruno Santanna.

Contribuições são bem-vindas: leia [CONTRIBUTING.md](CONTRIBUTING.md) e o [acordo de contribuição](CLA.md).
