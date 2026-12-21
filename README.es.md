<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
    <img src="docs/images/logo.svg" width="220" alt="Rumo">
  </picture>
</p>

<p align="center"><b>Problemas, ideas y soluciones por etapas, con todo el equipo mirando el mismo tablero.</b></p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licencia-Apache%202.0-3346C8" alt="Licencia: Apache 2.0"></a>
  <img src="https://img.shields.io/badge/Rails-8.1-CC0000?logo=rubyonrails&logoColor=white" alt="Rails 8.1">
  <img src="https://img.shields.io/badge/React-19-149ECA?logo=react&logoColor=white" alt="React 19">
  <img src="https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL 17">
  <img src="https://img.shields.io/badge/i18n-ES%20%C2%B7%20PT--BR%20%C2%B7%20EN-555" alt="Español, portugués, inglés">
</p>

<p align="center"><a href="README.md">English</a> · <a href="README.pt-BR.md">Português</a> · <b>Español</b></p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/board-dark.png">
    <img src="docs/images/board.png" alt="Tablero de Rumo: problemas que van de Idea a Finalizado">
  </picture>
</p>

## Por qué Rumo

Casi todo equipo tiene una lista de problemas y un montón de ideas, pero no sabe decir qué se eligió, quién es responsable y si funcionó. Rumo lo convierte en un flujo:

1. **Registra el problema**, no la solución.
2. **Reúne ideas** y ponles puntaje ICE (Impacto, Confianza, Facilidad).
3. **Decide** qué ideas ejecutar, con responsable y plazo.
4. **Mide** el resultado contra una meta, en un período definido.
5. **Cierra el ciclo**: se cumplió o no, queda registrado.

```mermaid
flowchart LR
    A[Idea] --> B[Planificación] --> C[En ejecución] --> D[En medición] --> E[Finalizado]
    A -. "puntaje ICE" .-> B
    B -. "KPI, meta, período" .-> C
    D -. "cumplida / no cumplida" .-> E
```

Cada etapa tiene un control: la tarjeta solo avanza cuando tiene lo que pide la etapa siguiente.

## Funcionalidades

| | |
|---|---|
| **Tablero** | Kanban o lista, filtros por situación, decisión, etapa, área y persona. Orden manual arrastrando las tarjetas. |
| **Decidir** | Ideas ordenadas por el método de priorización del proyecto: ICE (promedio de 0 a 10 o producto de 0 a 1000), RICE, Impacto × Esfuerzo, WSJF (costo del retraso ÷ tamaño) o MoSCoW (obligatorio, importante, deseable, ahora no). También se puede desactivar. |
| **Hacer** | Quién hace qué y hasta cuándo, con subtareas, responsables y plazos. |
| **Medir** | Meta contra resultado, con período de medición. |
| **BI** | Vista por área, etapa, persona, decisión y atrasos. |
| **Historial encadenado** | Cada cambio es un registro con el SHA-256 del anterior. Modificar la base a mano rompe la cadena, y Rumo lo avisa. Expórtala como JSON firmado y verifícala en cualquier lugar. |
| **Colaboración** | Comentarios con @menciones, actualización en tiempo real, notificaciones en la app y por correo. |
| **Roles** | Administrador, gestor, colaborador y lector. |
| **Importación** | Planilla ICE en CSV, con encabezados en español, portugués o inglés. |
| **Tu tablero** | Nombres y colores de etapas y columnas de la lista, por proyecto. |
| **Subtareas** | Una lista por tarjeta, en árbol: cada ítem es una tarjeta hija (casilla + título; abierta, muestra responsable, fechas, salud, tiempo y sus propias subtareas), creada ahí mismo en cualquier nivel. Marcarla la termina en cualquier flujo; desmarcarla la devuelve a la etapa anterior. En los problemas, usar una idea la convierte en subtarea, con el puntaje ICE. El progreso cuenta las subtareas. |
| **Modo tareas** | Un proyecto puede funcionar como lista de tareas: las tarjetas pasan libremente entre etapas, con responsable, plazo y subtareas, y aparecen en Hacer aunque no tengan subtareas. ICE se puede desactivar por proyecto y desaparece de las pantallas. |
| **Varios proyectos juntos** | Elige qué proyectos (o empresas) aparecen en el mismo tablero, con los permisos de cada uno. |
| **MCP para IA** | Asistentes como Claude o Cursor consultan, analizan y actúan sobre las tareas con un token personal (Configuración › Perfil), con tus permisos y todo en el historial. |
| **En todas partes** | Tres idiomas, tema oscuro, instalable en el celular (PWA). |

