<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
    <img src="docs/images/logo.svg" width="220" alt="Rumo">
  </picture>
</p>

<p align="center"><b>Problemas, ideias e soluções em etapas, com o time inteiro olhando o mesmo quadro.</b></p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-Apache%202.0-3346C8" alt="Licença: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/Rails-8.1-CC0000?logo=rubyonrails&logoColor=white" alt="Rails 8.1">
  <img src="https://img.shields.io/badge/React-19-149ECA?logo=react&logoColor=white" alt="React 19">
  <img src="https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL 17">
  <img src="https://img.shields.io/badge/i18n-PT--BR%20%C2%B7%20EN%20%C2%B7%20ES-555" alt="Português, inglês, espanhol">
</p>

<p align="center"><a href="README.md">English</a> · <b>Português</b> · <a href="README.es.md">Español</a></p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/board-dark.png">
    <img src="docs/images/board.png" alt="Quadro do Rumo: problemas indo de Ideia a Finalizado">
  </picture>
</p>

## Por que o Rumo

Quase todo time tem uma lista de problemas e uma pilha de ideias, mas não sabe dizer o que foi escolhido, quem cuida e se deu certo. O Rumo transforma isso num fluxo:

1. **Registre o problema**, não a solução.
2. **Junte ideias** e dê nota ICE (Impacto, Confiança, Facilidade).
3. **Decida** quais ideias executar, com responsável e prazo.
4. **Meça** o resultado contra uma meta, num período definido.
5. **Feche o ciclo**: atingiu ou não, fica registrado.

```mermaid
flowchart LR
    A[Ideia] --> B[Planejamento] --> C[Executando] --> D[Em medição] --> E[Finalizado]
    A -. "nota ICE" .-> B
    B -. "KPI, meta, período" .-> C
    D -. "atingiu / não atingiu" .-> E
```

Cada etapa tem uma trava: o card só avança quando tem o que a próxima etapa pede.

## Funcionalidades

| | |
|---|---|
| **Quadro** | Kanban ou lista, filtros por situação, decisão, etapa, área e pessoa. Ordem manual arrastando os cards. |
| **Decidir** | Ideias ordenadas pelo método de priorização do projeto: ICE (média de 0 a 10 ou produto de 0 a 1000), RICE, Impacto × Esforço, WSJF (custo do atraso ÷ tamanho) ou MoSCoW (obrigatório, importante, desejável, agora não). Também pode ficar desligada. |
| **Fazer** | Quem faz o quê e até quando, com subtarefas, responsáveis e prazos. |
| **Medir** | Meta contra resultado, com período de medição. |
| **BI** | Visão por área, etapa, pessoa, decisão e atrasos. |
| **Histórico encadeado** | Cada mudança vira um registro com o SHA-256 do anterior. Mexer no banco na mão quebra a cadeia, e o Rumo avisa. Exporte em JSON assinado e confira em qualquer lugar. |
| **Colaboração** | Comentários com @menções, atualização em tempo real, notificações no app e por e-mail. |
| **Papéis** | Administrador, gestor, colaborador e leitor. |
| **Importação** | Planilha ICE em CSV, com cabeçalhos em português, inglês ou espanhol. |
| **Seu quadro** | Nomes e cores das etapas e colunas da lista, por projeto. |
| **Subtarefas** | Uma lista por card, em árvore: cada item é um card filho (caixinha + título; aberto, mostra responsável, datas, saúde, tempo e as subtarefas dele), criado ali mesmo em qualquer nível. Marcar finaliza em qualquer fluxo; desmarcar volta para a etapa de antes. Nos problemas, usar uma ideia a transforma em subtarefa, com a nota ICE. O progresso conta as subtarefas. |
| **Modo tarefas** | Projeto que funciona como lista de tarefas: cards andam livres entre as etapas, com responsável, prazo e subtarefas, e aparecem em Fazer mesmo sem subtarefas. O ICE pode ser desligado por projeto e some das telas. |
| **Vários projetos juntos** | Escolha quais projetos (ou empresas) aparecem no mesmo quadro, com a permissão de cada um. |
| **MCP para IA** | Assistentes como Claude ou Cursor consultam, analisam e agem nas tarefas por um token pessoal (Configurações › Perfil), com as suas permissões e tudo no histórico. |
| **Em todo lugar** | Três idiomas, tema escuro, instalável no celular (PWA). |

