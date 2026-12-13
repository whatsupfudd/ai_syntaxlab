# SYN-QA-06 — Technical specification

## Qualification boundary

QA-05 compared canonical derivations against an independent exhaustive CFG oracle for small controlled fixtures. QA-06 extends qualification to the packed representation itself and the selection mechanisms built upon it. It deliberately does not substitute counting for the QA-05 equality test, nor normalise a forest into a single preferred syntax tree. The adapter accepts the existing production `PackedForest` with `LeafPN` and `BranchPN`, indexed `PackedAlt` children and an `AltChoiceMap` of branch IDs to zero-based alternative indexes.

```
source / controlled fixture
  -> tokenizer or explicit synthetic tokens
  -> Earley parse
  -> graph + source invariants
  -> occurrence count (memoised DAG)
  -> consistent choice count (bounded DFS)
  -> strict validation of retained choices
  -> atomic relational capture
  -> bounded read projections / Fuddle SSR
```

## Graph and source qualification

Structural qualification checks root existence, reachability, key/identity agreement, unique alternative identity, nonnegative IDs, missing child references, nonempty alternatives and children, valid head indexes and absence of cycles. The native graph validator is reused for reference/cycle checks, augmented by independent local invariants. No counting occurs before qualification. Source qualification additionally checks nonempty unique source tokens, positive and ordered nonoverlapping spans, leaf equality against pinned input tokens, branch span hull, contiguous child token spans, character order, exact synthetic root coverage, and complete source-token coverage. A root must be `RootCat`, with singleton child alternatives and head index zero.

Alternative IDs remain distinct even when their ordered children and head indexes agree. Their structural redundancy is measured, not silently deduplicated; the existing v1 packed representation does not preserve the full generating rule identity. Graph metrics include total nodes/leaves, alternatives, child links (multiplicity retained), branch nodes with more than one alternative, structural duplicates and nodes with more than one incoming child reference (including references across alternatives).

## Three distinct ambiguity measures

1. **Unfolded occurrence count:** `D(leaf)=1`; `D(branch)=sum_over_alts(product_over_ordered_children D(child))`. Memoised on node ID in a validated acyclic graph. Saturating arithmetic caps intermediate values at 1,000,001. Count is exact below that sentinel, a lower bound at the sentinel. Shared occurrences are independent for this recurrence.
2. **Globally consistent choice-map count:** `AltChoiceMap` assigns exactly one alternative per reached branch node. A repeated visit to a shared node reuses its existing assignment. Only reachable branches contribute; unreachable branches do not create combinatorial factors. DFS expands pending node IDs, tracks already visited IDs and records a map on completion. The traversal counts assignments directly rather than expanding all trees. Each visited DFS state consumes fuel, including terminal states and skipped repeated nodes. Search stops at exhaustion (exact), after discovering `limit+1` with remaining work (count-limit lower bound), or fuel exhaustion (work-limit lower bound). If the search happens to finish exactly at `limit+1`, exhaustion correctly proves an exact count. Samples are the first 16 completed maps in deterministic DFS order, not global best interpretations.
3. **Canonical derivation count:** QA-05 removes generated identities and compares canonical trees by category, token position, ordered children and head position. Two distinct choice maps can yield the same canonical tree. Retain the QA-05 independent oracle for small fixtures; counts alone cannot establish correctness.

Graph-only counterexample: a root references the same ambiguous node twice, with two possible alternatives at that node. The occurrence recurrence yields 4; consistent maps yield 2. This deliberately violates positive-span linguistic child ordering, so the graph-only fixture passes graph qualification but fails source qualification. Do not confuse graph sharing across alternative paths with reuse of the same positive-span node twice in one valid parse.

The production `Syntax.Parse.Forest.rootChoices` and `analysisCountBounded` are compared only on small validated graphs in tests. The native count limit does not provide a traversal-work budget and the old enumerator does not validate all input before recursive traversal. QA-06 avoids those functions for interactive counting and supplies checked bounded adapters instead of breaking the upstream API. This is a qualification finding and candidate for a later upstream interface consolidation, not a claim that the original algorithm's output is wrong on the qualified fixture domain.

