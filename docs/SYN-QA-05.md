# SYN-QA-05 — Earley algorithm qualification

## Objective and scope

Qualify recognition, completeness and soundness of the packed structural representation independently from the quality of the default English grammar, lexicon, normalisation and semantics. The approved QA04 real-text Workbench is kept separate. The earlier QA05 lexical/terminology plan is superseded for this increment; that work is deferred, not silently delivered under this name.

## Method

`Fixtures` defines a small grammar DSL (`Terminal`, `Nonterminal`, `Production`) and explicit lexical mappings. It translates the DSL into the real `Syntax.Grammar.Rule` and `Syntax.Lexicon` APIs. POS, lemma, shape and unknown fallbacks and token features are disabled. Tokens are synthetic, one character each, with canonical single-space source spans. No production tokenizer output is used as a reference.

`Oracle` recursively enumerates ordered positive-width partitions of each span and expands each production by independently matching its terminals and nonterminals. The fixed grammars have no epsilon rules or unary nonterminal cycles. A path guard prevents recursion on the identical symbol/span. It does not implement arbitrary cyclic grammars and must not be generalised to them without defining the intended cyclic derivation semantics. `Tree` retains lexical vs phrasal identity, token position, category, head-child index and child order. Rule and node allocation identity, weights, semantics and features are not part of the canonical comparison. All distinct canonical structures are compared, not only counts; two derivations that differ only by rule ID intentionally coalesce. The packed expansion is restricted to at most 4096 raw derivations and the input to seven symbols. This cap is not a general complexity guarantee.

`Forest` checks native validation, all nodes reachable, global alternative ID uniqueness, map key vs constructor identity, input token equality, branch span hull, contiguous ordered child spans, full source coverage, synthetic-root shape and head indices (native validation). It then expands the graph without invoking the normaliser or the production forest enumeration functions. The synthetic root is removed before structural comparison. The result cannot conceal a missing tree by an extra tree with the same count. Distinct missing and extra witness structures are returned in diagnostics.

## Fixed fixture catalogue

| Code | Rules (lexical N/V distinguished from nonterminals) | Reference checks |
|---|---|---|
| binary | S -> N V | a b:1; b a, a, a b a, a x, empty:0 |
| left | S -> S N / N | a^n:1 |
| right | S -> N S / N | a^n:1 |
| catalan | S -> S S / N | a^1..7: 1,1,2,5,14,42,132 |
| lexical | S -> N / V | a:2, b:1 |
| unary | S -> NP V NP; NP -> NBar; NBar -> N | a b a:1 |
| late | S -> NP VP; NP -> N / NBar; NBar -> N; VP -> V | a b:2 |
| root-kind | S -> N V, lexical a can also have S category | a:0, a b:1 |

Lexicon: a:N, b:V in all fixtures, with the additional stated mappings. `x` has no lexical entry. The oracle is independent of the production implementation but uses the same explicitly authored fixture specification; it is not a second independently authored English grammar. Catalan closed-form checkpoints qualify oracle counts independently of the algorithm comparison.

## QI-014: start category does not imply phrasal root

The inspected parser seeds start grammar rules, but `selectRootCandidates` selects completed constituents by category and span only. `ConstitKey.kindCK` distinguishes `LexicalCK` and `PhrasalCK`. A lexicon entry in the start category may therefore be accepted without any completed start production. In the controlled root-kind grammar, `a` alone would be accepted as a lexical S despite S -> N V. Add `constituent0.keyCT.kindCK == PhrasalCK` to the exact and prefix comprehensions. This is a source-level finding. No runtime reproduction in the authoring environment. The tests require zero full parse for a, one for a b, and rejection of a a in partial mode. The ordinary binary prefix test checks that a b a yields a b only when partial mode is explicitly enabled. QI-013 (state counter preservation) and QI-002 remain regression coverage in QA04.

## Outcomes and metrics

`matched`: full tree sets agree, including both-empty. `mismatch`: missing or extra canonical trees. `invalid-forest`: structure or expansion cap rejected. `parser-error`: unexpected typed error. `resource-limit`: `StepLimitExceededPE`; `timeout`: two-second soft budget; `exception`: synchronous exception. `NoCompleteParsePE` and `NoLexicalHypothesesPE` are negative recognition only for the closed fixture domain. They are not equivalent to generic parser failures. Missing/extra/observed metrics are absent when there is no valid comparison. Counts are not English competence, likelihood, or accuracy of semantic interpretations. Trace-disabled measurements include oracle evaluation, parser and forced projection, excluding database/HTTP; no pure-parser throughput claim. `items` counts chart items, `nodes` counts materialised packed nodes, `alternatives` counts packed alternatives including synthetic root; `stepLimit` is configured limit, not observed agenda steps. All durations are monotonic elapsed microseconds. The complete forced `Show` is used within the timeout to detect lazy exceptions; budget is soft, not hard isolation. Async shutdown is not classified as a parser failure.

## Persistence and HTTP

Migration 005 adds `stxl.earley_probe`, pins an engine release reference, constrains statuses/count consistency and records canonical symbolic input, fixture, step limit, metrics, diagnostics, elapsed time and timestamp. This records individual completed exploratory probes rather than an asynchronous batch scheduler or full derivation archive. Each request records a new experiment; replay is intentionally a repeat measurement, not idempotent admission. Long-running batch runs will require integration with the persistent worker lifecycle and isolated processes. No JSON storage. A transient/failed database insert means the API returns failure rather than claiming an experiment is recorded. The latest 20 rows are available from history. `schema_release=5` is required.

POST `/v1/earley-probe`: `{ "fixture":"catalan", "input":"a a a a", "stepLimit":200000 }`. HTTP 200 records the outcome (including experimental failure). Invalid fixture, input or step limit returns 400. Returned fields: uid, fixture, input, stepLimit, status, expected, observed, missing, extra, items, nodes, alternatives, detail, elapsedUs, baseline. Expected/observed and count metrics may be null.

POST `/v1/earley-history`: `{ "scope":"recent" }` returns array of up to 20 recorded projections, newest first. No browser access to these endpoints; Native invokes them on behalf of Fuddle. Existing API routes unchanged.

## Acceptance gates

1. Compile with LTS 24.65 and corrected local syntax checkout. Existing QA04 tests remain green.
2. Fast tests pass exact reference checks, separate feature agreement with explicit singular/plural lexicon, typed epsilon/gap rejection, prefix mode, root-kind, cyclic forest rejection, trace and rule-order invariance, step-limit and QuickCheck.
3. Deterministic extended matrix passes all 248 experiments across eight fixtures and all a/b sequences of length 0..4.
4. Migration and SQL assertions pass on the existing schema 4 database. Live endpoint checks persist matched positive/negative and resource-limited observations; invalid symbolic input is rejected. Recent history contains the inserted identity.
5. Wapp independently renders the actual server result and history; no direct browser HTTP, no duplicate target IDs, no additional websocket runtime. Verify reconnect/navigation and existing QA04 workbench.

## Deferred algorithm questions

General feature grammar differential testing, nullable productions, gaps, unary cycles, multiword lexical scanning, derivation identity including semantic actions, agenda performance instrumentation, larger chart/forest stress and external NLTK differential experiments. No changes are made to default English grammar, lexical heuristics, normalization, QA03 assessment-run semantics, or shared scaffolding. Existing design documents should be updated by the team to reflect the reassigned workstream sequence; no automatic renumbering of subsequent workstreams is assumed.