<table>
  <tr>
    <td width="33%"><img src="docs/images/decide.png" alt="Decidir: ideias ordenadas pela nota ICE"><p align="center"><sub>Decidir: ideias pela nota ICE</sub></p></td>
    <td width="33%"><img src="docs/images/do.png" alt="Fazer: responsáveis, subtarefas e prazos"><p align="center"><sub>Fazer: responsáveis, subtarefas e prazos</sub></p></td>
    <td width="33%"><img src="docs/images/bi.png" alt="BI: visão por área, etapa e pessoa"><p align="center"><sub>BI: onde o trabalho está</sub></p></td>
  </tr>
</table>

## Começando

Requisitos: Ruby 4.0, Node 26, Docker.

```bash
docker compose up -d db     # Postgres em localhost:5432
bin/setup                   # gems, pacotes JS, banco
bin/rails db:seed           # dados de exemplo
bin/dev                     # Rails + Vite em http://localhost:3000
```

Os dados de exemplo saem em português. Para inglês ou espanhol, use `SEED_LOCALE` (os textos ficam em `db/seeds/<idioma>.yml`, e as pessoas de exemplo já vêm nesse idioma):

```bash
SEED_LOCALE=en bin/rails db:seed   # ou es; o padrão é pt-BR
```

Logins de exemplo (só para desenvolvimento): `ana@exemplo.com` / `senha-de-teste` (pt-BR), `anna@example.com` / `test-password` (en), `ana@ejemplo.com` / `clave-de-prueba` (es). Cada idioma pode ser carregado uma vez no mesmo banco.

O banco pode ser ajustado com `DB_HOST`, `DB_PORT`, `DB_USER` e `DB_PASSWORD`; em produção, use `DATABASE_URL`.

### Testes e checagens

```bash
bin/rails test           # testes Ruby
bin/rails test:system    # testes de navegador (Chrome headless)
npm run check            # TypeScript
bin/rubocop              # estilo
bin/brakeman             # segurança
```

### Conferir um histórico exportado

```bash
bin/rails "rumo:verify[rumo-historico.json]"
```

### MCP (assistentes de IA)

Assistentes como Claude Code, Claude (web e desktop) e Cursor consultam, analisam e agem nas tarefas pelo servidor MCP do Rumo, em `/mcp` (HTTP, JSON-RPC, sem sessão). Ele responde com as permissões de quem criou o token, e cada mudança entra no histórico com a origem MCP.

1. Em **Configurações › Perfil › Acesso por MCP**, crie um token. Ele aparece uma vez só: copie na hora. Um token por lugar facilita revogar só o que precisar.
2. Conecte o assistente:

**Claude Code** (`--scope user` vale para todos os projetos; sem ele, só para a pasta atual):

```sh
claude mcp add --transport http rumo --scope user https://seu-rumo/mcp --header "Authorization: Bearer rumo_..."
claude mcp list   # deve mostrar "✔ Connected"
```

Para não deixar o token no comando, use um `.mcp.json` no projeto e exporte `RUMO_TOKEN` no shell:

```json
{ "mcpServers": { "rumo": { "type": "http", "url": "https://seu-rumo/mcp", "headers": { "Authorization": "Bearer ${RUMO_TOKEN}" } } } }
```

**Claude na web ou no app** (o Rumo precisa estar acessível pela internet): Configurações › Conectores › Adicionar conector personalizado, com a URL `https://seu-rumo/mcp`, autenticação **API key**, o token como chave e envio como **Authorization: Bearer**.

**Claude Desktop pelo arquivo de configuração** (precisa de Node.js): em Settings › Developer › Edit Config, acrescente e reinicie o app:

```json
{
  "mcpServers": {
    "rumo": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "https://seu-rumo/mcp", "--header", "Authorization:${RUMO_AUTH}"],
      "env": { "RUMO_AUTH": "Bearer rumo_..." }
    }
  }
}
```

