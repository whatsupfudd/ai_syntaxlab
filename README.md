# SyntaxLab — SYN-QA-00 through SYN-QA-03

Independent FUDD NLP research application (`ai_syntaxlab` repository, `syntaxlab` package), bootstrap release 0.1.0.3. Internal development only. Server and persistent Wapp, no user-facing CLI, no tenant/auth/RLS/RBAC. PostgreSQL relational data only. All CI scripts Haskell. The initial engine is a **whitespace-unit counter, not AI Syntax**: QA-04 is the next workstream. See docs for scope and source references.

## 1. Repository and tools

GHC 9.10.3, Stack LTS 24.65, PostgreSQL 15+ (UTF-8), Hpack via Stack. Native/Fuddle build requires the team's EasyWordy host dependencies and matching compiler ABI. There is no Python component in this increment.

Unpack into a new independent repository, or from this delivery directory run:

```sh
runghc ci/integrate_03.hs /path/to/ai_syntaxlab
```

The script preflights conflicting existing files before copying, does not commit or apply SQL. Alternatively use the whole archive as the initial repository tree. `stack.yaml.lock` is not fabricated: generate it with Stack during first successful build and commit it with the generated Cabal file if that is the team's convention. The archive `.gitignore` ignores generated Cabal initially.

## 2. Install database

Create a dedicated empty development database using existing deployment conventions. Set `PGDATABASE`, `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD` as appropriate for psql; use a DB owner with schema creation rights. No application user or RLS setup.

```sh
runghc ci/install_03.hs --install-new
```

This applies `Support/001_syntaxlab_core.sql`, `002_syntaxlab_corpus.sql`, `003_syntaxlab_execution.sql` sequentially, stops on errors, and refuses if schema already exists. Migration 002 seeds 120 cases in three corpora; each is published initially. No synthetic "reviewed" label. The SQL functions implement typed atomic transitions; Hasql-TH and Hasql-Transaction execute them. `schema_release` must be at version 3.

## 3. Build and start server

```sh
stack build
stack test
cp examples/syntaxlab.yaml syntaxlab.local.yaml
# Edit DB connection, host, port and worker count.
stack exec -- syntaxlabs --config syntaxlab.local.yaml
```

Default example service binds 127.0.0.1:8117. Adjust for the internal EasyWordy deployment. Server holds its own pool and two workers by default. A run is durable after HTTP 202; worker restart recovery after 60s lease expiry. Job execution budget 5s, three attempts. Cancellation fences result settlement immediately. No DB connection during computation.

## 4. Wapp installation

* `Native/`: use the EasyWordy Native package universe exactly as in AteVenture. Adjust `Native/stack.yaml` paths to your local checkout; build plugin with existing EW plugin build tooling, register `syntaxlab` using `Wapp.Apps.SyntaxLab.ModulesDef.ew_plugin_init`. Set `SYNTAXLAB_URL` on the EasyWordy process to the internal HTTP base. Native ABI pool argument is unused; only HTTP requests are made.
* `Wapp/`: build `BuildPage.elm` and `DynRoutes.elm` using the normal Fuddle SSR toolchain, with the host's `Lib/lib` and `Lib/elm-html-string/src` symlink/layout as in AteVenture (not included in this repository). Produce `app/index.html`, `js/dynRouter.js` and copy `resources/css`, `resources/js` using the normal build pipeline. `project.sh` defines APP_NAME. `syntaxlab.yaml` registers function routes and Native package. Adapt `rootPath`, Wapp UUID and the host pool placeholders to deployment, keep app registration/launcher consistent.
* The accessible EasyWordy `wsStreamInit` requires a host-issued transport SID and maps it to the Wapp. The supplied lightweight connector uses `data-ew-sid` on `wsConnector` (preferred host injection) or `?sid=` from the existing launcher, plus optional `data-ew-api-base` for different host/port. Without it, page explicitly reports that host transport is required. This does **not** implement auth or user state in SyntaxLab. Host registration and real connection must be qualified on team's system. See `docs/SYN-API-001.md` for fallback and notification plan. Use exactly one HTMX WS connector; no additional EasyWordy JS connection on same page.

## 5. Wapp acceptance walkthrough

1. Open catalogue: 4 language profiles, 23 capabilities, 3 corpora. Initial cases are shown ten per page. No fixed/mock metric results.
2. Open MicroLab, edit a case in details, verify expected revision changes and history shows both versions. Add a new corpus/case, choose a language profile, target capability and annotation status. Set provenance, source text and count; use `reviewed` only after review.
3. Publish a corpus revision; select that revision and partition; launch assessment. Inspect accepted persistent run. Run page refreshes via WS while outstanding work remains. Inspect per-case observed count and reference comparison. `matched` is not an NLP score.
4. Leave or disconnect, then reopen catalogue/run. Run continues independently. Inspect historical run against original case revision after editing source. Cancel a run with outstanding jobs; completed observations stay intact. Cancellation may not visibly exercise running work with this very fast bootstrap engine; SQL test covers race deterministically.
5. Inspect event history and result pages. Corpus/revision selector is initially capped at 100; expand catalogue pagination before larger-scale research.

## 6. Qualification commands

```sh
runghc ci/qualify_03.hs           # fast pure Tasty/QuickCheck suite
# Stop service; use quiescent isolated DB; PGDATABASE etc set:
runghc ci/qualify_03.hs --sql    # rollback-only lifecycle test
# Start service against dev DB:
runghc ci/qualify_03.hs --live   # live HTTP qualification; retains CI corpus and run
```

The live test deliberately includes one correct and one mismatched count, tests command replay and conflicting revision edit. SQL acceptance tests pin old reference, recover expired leases, reject stale and duplicate settlement, distinguish mismatch from execution failure and fence cancellation. Manual Wapp acceptance is separate. No default test depends on DB or Python. The installer/CI scripts are not an operational application CLI.

## 7. Delivery boundaries

This is the first four workstreams, not a working general NLP laboratory. Full AI Syntax integration, independently reviewed linguistic gold references, normalized token/tree/forest/semantic observation schema, external engine integration, real qualification and venture integration belong to QA-04 onward. The reviewed EasyWordy checkout has a mandatory transport SID; the host's actual launcher integration must be verified. Refresh fallback used; no out-of-band receiver supplied. PostgreSQL lease renewal and isolated workers must precede long/unbounded future engines. See `VERIFICATION.md` for what was and was not run, and `docs/SYN-QA-001.md` for acceptance mapping. The code is a source delivery pending build and live integration; do not treat it as a compiled/tested release.
