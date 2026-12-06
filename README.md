# Shop AI on GCP: minimal kit

**This folder is itself a working rehearsal repo.** Tonight: create an empty GitHub repo
(e.g. `shop-ai-rehearsal`), copy everything in here into it, push, and follow the steps below.
Tomorrow: `infra/07_new_repo.sh` moves the same cloud setup onto your real repo.

Copy these folders into your repo root: `infra/`, `.github/`, `docker-compose.yml`, `.env.example`, `.gitignore`.
Merge the `api/`, `agent/` and `web/` templates into your own service folders. Keep the Dockerfiles and the files that say "Cloud Run" in their comments.

```
repo/
  web/    React (Vite) + nginx      -> Cloud Run service "web"   (public)
  api/    FastAPI: orders, inventory -> Cloud Run service "api"   (public)
  agent/  LangGraph + Gemini + RAG   -> Cloud Run service "agent" (private: only api may call it)
  infra/  scripts + cloudbuild.yaml  (one pipeline for all three)
```

## Order of steps (Cloud Shell, from the repo root)

| # | Command | When | Time |
|---|---------|------|------|
| 0 | `bash infra/00_preflight.sh` | first, once (read-only) | 1 min |
| 0 | `bash infra/00_init_env.sh` (press Enter to accept defaults; saves ~/shop-ai.env outside the repo) | once | 2 min |
| 1 | `bash infra/01_setup.sh` | once | 3 min |
| 2 | `bash infra/02_secrets.sh` (paste Neon **pooled** URL + Gemini key) | once | 2 min |
| 3 | `bash infra/03_first_deploy.sh` | once | 4 min |
| 4 | Console: Cloud Build > Repositories > 2nd gen > Create host connection (`github-conn`, same region) > install the GitHub App > Link repository | once | 5 min |
| 4 | `bash infra/04_github_cicd.sh` | once | 1 min |
| - | `git push` to main | every phase | 2-4 min |
| 5 | `bash infra/05_lb_armor_optional.sh` | stretch, only if on time | 15 min |
| 6 | `bash infra/06_phase.sh tag phase1` / `list` / `rollback` | after each phase | seconds |
| 7 | `bash infra/07_new_repo.sh switch` / `db` / `clean` | tomorrow: reuse setup for the new repo | 10 min |
| 8 | `bash infra/08_warm.sh on` / `off` | demo day: no cold starts (and Neon kept awake) / after the event | 1 min |
| 99 | `bash infra/99_cleanup.sh` | after the hackathon | 2 min |

First deploy of the real code: push once, or run `gcloud builds triggers run deploy-api --region=asia-southeast1 --branch=main` (and the same for `deploy-agent` and `deploy-web`).

Emergency manual deploy (if CI is broken): `gcloud run deploy api --source ./api --region=asia-southeast1`. This keeps all settings.

## How a change reaches users (and where it is tested)
1. **Pull request** → GitHub Actions (`.github/workflows/ci.yml`): unit tests, frontend build, **integration tests**
   (`tests/integration`, real HTTP through api → agent → Postgres, fake LLM), Docker builds.
   Turn on branch protection for `main` so a red PR can't be merged.
2. **Merge to main** → Cloud Build (`infra/cloudbuild.yaml`): build → push → deploy as **candidate with 0% traffic**
   → `infra/smoke_test.sh` checks the candidate URL → **only then** traffic moves to it. If it fails, users stay on the old version.
3. **Before tagging a phase** → `bash infra/smoke_test.sh e2e <api-url>`: real chat with real Gemini, twice (memory).

## Neon
- Create the project in **AWS Asia Pacific (Singapore)**, the same city as Cloud Run `asia-southeast1`.
- Use the **pooled** connection string (host contains `-pooler`) for the app. Use the direct one for migrations and `pg_dump`.
- Before the demo, wake the DB: `curl <api-url>/api/health/db`. On the free plan it sleeps after 5 idle minutes.

## Tested here
- api and agent: run with FastAPI TestClient.
- agent memory: tested with Postgres 16; the conversation survives a restart.
- api → agent: tested end to end locally.
- nginx template: rendered and served locally (config.js, SPA routes, asset caching).
- Integration tests: 5 passed against locally running api + agent (fake LLM) + Postgres 16.
- `smoke_test.sh`: passes on a good revision, fails (exit 1) when the commit doesn't match; `e2e` mode tested.
- `ci.yml`: checked with actionlint.
- Rehearsal React app (`web/`): `npm install` + `npm run build` OK; full chain web → api → agent → Postgres memory tested locally.
- Scripts: `bash -n` syntax check, and every gcloud flag checked against `gcloud --help`.
- Not run against a real GCP project from here, so do one rehearsal.
