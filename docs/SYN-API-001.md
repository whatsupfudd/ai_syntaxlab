# SYN-API-001 — SyntaxLab HTTP / Native / WebSocket contract v1

Internal JSON wire API, no auth/tenancy. GET `/health`, `/ready`, `/v1/catalogue`; all `/v1` structured query and command paths below use POST JSON bodies (including projections; chosen for simple Native transport, not a REST resource purity requirement). Success code 200 unless indicated; typed errors use `{"ok":false,"code":"..."}`; Servant parser/transport errors can use other formats. Native returns `{"ok":true,"data":...}` or `{"ok":false,"code":"...","detail":...}`; HTTP transport failure is not interpreted as successful data. Native independently decodes response status, and the Fuddle continuation decodes the projected data.

| Path | Request body | Response |
|---|---|---|
| dashboard | corpusId, caseOffset=0, runOffset=0 | dashboard with languages/capabilities/corpora/revisions/cases/runs/totals, commandId UUID |
| corpora | code, label | uid |
| cases | corpusId, code, expectedRevision, profile, text, source, expectedCount, status, provenance, partition, capability=BOOT-01 | uid (new case revision), corpusId |
| publish | corpusId | uid (published revision), corpusId |
| runs | commandId UUID, revisionId, partition (`all` or development/regression/heldout) | 202 + uid after commit; exact replay same uid; changed replay 409 |
| run | runId, offset=0 | run projection + case result page |
| cancel | runId | uid, logical cancellation recorded |
| events | runId, after=0 | ordered page of up to 100 persisted events, last uid is next cursor |
| case-history | caseId, offset=0 | immutable revisions + reference status/provenance and total |

`dashboard` generates a new command ID per response; the run submission form uses this fixed ID on replay until the user refreshes/reloads. A transport failure with uncertain acceptance can be investigated via recent runs; exact API replay is safe if the original ID is retained. Wapp does not automatically resubmit failed mutation. CAS conflict on edit signals reload. `publish` is intentionally a new revision per explicit command, not idempotent; do not blindly retry publication after network failure. `createCorpus` conflict by code; check existing catalogue. HTTP 503 database failures should be inspected in server logs; 400 input and 409 conflict/empty partition, 404 missing run/case. Bootstrap `/ready` checks installed schema release, not complete linguistic competence.

## Wapp transport qualification

Current verified EasyWordy `wsStreamInit` (b6bdb8d) requires existing `sid` to identify the Wapp. The Wapp root has `data-sl-ws-path=/ezwd/stream`. The lightweight connector uses host-injected `data-ew-sid` (preferred) or an already issued SID passed in launcher query; `data-ew-api-base` optional if different origin, otherwise same origin. This is a host transport binding, not SyntaxLab authentication. Do not invent SID or modify EasyWordy's private schema. Deploy using the team's existing intranet launcher/session facility. If the host is changed to support anonymous dev transport, configure its path through MainFrame/host injection. No new security subsystem implemented. Static page without a transport binding displays explicit diagnostic and cannot execute Wapp actions. Native `SYNTAXLAB_URL` is environment-configured on EW host (default local 8117). The host must compile/install the Native plugin and Fuddle SSR runtime per its own package universe. This is the one deployment integration that cannot be guaranteed from the retrieved source alone.

QA-03 implements approved refresh fallback, not an out-of-band notification receiver. Open running view polls once per 2.5s using WebSocket form submission, never browser HTTP. Reopen a run from the dashboard after reconnect. Future generic receiver: service publishes compact run ID + event cursor after DB commit via independent delivery worker, EW resolves association and refreshes run projection through Native. No session-dependent run ownership.
