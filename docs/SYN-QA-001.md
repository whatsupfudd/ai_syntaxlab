# SYN-QA-001 v0.2 — QA-00/01/02/03 bootstrap specification

Status: source delivery, pending target-environment execution. Application/package `syntaxlab`, repository `ai_syntaxlab`. The QA-00 architecture is consolidated from the approved v0.2 development plan, including decisions D01–D28. CTO's final scope: internal dev-team tool only; no application authentication, tenancy, RLS, RBAC, user profiles, session persistence or privacy implementation. EasyWordy retains its pre-existing transport mechanism; see SYN-API-001.

## Scope and acceptance map

| Workstream | Implemented files | Target qualification |
|---|---|---|
| QA-00 | This document, SYN-ARC-001, SYN-DB-001, SYN-API-001, SYN-CAP-001, SYN-ML-001, SYN-BASE-001 | Verify architecture and source pin; review 120 seed cases |
| QA-01 | Standard FUDD server hierarchy, Stack, Hasql pool, Servant, Native ABI, Fuddle routes, SQL 001, startup config | Build, install, `/health`, `/ready`, real catalogue through Wapp |
| QA-02 | SQL 002, corpus functions, typed statements, HTTP case and publication commands, Wapp editor/history | Persist revision, inspect reference history, select language, tag capability, pin corpus membership |
| QA-03 | SQL 003, execution statements, worker, bootstrap engine, run views, event cursor, tests | Admission before 202; mismatch separate from infrastructure failure; expiry/reclaim; cancellation; reconnect |

## Decisions in effect

D01 domain-neutral AI Syntax; D02 SyntaxLab research environment; D03 independent repo; D04 LTS 24.65; D05 Tasty/QuickCheck; D06 computational correctness separate from competence; D07 curated/generated/external references; D08 alternatives; D09 canonical comparison; D10 Proposition IR; D11 HBDoc/VIK/Digital Dual material; D12 NLTK/SciPy adapters; D13 fast default tests; D14 Wapp and DB in bootstrap; D15 measured prioritisation. D16 independent server; D17 PostgreSQL scheduling; D18 specialised workers; D19 SilverCtrl notification pattern with refresh fallback; D20 relational linguistic representation; D21 retention profiles; D22 isolated external adapters; D23 operational profiles; D24 deployment independent of lab; D25 language profiles and alignment; D26 en/ar then hi/zh; D27 fast ai_syntax package tests; D28 Haskell CI. Future workstreams implement the decisions whose data model or engine is not yet stable.

The bootstrap deliberately uses a deterministic whitespace-unit counter, not an NLP parser. No claim about tokenisation, grammatical competence, language support or venture extraction follows from success. QA-04 introduces ai_syntax and separate corrections to that package. This keeps the first server build independent of the pending ai_syntax LTS migration and demonstrates the persistence/execution boundary before complex analyses. The operational application track remains: QA-05 lexical/terminology qualification, QA-06 early venture integration.

No CLI assessment utility. `syntaxlabs --config` is only the deployment executable; CI Haskell scripts are automated development tools. No Python sources, generated fixture files or JSON storage. JSON is the HTTP wire format only. No database writes by Native.
