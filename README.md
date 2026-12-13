# SyntaxLab

**The FUDD research, experimentation and qualification environment for natural-language processing and linguistic intelligence.**

SyntaxLab is an independent application for understanding how natural language can be transformed into explicit, inspectable and computationally exploitable representations of information and knowledge. It brings linguistic corpora, symbolic parsing, formal semantics, independent reference annotations, comparative experimentation and operational qualification together in a persistent research environment.

Its primary purpose is to support the development and progressive exploitation of the FUDD [AI Syntax](https://github.com/whatsupfudd/ai_syntax) package. It is also intended to provide a common experimental framework in which symbolic, statistical and hybrid NLP approaches can be compared on the basis of measured capabilities rather than assumptions.

SyntaxLab is an internal development-team application. Its success is measured not by the number of tests it executes, but by the quality of the knowledge it accumulates about NLP engines and the usefulness of the capabilities that can subsequently be introduced into FUDD applications.

| Project | Identification |
| --- | --- |
| Repository | `ai_syntaxlab` |
| Application and Haskell package | `syntaxlab` |
| Server executable | `syntaxlabs` |
| Principal interface | EasyWordy Wapp |
| Current source delivery | 0.1.0.3 — SYN-QA-00 through SYN-QA-03 |
| Development environment | Stack LTS 24.65 / GHC 9.10.3 |
| Persistence | PostgreSQL, Hasql |
| Licence | [BSD-3-Clause](LICENSE) |

> **Current implementation status:** The bootstrap source delivery establishes the application, corpus persistence and assessment execution infrastructure. It has not yet undergone target-environment build and live integration qualification. Its initial engine is a whitespace-unit counter, not AI Syntax. Real NLP integration begins with SYN-QA-04. No linguistic accuracy or multilingual competence is claimed for this release. See [VERIFICATION.md](VERIFICATION.md).

## Contents

- [Purpose and positioning](#1-purpose-and-positioning)
- [Research methodology](#2-research-methodology)
- [Linguistic processing and assessment](#3-linguistic-processing-and-assessment)
- [Corpora and linguistic reference knowledge](#4-corpora-and-linguistic-reference-knowledge)
- [Progressive exploitation in FUDD applications](#5-progressive-exploitation-in-fudd-applications)
- [Multilingual research](#6-multilingual-research)
- [The SyntaxLab Wapp](#7-the-syntaxlab-wapp)
- [System architecture](#8-system-architecture)
- [Persistent assessment execution](#9-persistent-assessment-execution)
- [Relational persistence](#10-relational-persistence)
- [HTTP service](#11-http-service)
- [Implementation status and roadmap](#12-implementation-status-and-roadmap)
- [Repository organisation](#13-repository-organisation)
- [Getting started](#14-getting-started)
- [Qualification and development workflow](#15-qualification-and-development-workflow)
- [Technical documentation](#16-technical-documentation)

## 1. Purpose and positioning

### From natural language to usable knowledge

A substantial proportion of the information that people and AI systems manipulate is expressed in natural language: descriptions, conversations, requirements, explanations, observations, business plans and learning material. Much of that information contains relationships and distinctions that are not explicitly represented in the text-bearing structures of documents or applications.

Consider these statements:

| Natural-language expression | Information that should be preserved |
| --- | --- |
| The venture targets independent retailers. | An assertion concerning a target market. |
| The venture intends to target independent retailers. | An intention rather than an established activity. |
| The venture must target independent retailers. | A requirement or obligation. |
| The venture does not target independent retailers. | A negated proposition. |
| Alice believes that the venture targets independent retailers. | An attributed belief, not necessarily an established fact. |

Although these expressions share much of their vocabulary, they convey substantially different meanings. A system that reduces them all to the same subject–predicate–object triple discards information essential to subsequent reasoning.

The long-term objective of AI Syntax is to make these distinctions computationally accessible through linguistic analysis. SyntaxLab provides the environment in which the correctness, coverage, efficiency and usefulness of that analysis can be established.

```mermaid
flowchart TD
    A[Source information: text, documents, interactions] --> B[Linguistic processing]
    B --> C[Tokens, lexical hypotheses, syntax and dependencies]
    C --> D[Formal semantic interpretations]
    D --> E[Candidate structured knowledge]
    E --> F[Domain intelligence and application workflows]
    R[SyntaxLab: corpora, independent references, experiments and qualification] -. assesses .-> B
    R -. assesses .-> C
    R -. assesses .-> D
    R -. assesses .-> E
```

*Conceptual target architecture; the bootstrap does not yet implement the NLP and knowledge-extraction stages shown above.*

### Relationship with AI Syntax

AI Syntax is a reusable, domain-neutral Haskell NLP package. Its existing source includes tokenisation, lexical hypotheses, grammatical rules, feature unification, Earley parsing, packed parse forests, tree normalisation, validation, dependency derivation and compositional semantic interpretation.

SyntaxLab is not an alternative implementation of AI Syntax. The two projects have complementary responsibilities:

| AI Syntax (`ai_syntax`, package `syntax`) | SyntaxLab (`ai_syntaxlab`) |
| --- | --- |
| Linguistic processing algorithms and types | Research and qualification of those algorithms |
| Lexical and grammatical resources | Persistent corpora and reference annotations |
| Parsing and semantic interpretation | Execution, observation, comparison and measurement |
| Fast package-level correctness tests | Extended linguistic and application-oriented assessments |
| Reusable library functionality | Wapp, server, database and experimentation environment |

The dependency direction is from SyntaxLab to AI Syntax, never the reverse. The first bootstrap intentionally does not yet link the `syntax` package, allowing infrastructure qualification to proceed independently of AI Syntax's announced Stack migration.

SyntaxLab is also not the authoritative owner of venture graphs, educational competence records or HBDoc documents. It investigates linguistic representations and produces candidates and qualification evidence that other applications can exploit through their own domain models.

## 2. Research methodology

### Software correctness versus linguistic competence

SyntaxLab distinguishes two questions that are often conflated:

- **Software correctness:** Does an algorithm or representation behave according to its specification? For example, does feature unification reject incompatible bindings, or does forest reconstruction preserve the selected alternatives?
- **Linguistic competence:** Can the system produce an appropriate analysis for a particular natural-language construction? For example, does it identify the scope of negation, or retain two valid readings of an ambiguous expression?

A parser may correctly reject an unsupported construction while having no linguistic competence in that construction. Conversely, it may return a structurally valid analysis that conveys the wrong meaning.

These outcomes must be measured separately. The same distinction applies to execution: a successfully completed experiment may discover many linguistic failures.

### Qualification dimensions

The programme assesses six complementary dimensions rather than relying on one aggregate NLP score.

| Dimension | Principal research question |
| --- | --- |
| Computational correctness | Are algorithms, types, invariants and failure behaviour correct? |
| Lexical competence | Are source boundaries, tokens, morphological features and lexical hypotheses appropriate? |
| Syntactic competence | Are grammatical structures, dependencies and competing analyses preserved? |
| Semantic competence | Are predicates, roles, quantification, polarity and scope represented correctly? |
| Knowledge-processing usefulness | Can useful structured information be recovered for downstream activities? |
| Computational efficiency | What latency, memory and computational resources are needed? |

### Independent evidence

Reference material must not merely reproduce the outputs of the system under assessment. Three distinct forms of evidence are used in the development plan:

| Reference type | Purpose |
| --- | --- |
| Independently annotated linguistic reference | Evaluate the linguistic correctness of observed analyses. |
| Independent computational oracle | Evaluate algorithms against a separately implemented reference over a defined subset. |
| Approved regression snapshot | Detect changes from previously established implementation behaviour. |

A regression snapshot is not automatically a linguistic gold standard. Likewise, externally generated analyses are candidates for comparison, not necessarily authoritative interpretations.

The qualification approach combines example-based and property-based tests, differential algorithm testing, controlled minimal pairs, metamorphic relationships, independently annotated corpora, held-out evaluation and comparative resource measurements. The detailed assessment facilities are introduced in subsequent workstreams; the bootstrap establishes their persistent execution foundation.

## 3. Linguistic processing and assessment

### The AI Syntax pipeline

The research programme follows the principal stages of the existing `ai_syntax` implementation. Each stage should be observable and independently assessable, so that downstream errors can be traced to their origin.

```mermaid
flowchart TD
    T[Original text] --> K[Tokenisation and morphology]
    K --> L[Lexical hypotheses]
    L --> P[Earley parser]
    G[Grammar and feature unification] --> P
    P --> F[Packed parse forest]
    F --> N[Selected and normalised syntax tree]
    N --> V[Structural validation]
    V --> D[Dependency relations]
    V --> S[Compositional semantics]
    D --> I[Proposition IR]
    S --> I
```

*Intended assessment pipeline; Proposition IR and the SyntaxLab adapters are future implementation stages.*

The underlying package is already a substantial symbolic NLP foundation. Its effective language coverage and correctness, however, remain to be demonstrated. The reference source review identified possible defects involving partial Haskell record selectors, tree normalisation, validation, alternative selection, coordination semantics and resource bounds, alongside known limits in vocabulary, grammar coverage, multiword scanning and parse ranking. These findings are recorded in [SYN-BASE-001](docs/SYN-BASE-001.md) for executable reproduction, not treated as experimentally confirmed defects.

### Ambiguity is useful information

Natural-language analysis does not always produce one unambiguous interpretation. In the sentence “I saw the man with the telescope”, the prepositional phrase may describe the instrument used to see the man, or a characteristic of the man.

A packed parse forest allows alternative analyses to share common structures without prematurely selecting a single interpretation. SyntaxLab will assess both the availability of appropriate analyses and the quality of their selection.

The intended measurements distinguish complete-parse coverage, validated coverage, oracle recall within an explicitly bounded search, default selection accuracy and semantic correctness. This is important for development prioritisation: when the desired analysis is already present in the forest, improving ranking may be more valuable than extending the grammar.

### Formal semantics and Proposition IR

The long-term semantic programme assesses formal expression correctness, compositional interpretation and preservation of meaning. For example, the reference meaning of “Every student runs” may be expressed schematically as:

```text
∀x (student(x) → run(x))
```

Evaluation must recognise equivalent bound-variable names while preserving genuine differences in quantification, scope and polarity.

The planned experimental Proposition IR provides a domain-neutral boundary between linguistic analysis and knowledge processing. Its intended scope includes predicates, arguments, logical operators, modalities, conditions, attribution, temporal and quantitative qualifiers, source correspondence and unresolved information. It is not yet an implemented bootstrap data type.

The purpose is not to replace the formal semantic representation with flat triples, but to investigate which knowledge-oriented structures can be derived from the underlying linguistic analyses and under what conditions they remain useful.

### Comparing processing approaches

The approved research plan includes independent engine adapters, with NLTK providing an early opportunity for differential CFG and feature-grammar parsing and SciPy providing complementary statistical analysis of paired results and uncertainty. Later experiments will compare deterministic analysis, alternative ranking, external lexical support, LLM interpretation and hybrid approaches.

Python is reserved for the approved NLTK and SciPy adapters; integration, fixture generation, CI and the main application remain Haskell-based. These adapters are not present in the bootstrap release.

## 4. Corpora and linguistic reference knowledge

### Corpus organisation

A corpus is a managed collection of assessment cases, not a file containing an arbitrary list of sentences. Each case has a stable identity, source text, language profile, reference expectations, provenance and associated linguistic capabilities. Case revisions and published corpus revisions make previous experiments reproducible.

The research design distinguishes development, regression and held-out partitions. Generated cases should eventually be partitioned by construction or template family where appropriate, rather than simply distributing nearly identical examples across development and evaluation sets.

### Initial material

The first database installation creates three published corpus collections:

| Corpus | Cases | Purpose |
| --- | ---: | --- |
| MicroLab | 100 | Controlled generated English examples based on a small name/verb template. |
| VentureLab | 12 | Authored feasibility material: four examples for each of the three ventures. |
| MultilingualLab | 8 | Four Arabic, two Hindi and two Chinese examples. |
| **Total** | **120** | Bootstrap development material. |

These are authored or generated whitespace-count references. They are not 120 independently reviewed linguistic gold annotations, and all belong to the development partition. The expected counts are established separately from the bootstrap engine; the cases do not demonstrate the grammatical or semantic correctness of AI Syntax.

Subsequent corpus families include GrammarLab, AmbiguityLab, SemanticsLab, RobustnessLab, KnowledgeLab and DocumentLab. Independently annotated external resources, such as Universal Dependencies treebanks and compositional generalisation benchmarks, are planned for comparative evaluation.

### Capability catalogue

The bootstrap registers 22 linguistic capability families (`LC-01`–`LC-22`) and the infrastructure-only capability `BOOT-01`.

| Family | Phenomena |
| --- | --- |
| LC-01–04 | Segmentation, tokenisation, morphology, lexical ambiguity |
| LC-05–09 | Basic predication, agreement, nominal structure, modification, verb structure |
| LC-10–14 | Coordination, subordination, relative clauses, questions, gaps and extraction |
| LC-15–19 | Logical operators, quantification, scope, reference, discourse |
| LC-20–22 | Knowledge expressions, quantitative expressions, noncanonical language |

The capability catalogue is independent of the engine implementation. A case can be tagged with a phenomenon even if that phenomenon is not yet supported. Capability maturity is language-specific and ranges from 0 (unavailable or not qualified) through representation and partial support to controlled demonstration, independent qualification and operational demonstration (5).

All initial capability maturity values are zero. A registered capability does not imply that the corresponding linguistic functionality exists or works.

## 5. Progressive exploitation in FUDD applications

The research programme has an immediate application objective. It is not necessary to wait for comprehensive English parsing or semantic interpretation before introducing useful and independently qualified components of AI Syntax into FUDD ventures.

| Application | Initial opportunities | Subsequent opportunities |
| --- | --- | --- |
| VenturePilot | Document segmentation, indexing and business terminology | Candidate propositions, intentions, requirements, conditions and venture knowledge enrichment |
| SkillBridge | Skill and technology terminology | Claimed activities, experience, proficiency qualifiers and evidence attribution |
| AteVenture | Mission segmentation and terminology | Actions, quantities, opportunity descriptions and participant-generated evidence |

The first operational priorities are source-preserving tokenisation, lexical enrichment, domain terminology and controlled grammatical structures. More sophisticated interpretation of negation, modality, quantities, attribution and conditions follows qualification of those mechanisms.

The proposed operational releases identify a tested combination of engine, grammar, lexicon, language profile, configuration and capability scope, rather than merely a software version:

| Planned profile | Capability |
| --- | --- |
| OP-01 | Lexical enrichment and source alignment |
| OP-02 | Domain terminology and multiword candidates |
| OP-03 | Basic linguistic structure |
| OP-04 | Proposition candidates |
| OP-05 | Meaning qualifiers |
| OP-06 | Assisted symbolic/statistical/LLM interpretation |
| OP-07 | Language-specific operational profiles |

These are roadmap identifiers, not released capabilities. The first venture integration is planned for QA-06, following QA-04 and QA-05.

SyntaxLab should qualify and experiment with these capabilities, but established venture operations need not depend on the research server permanently. A mature capability can be incorporated through the reusable AI Syntax package or an appropriate operational service. The intended feedback loop is from real application needs to research cases, measured gaps, targeted improvements, qualification and deployment.

This approach also supports HBDoc, VIK and Digital Dual research. An extracted proposition is a candidate interpretation of source information, not automatically an established domain fact or verified human competence record.

## 6. Multilingual research

The linguistic architecture is intended to expand beyond English. The bootstrap registers four language profiles and stores original Unicode text without destructive normalisation.

| Internal profile | Language / script | Bootstrap status |
| --- | --- | --- |
| `en` | English / Latin | Experimental |
| `ar-MSA` | Modern Standard Arabic / Arabic | Planned |
| `hi` | Hindi / Devanagari | Planned |
| `zh-Hans` | Mandarin Chinese / Simplified Chinese script | Planned |

`ar-MSA` is an internal profile identifier, not a formal BCP 47 language tag. The initial Wapp UI is English; storing Arabic text and displaying it with automatic direction does not establish Arabic NLP support or UI localisation.

Multilingual expansion requires more than additional lexicons. Arabic introduces attached clitics, root-and-pattern morphology, rich agreement, nominal and verbal clauses, bidirectional text and unvocalised lexical ambiguity. Hindi requires different word-order, morphology and postpositional treatment. Chinese introduces segmentation ambiguity and classifier constructions.

The planned architecture therefore separates language-specific segmentation, morphology, lexical resources, grammatical productions and composition hooks from reusable symbolic algorithms. The semantic research should identify shared propositional structures while retaining language-specific distinctions and source alignment.

Modern Standard Arabic is the first substantial expansion target, followed by Hindi and Chinese feasibility work. Arabic dialects and mixed-language content require separate qualification. The approved roadmap also investigates lexical lattices and cross-linguistic evaluation. Unicode code-point spans and explicit conversions to browser and external-engine coordinates are planned with real NLP observations, rather than prematurely implemented in the bootstrap schema.

See [SYN-ML-001](docs/SYN-ML-001.md) for the multilingual design boundary.

## 7. The SyntaxLab Wapp

The Wapp is the principal and only human-facing application interface. Researchers should be able to move from individual sentence investigation to corpus curation, experiment execution and results analysis without changing tools.

The bootstrap implements the following interface scope:

| Area | Available source functionality |
| --- | --- |
| Catalogue | Language profiles, linguistic capabilities, corpora and recent runs |
| Corpus curation | Create a corpus, browse cases, create and revise a case, select language, capability, partition and reference status |
| Reference history | Inspect previous case and annotation revisions and provenance |
| Publication | Create an immutable corpus revision for assessment |
| Assessment execution | Choose a published revision and partition, submit a durable run |
| Monitoring | View progress, cancel outstanding work and reopen a persisted run |
| Results | Inspect observed whitespace counts, reference matches and execution outcomes |
| Events | Browse persistent execution history |

The next major Wapp feature is the Linguistic Workbench (QA-04 onward). Its planned views expose source spans, lexical hypotheses, grammatical structures, packed alternatives, dependencies, semantic expressions and reference comparisons as their adapters and storage models become available.

The Wapp follows the FUDD SSR model: Native obtains typed service projections and Fuddle constructs display-ready HTML. Browser JavaScript is limited to lightweight interaction and the host transport. It does not fetch or compute corpus assessments directly. Future graph and tree visualisations should similarly favour server-side layout and progressive detail over sending complete abstract linguistic graphs to the browser.

## 8. System architecture

SyntaxLab is deployed as an independent Haskell HTTP server, rather than embedding its execution machinery in the Native layer of EasyWordy. This decouples long-running experiments and their resource consumption from interactive Wapp requests and allows other internal FUDD applications to use the same service boundary.

```mermaid
flowchart TB
    B[Browser] <-->|HTMX WebSocket| EW
    subgraph EW[EasyWordy / SyntaxLab Wapp]
        F[Fuddle: SSR views and continuations]
        N[Native: service client]
        F <--> N
    end
    N <-->|HTTP JSON commands and projections| API
    subgraph SL[SyntaxLab service]
        API[Servant / WAI / Warp]
        C[Corpus and research operations]
        W[Assessment workers]
        E[Bootstrap engine; future NLP adapters]
        API --> C
        W --> E
    end
    C <-->|Hasql| DB[(PostgreSQL / syntaxlab)]
    API <-->|Hasql| DB
    W <-->|Claim and settle| DB
```

The implementation draws on standard FUDD application patterns from [SilverCtrl](https://github.com/whatsupfudd/ai_silverctrl), and Native/Fuddle integration patterns from [AteVenture](https://github.com/whatsupfudd/agch_ateventure). [EasyWordy](https://github.com/whatsupfudd/easywordy) retains responsibility for browser communication and host session routing. Exact reviewed revisions and modules are recorded in [SYN-ARC-001](docs/SYN-ARC-001.md).

| Component | Technology / responsibility |
| --- | --- |
| Server scaffold | Haskell, Stack, configuration options, bracketed lifetime |
| Service | Servant, WAI, Warp |
| Persistence | Hasql, Hasql-TH, Hasql-Pool, Hasql-Transaction |
| Execution | Linked asynchronous workers, transactional job claims |
| Native | Independent HTTP wire consumer, EasyWordy Native ABI |
| Fuddle | Elm-compatible syntax, HTML SSR, dynamic routes and continuations |
| Tests and delivery | Tasty, QuickCheck, SQL lifecycle checks, Haskell scripts |

SyntaxLab is an internal development tool. It deliberately has no application authentication, tenancy, RBAC, RLS, user profiles or privacy subsystem. Ordinary database connection configuration and the host's existing WebSocket transport binding are still necessary for deployment. Referential integrity, immutable revisions, job ownership and transaction consistency are research-correctness mechanisms, not application access-control mechanisms.

## 9. Persistent assessment execution

### Run lifecycle

Assessments may eventually involve thousands of cases, several engine configurations and computationally expensive alternative analyses. They must not be tied to a single browser request or session.

```mermaid
sequenceDiagram
    participant W as Wapp Native
    participant S as SyntaxLab HTTP service
    participant P as PostgreSQL
    participant E as Assessment worker
    W->>S: Submit corpus revision and partition
    S->>P: Admit run and case jobs transactionally
    P-->>S: Commit
    S-->>W: HTTP 202 and run identity
    E->>P: Claim job with lease
    P-->>E: Pinned case and reference
    Note over E: Execute without holding DB connection
    E->>P: Settle observation, comparison and event
    W->>S: Request progress projection
    S->>P: Query persisted state
    S-->>W: Run status and results
```

The admission command pins a sealed corpus revision and selected partition. A persistent run identity and its queued jobs are committed before returning HTTP 202. Command replay with the same identity and parameters returns the existing run; changed parameters with the same identity produce a conflict.

Workers claim jobs under short database transactions and release the pool connection before computation. Settlement is transactional and fenced by a lease token and expiry. Expired claims can be recovered; a stale or duplicate settlement is rejected. Cancellation preserves completed results while fencing unfinished work. Run status is derived from its jobs rather than maintained as a second independent authoritative status.

The current scheduler uses PostgreSQL, including a short serialised execution-gate transaction and `SKIP LOCKED`. No external message broker or WfOrch dependency is required at this stage. This is a deliberate simplicity and consistency trade-off pending real workload measurements.

| Bootstrap setting | Value |
| --- | --- |
| Workers | 2 by default; configurable up to 16 |
| Per-case execution budget | 5 seconds |
| Job lease | 60 seconds |
| Attempts | Up to 3 |
| Active Wapp monitoring refresh | 2.5 seconds |

Lease renewal and isolated worker processes are required before increasing the budget for substantially longer or potentially unbounded NLP computations. The existing runtime only qualifies the bounded bootstrap engine. Reopening a run after disconnection retrieves persisted state; the current monitoring mechanism is WebSocket refresh, not an out-of-band notification receiver.

### Bootstrap engine

The only current engine release is `bootstrap/1`, implemented in [`SyntaxLab.Execution.Engine`](src/SyntaxLab/Execution/Engine.hs):

```haskell
whitespaceCount :: Text -> Int32
whitespaceCount = fromIntegral . length . T.words
```

It provides a small deterministic computation for testing the complete admission, execution, comparison and persistence path independently of AI Syntax. A reference-count mismatch is a completed assessment with an incorrect comparison, not an infrastructure failure. A timeout, exception or exhausted claim is classified separately.

For unsegmented Chinese text, this counter may report a single whitespace unit. It is not a Chinese word segmenter, a linguistic tokenizer or a measurement of NLP competence.

## 10. Relational persistence

The dedicated PostgreSQL schema is `syntaxlab`. Stable structured content is represented relationally, with typed Hasql statements and explicit transactions. JSON is used for the HTTP wire format and query projections, not as the database storage model. The bootstrap schema contains no JSON/JSONB columns.

The initial 23 tables are installed through three ordered migrations:

| Migration | Principal responsibilities |
| --- | --- |
| [`001_syntaxlab_core.sql`](Support/001_syntaxlab_core.sql) | Schema release, languages, profiles, capabilities, engine releases, application profiles |
| [`002_syntaxlab_corpus.sql`](Support/002_syntaxlab_corpus.sql) | Corpora, cases, immutable revisions, annotations, memberships, partitions, publication and initial cases |
| [`003_syntaxlab_execution.sql`](Support/003_syntaxlab_execution.sql) | Runs, jobs, attempts, observations, assessments, event history, execution transitions and projections |

```mermaid
flowchart LR
    C[Corpus] --> M[Working membership]
    A[Assessment case] --> CR[Case revision]
    CR --> REF[Reference annotation]
    M --> PUB[Published corpus revision]
    PUB --> PM[Pinned member revisions]
    CR --> PM
    REF --> PM
    PUB --> RUN[Assessment run]
    RUN --> JOB[Assessment job]
    PM --> JOB
    JOB --> ATT[Job attempts]
    JOB --> OBS[Stage observation]
    OBS --> SCORE[Case assessment]
    RUN --> EVT[Run events]
```

*Logical relationships; see the SQL migrations for the physical schema and exact constraints.*

Publication seals the corpus membership and pins the relevant case and reference revisions. Editing a case creates a new immutable revision; optimistic revision checking prevents accidentally overwriting a concurrent change. An earlier experiment remains associated with the source and expectations it actually used.

Current observations and annotations are specialised for the bootstrap count engine. The planned relational representations for tokens, lexical hypotheses, packed forests, syntax trees, dependency arcs, semantic expressions and Proposition IR will be introduced with their respective processing workstreams, rather than speculatively installing unused tables now. Observation-retention policies will distinguish summary, standard, research and diagnostic workloads as the data volumes justify them.

See [SYN-DB-001](docs/SYN-DB-001.md) for details of the data model and its evolution.

## 11. HTTP service

The bootstrap provides a compact versioned internal API. Structured query and mutation endpoints currently use POST JSON bodies, including projections; this simplifies the Native transport contract. The paths below describe the implemented API, not the more extensive future API discussed in the development plan.

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/health` | Process health |
| GET | `/ready` | Installed database schema readiness |
| GET | `/v1/catalogue` | Language, capability and corpus catalogue |
| POST | `/v1/dashboard` | Dashboard and paged corpus/run projection |
| POST | `/v1/corpora` | Create corpus |
| POST | `/v1/cases` | Create case or append revision |
| POST | `/v1/publish` | Publish corpus revision |
| POST | `/v1/runs` | Durably admit assessment run (202) |
| POST | `/v1/run` | Retrieve run and result page |
| POST | `/v1/cancel` | Cancel outstanding run work |
| POST | `/v1/events` | Retrieve run events using a cursor |
| POST | `/v1/case-history` | Retrieve immutable case history |

The initial case/run catalogue page size is 10, result/history pages contain up to 20 entries, and event pages up to 100. Corpus and revision selectors are initially capped at 100; larger-scale browsing will require expanded pagination.

Readiness verifies schema release 3, not linguistic competence. Typed request conflicts and service failures remain distinguishable from ordinary successful projections. The [HTTP and Wapp contract](docs/SYN-API-001.md) documents actual payloads, replay behaviour and host integration requirements.

## 12. Implementation status and roadmap

The approved SYN-QA programme advances the research infrastructure and the operational use of AI Syntax in parallel. The following table distinguishes delivered source from planned work.

| Workstream | Scope | Status |
| --- | --- | --- |
| SYN-QA-00 | Architecture consolidation and reference baseline | Source delivered |
| SYN-QA-01 | Server, PostgreSQL and Wapp scaffolding | Source delivered |
| SYN-QA-02 | Corpus, linguistic references and capability persistence | Source delivered |
| SYN-QA-03 | Persistent assessment execution and Wapp monitoring | Source delivered |
| SYN-QA-04 | Core AI Syntax qualification and Linguistic Workbench | Next |
| SYN-QA-05 | Segmentation, lexical processing and terminology intelligence | Planned |
| SYN-QA-06 | First venture application integration | Planned |
| SYN-QA-07 | Grammar, feature unification and independent parser comparison | Planned |
| SYN-QA-08 | Earley execution, packed forests and ambiguity | Planned |
| SYN-QA-09 | Normalisation, structural validation and dependencies | Planned |
| SYN-QA-10 | Formal and compositional semantic qualification | Planned |
| SYN-QA-11 | Proposition IR and domain-oriented knowledge extraction | Planned |
| SYN-QA-12 | Linguistic competence, external corpora and statistical comparison | Planned |
| SYN-QA-13 | Performance, hybrid inference and application qualification | Planned |
| SYN-QA-14 | Arabic linguistic foundation | Planned |
| SYN-QA-15 | Arabic semantics and cross-linguistic proposition qualification | Planned |
| SYN-QA-16 | Hindi and Chinese feasibility and architecture expansion | Planned |
| SYN-QA-17 | Operational consolidation and subsequent research programme | Planned |

The immediate milestone is live qualification of the server, database and Wapp. The next operational milestone is a useful lexical capability exercised in VenturePilot, SkillBridge and AteVenture, without requiring completion of the entire symbolic or multilingual programme.

“Source delivered” does not mean compiled, deployed or accepted. The bootstrap acceptance commands must be executed in the team's environment. The 120 seed cases also require independent review where they are to serve as linguistic references.

## 13. Repository organisation

```text
ai_syntaxlab/
├── syntaxlabs/Main.hs           # Server executable
├── src/
│   ├── MainLogic.hs             # Application orchestration
│   ├── Commands.hs
│   ├── Commands/Server.hs       # Server and worker lifetime
│   ├── Options.hs
│   ├── Options/                # Startup and runtime configuration
│   ├── DB/                     # Hasql pool and operations
│   ├── Api/                    # Servant routes, types and handlers
│   └── SyntaxLab/
│       ├── Corpus/              # Typed corpus statements
│       ├── Execution/           # Engine, worker and statements
│       └── Integration/         # Service client
├── Native/                     # EasyWordy Native plugin
│   └── src/
│       ├── SyntaxLab/Integration/
│       └── Wapp/Apps/SyntaxLab/
├── Wapp/                       # Fuddle SSR application
│   ├── wapp/                   # BuildPage, DynRoutes, views and actions
│   └── resources/              # CSS and lightweight transport JS
├── Support/                    # PostgreSQL migrations and lifecycle tests
├── test/Spec.hs                # Tasty and QuickCheck suite
├── ci/                         # Haskell integration and qualification scripts
├── docs/                       # Architecture and qualification specifications
├── examples/syntaxlab.yaml     # Server configuration template
├── syntaxlab.yaml              # EasyWordy Wapp registration
├── project.sh                  # Wapp build convention
├── package.yaml
├── stack.yaml
├── VERIFICATION.md
├── LICENSE
└── README.md
```

The code follows FUDD naming conventions, including the redundancy-to-the-suffix rule for record fields: qualifiers that would repeat the enclosing type are placed at the end (for example, `uidAR` or `expectedRevisionCaR`). Module qualification supplies additional context. SQL uses lowercase snake_case and `_fk` for reference columns. This preserves concise identifiers without losing semantic context.

## 14. Getting started

### 14.1 Prerequisites

- GHC 9.10.3 and Stack (LTS 24.65, `system-ghc: true`).
- PostgreSQL 15 or later recommended, with UTF-8 encoding and `psql` available.
- A dedicated development database and ordinary connection credentials with schema creation rights.
- The team's EasyWordy host, Native plugin build tooling and compatible Haskell ABI.
- The Fuddle SSR toolchain and its Elm 0.19.1-compatible libraries.

No Python or external NLP model is required for this bootstrap. The server can be built independently of the Native plugin and Wapp. Generate `stack.yaml.lock` during the first successful Stack build; the delivered source does not fabricate a lockfile.

### 14.2 Integrate the source

Use the extracted delivery as the initial independent repository tree. If integrating the workstream archive into an existing checkout, use the guarded Haskell integration script from the delivery directory:

```sh
runghc ci/integrate_03.hs /path/to/ai_syntaxlab
```

The script preflights conflicting files before copying and does not commit changes or install database migrations. The following instructions assume execution from the repository root.

### 14.3 Install the PostgreSQL schema

Create the dedicated empty database according to the team's deployment conventions, then configure the standard PostgreSQL connection environment. For example, after provisioning the database:

```sh
export PGDATABASE=syntaxlab
export PGHOST=127.0.0.1
export PGPORT=5432
export PGUSER=syntaxlab
# Set PGPASSWORD or use the team's PostgreSQL connection configuration.

runghc ci/install_03.hs --install-new
```

The installer applies migrations 001–003 sequentially, stops on error and refuses to proceed if the `syntaxlab` schema already exists. It does not drop or reset any database. Migration 002 seeds the three initial corpora and their 120 cases.

If a later migration fails after an earlier migration has committed, inspect the installed schema and diagnose the error before applying the corrected remaining migration or using a new development database. Do not blindly rerun the new-install command.

The expected final schema release is 3.

### 14.4 Build and start the server

```sh
stack build
stack test

cp examples/syntaxlab.yaml syntaxlab.local.yaml
# Adjust PostgreSQL connection information, host, port and worker count.
stack exec -- syntaxlabs --config syntaxlab.local.yaml
```

The supplied example configuration is:

```yaml
serverHost: "127.0.0.1"
serverPort: 8117
workers: 2
pgDbConf:
  host: "127.0.0.1"
  port: 5432
  user: syntaxlab
  passwd: ""
  dbase: syntaxlab
  poolSize: 5
```

The service's database configuration must identify the database installed in the previous step. If EasyWordy and SyntaxLab run on different hosts, configure the appropriate internal listener and Native service URL.

Check that `/health` and `/ready` respond successfully before attempting Wapp integration. For example:

```sh
curl -i http://127.0.0.1:8117/health
curl -i http://127.0.0.1:8117/ready
```

`syntaxlabs --config` is a deployment entry point. There is no interactive assessment CLI; assessment initiation and result inspection are Wapp activities.

### 14.5 Install the Native plugin

Use the installed EasyWordy host's actual package universe, local dependency paths and compiler ABI. Adapt [`Native/stack.yaml`](Native/stack.yaml) to the local checkout, then build and register the plugin using the existing FUDD Native tooling.

The registration entry point is `Wapp.Apps.SyntaxLab.ModulesDef.ew_plugin_init`, with Native library package identifier `syntaxlab.app` and Wapp library registration `syntaxlab`.

Set the service address on the EasyWordy process:

```sh
export SYNTAXLAB_URL=http://127.0.0.1:8117
```

Native communicates exclusively with the SyntaxLab HTTP service. It does not perform direct writes to the SyntaxLab database; the pool argument in the host Native ABI is unused.

### 14.6 Build and register the Wapp

Build `Wapp/wapp/BuildPage.elm` and `Wapp/wapp/DynRoutes.elm` with the normal EasyWordy Fuddle SSR toolchain. The project assumes the host's `Lib/lib` and `Lib/elm-html-string/src` dependency layout; these libraries are not bundled.

The standard Wapp build should produce `app/index.html`, `js/dynRouter.js` and the copied CSS/JS resources. Adapt the root path, UUID and host database placeholders in the root [`syntaxlab.yaml`](syntaxlab.yaml) to the deployment, then register the Wapp using the team's normal process. Keep the registration and launcher identity consistent.

**Host transport requirement:** the reviewed EasyWordy implementation resolves a host-issued SID before accepting a WebSocket connection. The lightweight SyntaxLab connector uses host-injected `data-ew-sid` (preferred) or an existing launcher-provided `?sid=` value, with optional `data-ew-api-base` for a different host. Without a valid host binding, the page reports a transport diagnostic. This is not a SyntaxLab authentication subsystem. Use the existing host launcher/session mechanism or a host-owned internal transport facility. Keep exactly one WebSocket connector on the page.

QA-03 uses the approved refresh fallback through WebSocket form submission and Native HTTP requests. The generic EasyWordy notification receiver has not been established as available in the reviewed deployment; do not assume an out-of-band push channel is active.

### 14.7 First Wapp session

1. Open the catalogue. Verify the four language profiles, 23 capabilities and three initial corpora.
2. Open MicroLab and inspect a case, its source, reference count and provenance. Create a separate test case or revise an existing one, then inspect the revision history.
3. Publish a corpus revision and select it and the desired partition for an assessment.
4. Launch the run. Observe the persistent run identity, progress and per-case comparisons. An incorrect count should not be interpreted as execution failure.
5. Leave the run view or disconnect and reopen the run from the catalogue. The result should remain independent of the original session.
6. Inspect the event history and result pages. Exercise cancellation against outstanding work; the very fast bootstrap engine may complete before manual cancellation, so use the SQL lifecycle test for deterministic race coverage.

This walkthrough is an acceptance procedure, not a report of a previously executed live demonstration.

## 15. Qualification and development workflow

The default test command remains fast and requires no live database, Wapp, Python adapter or large external corpus. Extended qualification is explicit.

```sh
# Fast pure Haskell tests
runghc ci/qualify_03.hs

# Stop the service; point PGDATABASE and connection settings at a quiescent,
# isolated test DB with the bootstrap schema installed.
runghc ci/qualify_03.hs --sql

# Start the server against the development DB; then run live qualification.
runghc ci/qualify_03.hs --live
```

The SQL lifecycle test is rollback-only. It exercises pinned reference expectations, expired claims, rejection of stale and duplicate settlements, mismatch handling and cancellation fencing. The live HTTP qualification creates a separate CI corpus and run, retains them for inspection and checks matching and mismatching counts, command replay and conflicting revisions. Manual Wapp qualification is separate.

The fast suite uses Tasty and QuickCheck. Workstream integration, migration invocation and HTTP qualification are implemented using Haskell scripts; SQL defines the relational schema and its transactional operations. No Python CI scripts are required.

Future qualification should record the exact engine release, grammar and lexicon configuration, corpus revision, reference revision, execution limits, metric definitions and relevant random seeds. This enables reproducible baseline-versus-candidate assessments and directs subsequent development toward observed failures rather than isolated examples.

### Current verification boundary

The bootstrap was statically reviewed for route/export consistency, JavaScript syntax, archive integrity and schema storage conventions. The delivery environment lacked the required Haskell, PostgreSQL and Elm executables. Haskell compilation, database installation, executable tests, live HTTP acceptance and deployed Native/Fuddle rendering have therefore not been demonstrated. Target-environment integration may reveal compatibility corrections. See [VERIFICATION.md](VERIFICATION.md) for the complete record.

## 16. Technical documentation

This README is the main entry point. The specifications below provide the detailed implementation and acceptance contracts.

| Reference | Document |
| --- | --- |
| SYN-QA-001 | [Qualification specification and workstream acceptance](docs/SYN-QA-001.md) |
| SYN-ARC-001 | [Server and Wapp architecture, source references and naming](docs/SYN-ARC-001.md) |
| SYN-DB-001 | [PostgreSQL relational persistence](docs/SYN-DB-001.md) |
| SYN-API-001 | [HTTP, Native and WebSocket service contract](docs/SYN-API-001.md) |
| SYN-CAP-001 | [Linguistic capabilities and initial corpus inventory](docs/SYN-CAP-001.md) |
| SYN-ML-001 | [Multilingual architecture principles](docs/SYN-ML-001.md) |
| SYN-BASE-001 | [AI Syntax source baseline and issue register](docs/SYN-BASE-001.md) |
| Verification | [Bootstrap verification record and limitations](VERIFICATION.md) |

SyntaxLab is intended to establish an empirical understanding of what an NLP engine can do, where it fails, why it fails and which improvements produce the most useful results. The accumulating corpora, formal reference analyses and comparative evidence should become a reusable research asset for FUDD, supporting the incremental development of linguistic intelligence across languages and applications.