<table>
  <tr>
    <td width="33%"><img src="docs/images/decide.png" alt="Decidir: ideas ordenadas por puntaje ICE"><p align="center"><sub>Decidir: ideas por puntaje ICE</sub></p></td>
    <td width="33%"><img src="docs/images/do.png" alt="Hacer: responsables, subtareas y plazos"><p align="center"><sub>Hacer: responsables, subtareas y plazos</sub></p></td>
    <td width="33%"><img src="docs/images/bi.png" alt="BI: vista por área, etapa y persona"><p align="center"><sub>BI: dónde está el trabajo</sub></p></td>
  </tr>
</table>

## Primeros pasos

Requisitos: Ruby 4.0, Node 26, Docker.

```bash
docker compose up -d db     # Postgres en localhost:5432
bin/setup                   # gems, paquetes JS, base de datos
bin/rails db:seed           # datos de ejemplo
bin/dev                     # Rails + Vite en http://localhost:3000
```

Los datos de ejemplo salen en portugués. Para inglés o español, usa `SEED_LOCALE` (los textos están en `db/seeds/<idioma>.yml`, y las personas de ejemplo ya vienen en ese idioma):

```bash
SEED_LOCALE=es bin/rails db:seed   # o en; por defecto pt-BR
```

Usuarios de ejemplo (solo para desarrollo): `ana@exemplo.com` / `senha-de-teste` (pt-BR), `anna@example.com` / `test-password` (en), `ana@ejemplo.com` / `clave-de-prueba` (es). Cada idioma se puede cargar una vez en la misma base.

La base se puede configurar con `DB_HOST`, `DB_PORT`, `DB_USER` y `DB_PASSWORD`; en producción usa `DATABASE_URL`.

### Pruebas y verificaciones

```bash
bin/rails test           # pruebas Ruby
bin/rails test:system    # pruebas de navegador (Chrome headless)
npm run check            # TypeScript
bin/rubocop              # estilo
bin/brakeman             # seguridad
```

### Verificar un historial exportado

```bash
bin/rails "rumo:verify[rumo-historial.json]"
```

### MCP (asistentes de IA)

Asistentes como Claude Code, Claude (web y escritorio) y Cursor consultan, analizan y actúan sobre las tareas a través del servidor MCP de Rumo, en `/mcp` (HTTP, JSON-RPC, sin sesión). Responde con los permisos de quien creó el token, y cada cambio queda en el historial con el origen MCP.

1. En **Configuración › Perfil › Acceso por MCP**, crea un token. Solo se muestra una vez: cópialo enseguida. Un token por lugar facilita revocar solo el que necesites.
2. Conecta el asistente:

**Claude Code** (`--scope user` lo deja disponible en todos los proyectos; sin él, solo en la carpeta actual):

```sh
claude mcp add --transport http rumo --scope user https://tu-rumo/mcp --header "Authorization: Bearer rumo_..."
claude mcp list   # debe mostrar "✔ Connected"
```

Para no dejar el token en el comando, usa un `.mcp.json` en el proyecto y exporta `RUMO_TOKEN` en tu shell:

```json
{ "mcpServers": { "rumo": { "type": "http", "url": "https://tu-rumo/mcp", "headers": { "Authorization": "Bearer ${RUMO_TOKEN}" } } } }
```

**Claude en la web o en la app** (Rumo debe ser accesible desde internet): Configuración › Conectores › Añadir conector personalizado, con la URL `https://tu-rumo/mcp`, autenticación **API key**, el token como clave y enviado como **Authorization: Bearer**.

**Claude Desktop por el archivo de configuración** (necesita Node.js): en Settings › Developer › Edit Config, añade esto y reinicia la app:

```json
{
  "mcpServers": {
    "rumo": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "https://tu-rumo/mcp", "--header", "Authorization:${RUMO_AUTH}"],
      "env": { "RUMO_AUTH": "Bearer rumo_..." }
    }
  }
}
```

