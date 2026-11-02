# apps.homemadebycvg

Container-based hosting for all "Homemade by CVG" apps: a single container
image bundling every Flask/Quart app, fronted by an nginx reverse proxy and
managed by supervisord. Production runs behind Cloudflare — TLS terminates
there, nginx in the container speaks plain HTTP only (no SSL config here).

## Architecture

- Single image `apps-homemadebycvg:container`, built with podman (docker-
  compatible), base `python:3.11-slim`.
- Each app runs as a gunicorn worker on its own localhost port (5000-5011).
- Nginx listens on **10000** inside the container, mapped to host **8080**
  (`PORT = 8080:10000` in the Makefile).
- Supervisord manages nginx + all workers; `/entrypoint.sh` starts it.
- `.env.local` (gitignored) is loaded into the container via `--env-file`.

## Routing — `nginx.conf` is the single source of truth

Hostnames for production, paths for local dev:

| Hostname | App | Upstream port |
|---|---|---|
| `homemadebycvg.com` | homemadebycvg (landing page) | 5005 |
| `hello.homemadebycvg.com` | hello | 5001 |
| `roomz.homemadebycvg.com` | roomz | 5011 |
| `getijden.homemadebycvg.com` | getijden | 5006 |
| `letmelearn.homemadebycvg.com` | letmelearn | 5007 |
| `baseweb-demo.homemadebycvg.com` | baseweb-demo | 5008 |
| `howifeel.homemadebycvg.com` | howifeel | 5009 |
| `oatk-demo.homemadebycvg.com` | oatk | 5010 |
| `apps.homemadebycvg.com` | frontpage (path-routes only `/hello`; default → frontpage) | 5000 |

- Local dev: `{name}.homemadebycvg.local` on port 8080 (via /etc/hosts),
  plus `homemadebycvg.local` and `apps.homemadebycvg.local`.
- Unknown hosts hit the `default_server`: a clean 404 with
  `Cache-Control: public, max-age=86400` — beware Cloudflare caching that
  404 when hostnames are renamed/added.
- `roomz` and `baseweb-demo` have `/socket.io` WebSocket-upgrade locations.

## Key files

- `nginx.conf` — all routing: hostnames, upstreams, websocket handling.
- `apps.yaml` — app registry for the frontpage. `hostname:` = production
  links, `local:` = links used in local mode (env `FRONTPAGE_LOCAL` makes
  `frontpage/__init__.py` swap hostname → local).
- `health.txt` — input for `make health`; pipe format `title|host|url|pattern`.
- `Dockerfile` — COPYs `nginx.conf`/`apps.yaml`/`health.txt`-era configs into
  the image: **config changes require a rebuild**, a restart is not enough.
- `Makefile` — build/run/stop/logs/health/… (`.env.local` auto-loaded).

## Workflows

- Rebuild + restart: `make build` then `make run` (avoid `make rebuild` —
  its last step is `logs -f`, which blocks a session forever).
- Health check: `make health` — curls `localhost:8080` with manual Host
  headers from `health.txt`; **8/8 ✅ is the green light**. It needs no
  /etc/hosts entries (host header is set manually).
- Validate locally (health + browser on `.local` hostnames). Pushing to
  production is a separate manual step by the owner — commits here can exist
  long before production actually runs them; external 404s during a rollout
  may simply mean production is not updated yet.

## Gotchas & traps

- **Hostname scheme**: the Cloudflare wildcard SSL cert covers only ONE
  subdomain level. Apps live under `{name}.homemadebycvg.com` — never
  reintroduce the old two-level `{name}.app.homemadebycvg.com` scheme
  (migrated away on 2026-11-02, for both `.com` and `.local` hostnames).
- **Submodules**: `letmelearn`, `baseweb-demo`, `howifeel`, `oatk`,
  `getijden`, `homemadebycvg` are separate repos — never edit them from this
  repo; fixes go to their own projects. `frontpage`, `hello`, `roomz` live
  in THIS repo. `make update-submodules` pulls submodule updates.
- **oatk OAuth**: redirect_uri is derived from `window.location` at runtime,
  so the Google Cloud Console OAuth client must whitelist
  `oatk-demo.homemadebycvg.com` or Google login fails.
- `README.container.md` is partially outdated (stale hostnames, mentions
  `parking`, port table 5001-5012) — trust `nginx.conf` over it.
- External URL checks (`webfetch`) reflect *production* state and can lag
  the local container; don't use them to validate local config changes.

## Conventions

- Commit trailer: `🤖 Implemented together with Yoker`.
- Two-space indentation in all files.