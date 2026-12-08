<p align="center"><img src="public/icon.svg" width="64" height="64" alt=""></p>

<h1 align="center">Rumo</h1>

<p align="center">Problemas, ideas y soluciones por etapas, con todo el equipo mirando el mismo tablero.</p>

<p align="center"><a href="README.md">English</a> · <a href="README.pt-BR.md">Português</a> · <b>Español</b></p>

---

**Idea → Planificación → En ejecución → En medición → Finalizado**

Rumo ayuda al equipo a elegir los problemas correctos, priorizar ideas con el puntaje ICE, ejecutar las soluciones elegidas con responsable y plazo, y comprobar si la meta se cumplió de verdad.

## Funcionalidades

- **Tablero** en Kanban o lista, con filtros por situación, decisión, etapa, área y persona. Orden manual arrastrando las tarjetas.
- **Decidir**: ideas ordenadas por puntaje ICE (Impacto, Confianza, Facilidad), como promedio (0 a 10) o producto (0 a 1000).
- **Hacer**: quién hace qué y hasta cuándo, con pasos, responsables y bloqueos.
- **Medir**: meta contra resultado, con período de medición.
- **BI**: vista por área, etapa, persona, decisión y atrasos.
- **Controles por etapa**: una tarjeta solo avanza cuando tiene lo que la etapa pide (ej.: KPI, meta y período antes de ejecutar).
- **Historial encadenado**: cada cambio es un registro con el SHA-256 del anterior. Si alguien modifica la base de datos a mano, la cadena se rompe y Rumo lo avisa. Exporta la cadena como JSON firmado y verifícala en cualquier lugar.
- **Comentarios y @menciones**, con notificaciones.
- **Tiempo real**: quien tiene el tablero abierto ve los cambios de los demás al instante.
- **Notificaciones** en la app y por correo (plazos, nuevo responsable, cambio de etapa, bloqueos, fin de la medición, menciones).
- **Tipos de usuario**: administrador, gestor, colaborador y lector.
- **Importación de planilla ICE** (CSV, encabezados en español, portugués o inglés).
- **Tablero configurable**: nombres y colores de etapas y columnas de la lista por proyecto.
- **Tres idiomas** (español, portugués e inglés), **tema oscuro** e instalable en el celular (PWA).

## Stack

| Capa | Elección |
|---|---|
| Backend | Ruby on Rails 8.1 (Ruby 4.0) |
| Frontend | React 19 + TypeScript vía [Inertia.js](https://inertia-rails.dev) 3 |
| UI | Tailwind CSS v4 + [shadcn/ui](https://ui.shadcn.com) (Radix) |
| Base de datos | PostgreSQL 17 (con `pg_trgm` para búsqueda) |
| Jobs, caché, WebSocket | Solid Queue, Solid Cache, Solid Cable (en el mismo Postgres) |
| Tiempo real | Live props de Inertia sobre Action Cable |
| Pruebas | Minitest, Capybara + Cuprite |
| Deploy | Docker / Kamal |

## Ejecutar localmente

Requisitos: Ruby 4.0, Node 26, Docker.

```bash
docker compose up -d db     # Postgres en localhost:5432
bin/setup                   # gems, paquetes JS, base de datos
bin/rails db:seed           # datos de ejemplo
bin/dev                     # Rails + Vite en http://localhost:3000
```

Usuario de ejemplo: `ana@exemplo.com` / `senha-de-teste` (definido en `db/seeds.rb`, solo para desarrollo).

La configuración de la base se puede cambiar con `DB_HOST`, `DB_PORT`, `DB_USER` y `DB_PASSWORD`; en producción usa `DATABASE_URL`.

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

## Configuración

Todo se configura con variables de entorno, sin secretos en el repositorio (`config/credentials.yml.enc` y `*.key` se ignoran). Consulta [`.env.example`](.env.example): en producción necesitas como mínimo `SECRET_KEY_BASE` (`bin/rails secret`) y `DATABASE_URL`; `APP_HOST` y `SMTP_*` activan los correos.

## Traducciones

Todos los textos están en `app/frontend/locales/` y `config/locales/`. Para agregar un idioma, copia `en.ts` y `en.yml`, tradúcelos y agrega el código en `User::LOCALES`. TypeScript señala cualquier clave que falte. El historial guarda claves y valores neutros, así que cada persona lee el mismo historial en su idioma.

## Licencia

Rumo es open source bajo la [Apache License 2.0](LICENSE): puedes usarlo, modificarlo y distribuirlo, incluso con fines comerciales, siempre que mantengas el aviso de copyright y el archivo [NOTICE](NOTICE).

Copyright 2026 Bruno Santanna.

Las contribuciones son bienvenidas: consulta [CONTRIBUTING.md](CONTRIBUTING.md).