Herramientas: `list_projects`, `list_tasks`, `get_task`, `analyze`, `find_similar` (tareas con título parecido; `create_task` y `create_many` también devuelven `similar`), `create_task`, `create_many`, `update_task`, `set_dates` (con `push_dependents`), `get_gantt`, `link_tasks`, `unlink_tasks`, `move_task`, `cancel_task`, `reopen_task`, `add_comment`, `add_subtask` (subtarea: tarjeta hija, en cualquier nivel), `set_subtask_done`, `add_solution` (idea), `use_idea`, `update_solution`, `remove_solution`, `restore_solution`, `team_status`, `post_status_update`, `get_journey`.

Tiempo: `get_time_report` (días por etapa, lead y cycle time, tarjetas paradas y tiempo por persona, todo sacado del historial), `start_timer` y `stop_timer` (cronómetro opcional, uno abierto por persona).

Prompts (comandos en el cliente, por ejemplo `/mcp__rumo__weekly_review` en Claude Code): `break_down_goal` (meta existente o en texto: KPI, palancas e iniciativas creadas como propuesta en un lote, para aceptar o deshacer), `plan_initiative` (subtareas, dependencias y fechas de una tarea, respetando el `lock_mode`), `weekly_review` (meta vs ritmo, paradas, bloqueadas, ruta crítica y comentarios para los responsables solo después de tu confirmación) y `whats_missing` (lo que falta para una meta). Solo devuelven instrucciones; los permisos siguen en las herramientas.

#### Rutinas programadas

Una rutina es Claude ejecutándose en un horario, sin nadie mirando: una tarea programada de Claude Code (`/schedule`) o `claude -p "..."` en un cron o CI con el MCP de Rumo configurado.

1. Crea un token aparte con **Token de agente** marcado. Lo que haga entra en el historial con el origen **Agente de IA**, separado del MCP que usa una persona. Guárdalo en una variable de entorno o en los secretos del programador (por ejemplo `RUMO_AGENT_TOKEN`), nunca en el repositorio ni en el texto de la rutina.
2. **Métrica automática:** la rutina lee el número en la fuente y lo registra con la herramienta `record_metric`; sin IA, un script, hoja de cálculo o webhook lo envía directo:

```sh
curl -X POST https://tu-rumo/api/metrics/ID_DE_LA_METRICA/readings \
  -H "Authorization: Bearer $RUMO_AGENT_TOKEN" -H "Content-Type: application/json" \
  -d '{"value": 410, "date": "2026-12-18"}'
```

3. **Revisión semanal:** programa el prompt `weekly_review` con `mode` `unattended` (por ejemplo, los lunes a las 8). En ese modo nunca publica comentarios: el informe termina con los borradores para que una persona los publique.

El token actúa con los permisos de quien lo creó: para la rutina, prefiere una persona solo con el rol necesario.

## Configuración