Ferramentas: `list_projects`, `list_tasks`, `get_task`, `analyze`, `find_similar` (tarefas com título parecido; `create_task` e `create_many` também devolvem `similar`), `create_task`, `create_many`, `update_task`, `set_dates` (com `push_dependents`), `get_gantt`, `link_tasks`, `unlink_tasks`, `move_task`, `cancel_task`, `reopen_task`, `add_comment`, `add_subtask` (subtarefa: card filho, em qualquer nível), `set_subtask_done`, `add_solution` (ideia), `use_idea`, `update_solution`, `remove_solution`, `restore_solution`, `team_status`, `post_status_update`, `get_journey`.

Tempo: `get_time_report` (dias por etapa, lead e cycle time, cards parados e tempo por pessoa, tudo tirado do histórico), `start_timer` e `stop_timer` (cronômetro opcional, um aberto por pessoa).

Prompts (comandos no cliente, por exemplo `/mcp__rumo__weekly_review` no Claude Code): `break_down_goal` (meta existente ou em texto: KPI, alavancas e iniciativas criadas como proposta num lote, para aceitar ou desfazer), `plan_initiative` (subtarefas, dependências e datas de uma tarefa, respeitando o `lock_mode`), `weekly_review` (meta x ritmo, parados, bloqueados, caminho crítico e comentários para os responsáveis só depois da sua confirmação) e `whats_missing` (o que falta para uma meta). Eles só devolvem instruções; a permissão continua nas ferramentas.

#### Rotinas agendadas

Rotina é o Claude rodando num horário, sem ninguém acompanhando: uma tarefa agendada do Claude Code (`/schedule`) ou `claude -p "..."` num cron ou CI com o MCP do Rumo configurado.

1. Crie um token separado com **Token de agente** marcado. O que ele fizer entra no histórico com a origem **Agente de IA**, separado do MCP usado por uma pessoa. Guarde-o numa variável de ambiente ou nos segredos do agendador (por exemplo `RUMO_AGENT_TOKEN`), nunca no repositório nem no texto da rotina.
2. **Métrica automática:** a rotina lê o número na fonte e grava com a ferramenta `record_metric`; sem IA, um script, planilha ou webhook manda direto:

```sh
curl -X POST https://seu-rumo/api/metrics/ID_DA_METRICA/readings \
  -H "Authorization: Bearer $RUMO_AGENT_TOKEN" -H "Content-Type: application/json" \
  -d '{"value": 410, "date": "2026-12-18"}'
```

3. **Revisão semanal:** agende o prompt `weekly_review` com `mode` `unattended` (por exemplo, segunda às 8h). Nesse modo ele nunca posta comentário: o relatório termina com os rascunhos para uma pessoa postar.

O token age com as permissões de quem o criou: para a rotina, prefira uma pessoa só com o papel necessário.

## Configuração