## Strict choice qualification

`validateChoice forest choiceMap` verifies graph validity, each reached branch has exactly one legal index, and the key set equals the reached branch set. Missing, negative, out-of-range, lexical-node and unreachable assignments are rejected. No first-alternative fallback. Every retained sample passes this validator before capture. The raw display shows branch identity, selected alternative identity, head-child index and leaf form. It is not `normalizeWithAlts` and does not imply structural-normalisation or semantics qualification. Future normalisation comparisons should use these explicit pinned choices.

## Relational capture

| Table | Role |
|---|---|
| `forest_capture` | Input/mode, adapter reference, status, count policy and measured metrics |
| `forest_node` | Capture-scoped node identity, type, category, source spans, lexical token identity/form and diagnostic strings |
| `forest_alt` | Capture-scoped alternative identity, parent, zero-based index and head-child index |
| `forest_child` | Ordered child identity, composite FK into same capture |
| `forest_sample` | Sample identity within capture and bounded raw-tree display |
| `forest_choice` | Exact sample-to-branch-to-alternative binding |

Root FK is deferred for atomic construction. Foreign keys prevent cross-capture links. `store_forest_capture` receives a transient JSONB bulk parameter via typed Hasql-TH statement; it immediately decomposes it into relational rows and seals the capture in one database transaction. No JSON/JSONB columns. The bulk format avoids thousands of individual statement round trips. The application performs graph and source qualification; DB checks relational references, declared row counts, graph header/status consistency and a basic root/branch/head-reference condition. The DB is not a second complete graph validator. Triggers prevent ordinary mutation/deletion and late insertions after sealing. Direct privileged DDL or bypass of application admission is outside this internal development qualification scope. Existing data is not rewritten. Non-captured outcomes contain no graph or count metrics. Source input text is preserved (canonical symbolic separators for synthetic tokens).

Stable graph topology and selection references are authoritative within a capture. Feature and semantic diagnostics are strings bounded to 4,000 characters, not native-type serialisation; lexical token lemma/POS and typed semantic structures are not fully persisted. The graph can be inspected without reparsing, but full native rehydration and typed semantic/feature persistence remain separate work. Sample display is capped at 16,000 characters. No automatic retention/deletion policy in this increment; plan one before higher volume usage.

## Limits and outcomes

`captured` means graph, source and sample checks passed, not linguistically correct or exact count. Other statuses: `rejected`, `input-limit`, `resource-limit`, `parser-error`, `invalid-forest`, `exception`, `timeout`. Unknown modes and malformed envelope requests return HTTP 400; valid envelopes that fail language/length processing are recorded. `resource-limit` includes parser step limit and post-parse graph capacity; `timeout` is distinct. No recognition judgement from a resource failure. Count-stop is independent of capture status. Limits and time scope are listed in README. Current soft elapsed time includes parsing, graph checks, counts, forced Haskell diagnostic rendering and forcing an initial bulk projection; not DB latency or isolated parser timing. Local package identity is recorded as a descriptive baseline, not build attestation.

## Qualification coverage

`ForestSpec` adds graph-only shared-choice/occurrence separation; strict choice rejection; cycle, missing child, key mismatch, duplicate alt ID, unreachable node rejection; interning and duplicate-alt reuse; Catalan exact and bounded checks; work-limit classification; real English controlled sentence; negative recognition and invalid request separation; bounded QuickCheck Catalan comparison to native counting. Extended stress: nine `a` tokens, expected occurrence count 1,430 and count lower bound 17 at threshold 16, without invoking unbounded production enumeration. SQL test validates storage/read/immutability and non-captured outcomes in a rollback transaction; live tests exercise positive/negative/capped captures, pinned read and history. The team should run the previous QA-05 extended and Workbench suites to protect existing functionality.