Todo se configura con variables de entorno, sin secretos en el repositorio (`config/credentials.yml.enc` y `*.key` se ignoran). Consulta [`.env.example`](.env.example): en producción necesitas como mínimo `SECRET_KEY_BASE` (`bin/rails secret`) y `DATABASE_URL`; `APP_HOST` y `SMTP_*` activan los correos. Deploy con Docker o [Kamal](https://kamal-deploy.org): consulta [docs/deploy.md](docs/deploy.md) (en inglés).

### IA integrada (opcional)

Desactivada por defecto. Sin clave, nada llama a una IA y ninguna pantalla muestra funciones de IA.

1. Define el proveedor en **Configuración › Sistema › Inteligencia artificial** (solo admin del sistema) o en el entorno. Lo guardado en la pantalla vale más que el entorno; el campo que quede en blanco allí usa el entorno. La clave escrita en la pantalla se guarda cifrada y es solo de escritura: la pantalla solo muestra que existe, cuándo y quién la guardó, y permite cambiarla, eliminarla o probar la conexión. En el entorno: `AI_PROVIDER=anthropic` con `ANTHROPIC_API_KEY` (Claude, directo por la API de Anthropic) o `AI_PROVIDER=openrouter` con `OPENROUTER_API_KEY` (cualquier modelo de OpenRouter). `AI_MODEL_FAST` y `AI_MODEL_SMART` eligen el modelo de cada tipo de tarea; vacíos, usan los valores del proveedor listados en `.env.example`.
2. En cada proyecto, un administrador activa la IA en **Configuración › Proyecto › Inteligencia artificial**. Los lectores nunca ven la IA. Con la IA activada, partes de los datos del proyecto (como encabezados y filas de la hoja importada) van al proveedor externo.
3. Cada llamada queda registrada con tokens y costo (`ai_usages`). La misma pantalla muestra el consumo del mes y un límite mensual opcional en US$; al alcanzarlo, la IA se detiene hasta el mes siguiente. El precio por millón de tokens viene de `Ai::Pricing` y se puede cambiar con `AI_PRICES`.

Hoy la IA sugiere cómo las columnas de una hoja desordenada corresponden a los campos de Rumo al importar (Configuración › Proyecto › Importar). Siempre revisas el mapeo antes de importar; sin IA, lo haces a mano en la misma vista previa.

## Stack

| Capa | Elección |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript vía [Inertia.js](https://inertia-rails.dev) |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix) |
| Base de datos | PostgreSQL 17 (con `pg_trgm` para búsqueda) |
| Jobs, caché, WebSocket | Solid Queue, Solid Cache, Solid Cable (en el mismo Postgres) |
| Tiempo real | Live props de Inertia sobre Action Cable |
| Pruebas | Minitest, Capybara + Cuprite |
| Deploy | Docker / Kamal |

## Mapa del código

```
app/models/
  card.rb              etapas, controles (requisitos) e historial de campos
  solution.rb          ideas (usar una crea la subtarea)
  ice.rb               puntaje ICE y decisión
  prioritization.rb    puntaje y decisión por método (ICE, RICE, matriz, WSJF, MoSCoW)
  activity_log.rb      historial encadenado (SHA-256), solo agrega
  activity_export.rb   exportación firmada y verificación
  permission.rb        qué puede hacer cada rol
  notifications.rb     avisos calculados del estado de la tarjeta, historial y comentarios
  project_snapshot.rb  datos del proyecto con la forma de las pantallas
config/locales/        traducciones del servidor (pt-BR, en, es)
app/frontend/
  locales/             traducciones de la interfaz; pt-BR.ts es la referencia, en.ts y es.ts los revisa TypeScript
  pages/               páginas Inertia
  components/rumo/     tablero, panel de la tarjeta, editor de soluciones, filtros, vistas
  components/ui/       componentes shadcn/ui
  lib/rumo.ts          reglas de dominio replicadas en el cliente
```

## Traducciones

Todos los textos están en `app/frontend/locales/` y `config/locales/`. Para agregar un idioma, copia `en.ts` y `en.yml`, tradúcelos y agrega el código en `User::LOCALES`. TypeScript señala cualquier clave que falte. El historial guarda claves y valores neutros, así que cada persona lee el mismo historial en su idioma.

## Usar Rumo: qué está permitido

Rumo es open source bajo la [Apache License 2.0](LICENSE). En palabras simples (lo que vale es el texto de la licencia):

**Puedes**
- Usarlo gratis, en tu empresa o en proyectos personales, sin límite de usuarios.
- Usarlo comercialmente: alojarlo para clientes, ofrecerlo como servicio pago, cobrar por implementación, soporte o personalización.
- Modificarlo, hacer un fork y mantener tus cambios privados o publicarlos.
- Redistribuirlo, original o modificado, incluso dentro de un producto comercial.

**Debes**
- Mantener el [LICENSE](LICENSE) y el archivo [NOTICE](NOTICE) en toda copia que distribuyas.
- Marcar los archivos que cambiaste, para que se distinga tu versión de la original.
- Mantener los avisos de copyright y de autoría que ya existen en el código.

**No puedes**
- Usar el **nombre o el logo de Rumo** para sugerir que tu producto, fork o servicio es el Rumo oficial o que cuenta con el aval del proyecto. La licencia no otorga derechos de marca (sección 6). Decir "basado en Rumo" o "compatible con Rumo" está bien; un fork distribuido debe tener nombre y logo propios.
- Responsabilizar a los autores: el software se entrega "tal cual", sin garantía (secciones 7 y 8).

Si tienes dudas sobre tu caso, abre un issue y pregunta.

## Contribuir

Las contribuciones son bienvenidas. Lee [CONTRIBUTING.md](CONTRIBUTING.md) antes. No hay CLA: firma cada commit con el [DCO](https://developercertificate.org) (`git commit -s`).

## Licencia

[Apache License 2.0](LICENSE). Copyright 2026 Bruno Santanna. El nombre y el logo de Rumo pertenecen a Bruno Santanna y no forman parte de la licencia.