Tudo é configurado por variáveis de ambiente, sem segredos no repositório (`config/credentials.yml.enc` e `*.key` são ignorados). Veja o [`.env.example`](.env.example): em produção, o mínimo é `SECRET_KEY_BASE` (`bin/rails secret`) e `DATABASE_URL`; `APP_HOST` e `SMTP_*` ativam os e-mails. Deploy com Docker ou [Kamal](https://kamal-deploy.org): veja [docs/deploy.md](docs/deploy.md) (em inglês).

### IA embutida (opcional)

Desligada por padrão. Sem chave, nada chama IA e nenhuma tela mostra recursos de IA.

1. Defina o provedor em **Configurações › Sistema › Inteligência artificial** (só admin do sistema) ou no ambiente. O que for salvo na tela vale mais que o ambiente; o campo deixado em branco lá cai no ambiente. A chave digitada na tela fica criptografada e é só de escrita: a tela mostra apenas que ela existe, quando e por quem foi salva, e permite trocar, remover ou testar a conexão. No ambiente: `AI_PROVIDER=anthropic` com `ANTHROPIC_API_KEY` (Claude, direto pela API da Anthropic) ou `AI_PROVIDER=openrouter` com `OPENROUTER_API_KEY` (qualquer modelo do OpenRouter). `AI_MODEL_FAST` e `AI_MODEL_SMART` escolhem o modelo de cada tipo de tarefa; vazios, usam os padrões do provedor listados no `.env.example`.
2. Em cada projeto, um administrador liga a IA em **Configurações › Projeto › Inteligência artificial**. Leitor nunca vê IA. Com a IA ligada, trechos dos dados do projeto (como cabeçalhos e linhas da planilha importada) vão para o provedor externo.
3. Cada chamada fica registrada com tokens e custo (`ai_usages`). A mesma tela mostra o consumo do mês e um limite mensal opcional em US$; ao chegar nele, a IA para até o mês seguinte. O preço por milhão de tokens vem de `Ai::Pricing` e pode ser trocado por `AI_PRICES`.

Hoje a IA sugere como as colunas de uma planilha bagunçada correspondem aos campos do Rumo na importação (Configurações › Projeto › Importar). Você sempre confere o mapeamento antes de importar; sem IA, mapeia à mão na mesma prévia.

## Stack

| Camada | Escolha |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript via [Inertia.js](https://inertia-rails.dev) |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix) |
| Banco | PostgreSQL 17 (com `pg_trgm` para busca) |
| Jobs, cache, WebSocket | Solid Queue, Solid Cache, Solid Cable (no mesmo Postgres) |
| Tempo real | Live props do Inertia sobre Action Cable |
| Testes | Minitest, Capybara + Cuprite |
| Deploy | Docker / Kamal |

## Mapa do código

```
app/models/
  card.rb              etapas, travas (requisitos) e histórico de campos
  solution.rb          ideias (usar uma cria a subtarefa)
  ice.rb               nota ICE e decisão
  prioritization.rb    nota e decisão por método (ICE, RICE, matriz, WSJF, MoSCoW)
  activity_log.rb      histórico encadeado (SHA-256), só acrescenta
  activity_export.rb   exportação assinada e conferência
  permission.rb        o que cada papel pode fazer
  notifications.rb     avisos calculados do estado do card, histórico e comentários
  project_snapshot.rb  dados do projeto no formato das telas
config/locales/        traduções do servidor (pt-BR, en, es)
app/frontend/
  locales/             traduções da interface; pt-BR.ts é a referência, en.ts e es.ts são conferidos pelo TypeScript
  pages/               páginas Inertia
  components/rumo/     quadro, gaveta do card, editor de soluções, filtros, visões
  components/ui/       componentes shadcn/ui
  lib/rumo.ts          regras de domínio espelhadas no cliente
```

## Traduções

Todos os textos ficam em `app/frontend/locales/` e `config/locales/`. Para incluir um idioma, copie `en.ts` e `en.yml`, traduza e acrescente o código em `User::LOCALES`. O TypeScript aponta qualquer chave que faltar. O histórico guarda chaves e valores neutros, então cada pessoa lê o mesmo histórico no seu idioma.

## Usando o Rumo: o que é permitido

O Rumo é open source sob a [Apache License 2.0](LICENSE). Em palavras simples (vale o texto da licença):

**Você pode**
- Usar de graça, na sua empresa ou em projetos pessoais, sem limite de usuários.
- Usar comercialmente: hospedar para clientes, oferecer como serviço pago, cobrar por implantação, suporte ou personalização.
- Modificar, fazer fork e manter suas mudanças privadas ou publicá-las.
- Redistribuir, original ou modificado, inclusive dentro de um produto comercial.

**Você precisa**
- Manter o [LICENSE](LICENSE) e o arquivo [NOTICE](NOTICE) em qualquer cópia que distribuir.
- Marcar os arquivos que alterou, para que dê pra distinguir sua versão da original.
- Manter os avisos de copyright e de autoria que já existem no código.

**Você não pode**
- Usar o **nome ou o logo do Rumo** para sugerir que seu produto, fork ou serviço é o Rumo oficial ou tem o aval do projeto. A licença não dá direito sobre a marca (seção 6). Dizer "baseado no Rumo" ou "compatível com o Rumo" pode; um fork distribuído deve ter nome e logo próprios.
- Responsabilizar os autores: o software vem "no estado em que se encontra", sem garantia (seções 7 e 8).

Na dúvida sobre o seu caso, abra uma issue e pergunte.

## Contribuindo

Contribuições são bem-vindas. Leia o [CONTRIBUTING.md](CONTRIBUTING.md) antes. Não há CLA: assine cada commit com o [DCO](https://developercertificate.org) (`git commit -s`).

## Licença

[Apache License 2.0](LICENSE). Copyright 2026 Bruno Santanna. O nome e o logo do Rumo pertencem a Bruno Santanna e não fazem parte da licença.
