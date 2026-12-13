# SYN-QA-04 — Core AI Syntax qualification and Linguistic Workbench

## Status and boundary

Source delivery for the integrated `stxl` application, version 0.1.0.4. This increment uses the real `syntax` Haskell package; the QA-03 persistent corpus runner remains the whitespace-count infrastructure reference. This avoids comparing tokenizer counts against references authored for a different algorithm. No new authentication, tenancy, RLS, command-line assessment utility, or browser-to-SyntaxLab API is introduced.

The Workbench is a bounded interactive experiment. Its source text and observations are returned transiently; the engine/configuration registry is relational. Persisted structured token/lexical, forest and semantic observations are separate subsequent workstreams. No linguistic capability is declared qualified by installing this release.

## Pipeline

1. `segmentTextWith`: source intervals.
2. `tokenizeDocEither`: actual document tokenization, original slices, token IDs, POS, lemmas, features.
3. Independent source/representation checks: ordered faithful sentence spans, sentence identity, source containment, sentence-local token offsets and document-global uniqueness.
4. `lexicalizeSentMatches`: actual lexical matches including multiword candidates; candidate count and first 200 displayed. The Earley parser still consumes the single-token lexical hypotheses of its existing implementation.
5. `parseSentResult`: actual default grammar/lexicon, step cap 20,000, no partial roots or trace. The result includes root count, chart columns/items, and packed-node count.
6. `validateForest` then `forestStats`: reachable forest structural validity and ambiguity indicators. It does not enumerate all alternatives.
7. `rebuildFromForest`: first alternative at each visited branch. Raw branch heads remain placeholders.
8. `normalizeTree`: current default normalisation (including unary collapse).
9. `validateTree`: current default structural validation; a typed rejection is retained, not converted to success. Validation is not a claim of correct linguistic meaning.

The statuses are `succeeded`, `rejected`, `unsupported`, `timeout`, `exception`, and `skipped`. Each stage is forced before its success is recorded, including its wire projection. Dependent stages are skipped with reasons. Asynchronous cancellation is not caught as a normal stage exception. The budget is 500 ms per stage; input is at most 1,000 Unicode code points, and parsing is limited to one nonempty sentence with at most 40 tokens. Multiple sentences can still be segmented and tokenised. These limits are experimental defaults, not performance measurements or hard OS resource isolation. Pure computations can evade in-process timeouts or exhaust memory; external-process isolation remains a follow-up for stress workloads.

`preserve-punctuation` preserves the tokenizer default, `omit-punctuation` is a deliberately separate configuration, not a hidden workaround for the missing punctuation productions (QI-011). Unsupported Arabic, Hindi and Chinese profiles explicitly return `unsupported` then `skipped`; no English processing is applied to them. Dependency/semantic interpretation, exhaustive alternatives, ranking, grammar oracle comparisons and persistent detailed NLP observation storage remain subsequent increments.

## API

`POST /v1/analyse`

```json
{"profile":"en","configuration":"preserve-punctuation","text":"John saw Mary"}
```

HTTP 200 means an observation envelope was produced, not that parsing or linguistic validation succeeded. A bad profile/configuration or empty/oversized input returns 400; missing/mismatched registry or database failure returns 503. The `syntaxlab.workbench/1` response includes `engine`, `release`, `sourceBaseline`, `profile`, `configuration`, `text`, `maxSteps`, `stageBudgetUs`, and an ordered `stages` array. Each stage has `stage`, `status`, `elapsedUs`, `detail`, and `data`. On success the data contains the stage-specific projection; otherwise it is null. `sourceBaseline` is the reviewed upstream reference commit, not a verified build hash for a locally modified checkout. Record the actual upstream Git revision and local diff at integration. No JSON storage columns are introduced.

`POST /v1/run-monitor` takes `{"runId":123}`. It returns `{"run":...}` using the existing `stxl.run_projection` without retrieving the case result page. Unknown run: 404. The existing `/v1/run` continues to return paginated case results.

## Core corrections in ai_syntax

These are independently reviewable edits to three upstream modules; the SyntaxLab adapter does not mask the defects with replacement algorithms.

| Issue | Change | Qualification |
| --- | --- | --- |
| QI-001 | `uidPacked`, `catPacked`, `featsPacked`, `semPacked` dispatch on both packed-node constructors. | Constructor-specific regression tests. |
| QI-002 | `spanSynNode` and `getFeatsNode` replace partial selectors in normalisation. | Nested forest normalisation. |
| QI-003 | Total ID/category/span/feature selectors throughout heterogeneous validation paths, including branch children and non-contiguous-child diagnostics. | Nested tree, leaf child and gap tests. |
| QI-004 | Negative alternative index rejected explicitly. | Negative-index regression. |

Additional `uidSynNode`, `catSynNode`, `spanSynNode` selectors are total over LeafST, GapST and BranchST. Existing constructor-specific record fields are retained and used only where the constructor is known. QI-005/006 and later issues are not claimed resolved. Forest validation precedes reconstruction in this adapter, so invalid/cyclic reachable forests are not expanded here; this does not fix standalone upstream `rebuildFromForest` cycle handling. The default punctuation behaviour is intentionally unchanged. No semantics correction is smuggled into the bootstrap.

## Persistence and configuration

Apply `Support/004_syntaxlab_workbench.sql` once to an existing release-3 database using `psql -X -v ON_ERROR_STOP=1 -f ...`. The migration uses the integrated `stxl` schema, adds a row to `engine_release`, two `workbench_configuration` records and schema release 4. Existing corpus, cases, jobs and observations are retained. The server checks the compiled fixed configuration against the database before executing a Workbench request. The upstream package is a local Stack extra dependency, default `../ai_syntax`; adjust the path to the team's LocalPkgs convention if different. Do not replace the existing Stack lock/cabal source manually: regenerate through Stack/hpack.

The existing example YAML is corrected to match the integrated `Options.ConfFile` parser; launch using `stack exec -- stxl --config examples/syntaxlab.yaml server` after setting actual deployment values. The normal existing application scaffold remains intact.

## Acceptance

After source integration and database migration:

- `runghc ci/qualify_04.hs`: selected Tasty/QuickCheck workstream tests. Use `--all` for the bootstrap regressions too.
- `runghc ci/qualify_04.hs --sql`: read-only registry/migration assertions. Also run existing `ci/qualify_03.hs --sql` against the isolated test database.
- `runghc ci/qualify_04.hs --live`: live analysis HTTP checks including unsupported language, multiple sentences, bad configuration, empty input and missing monitor ID. Run existing `ci/qualify_03.hs --live` to requalify persisted execution.
- Verify the Workbench using the companion Wapp transport document and the actual EasyWordy installation.

The tests use real engine types, direct expected structural invariants and selected authored inputs. They are not independently annotated broad-coverage gold NLP evidence. A failure is a workstream qualification issue, not grounds for weakening the assertion until it passes. No actual GHC/Stack/PostgreSQL/Elm runtime was available during this delivery; these checks have not been executed.
