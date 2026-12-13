# SYN-BASE-001 — Reference source baseline and issue register

Reviewed ai_syntax `caff6d3ab12ee9c81884b522ebd55e9e6f308439` (2026-09-28; https://github.com/whatsupfudd/ai_syntax). Latest accessible main at review; team announced LTS 24.65 migration but it was not present in accessed commit. Original package `syntax` 0.1.0.0, LTS 22.44. 11 active NLP modules, placeholder test/Spec.hs, separate print-only SmokeTest. No repository modifications, no package correctness claims. QA-04 pins actual migrated revision and adds package dependency/adapter after validating toolchain.

| Ref | Static observation | Follow-up |
|---|---|---|
| QI-001 | Types.hs packed accessors use leaf-only fields | total accessors, property tests |
| QI-002 | Normalize.hs spans/features on branch children use leaf-only selectors | forced tree observations |
| QI-003 | Validate.hs child category uses catLSN | branch/gap tests |
| QI-004 | Normalize negative alternative index via drop | explicit bounds |
| QI-005 | punctuation removal may shift head index | source/head fixture |
| QI-006 | forest reconstruction no cycle guard | forest validation and budgets |
| QI-007 | coordination constructs AndSE without conjunction meaning | and/or minimal pair |
| QI-008 | unbounded semantic reduction | bounded interpreter qualification |
| QI-009 | dependency checks incomplete for connectivity/cycle | independent tree invariants |
| QI-010 | validator category shapes independently encoded | grammar-relative validation |
| QI-011 | tokenizer retains punctuation; default grammar lacks corresponding productions | end-to-end contrast |
| QI-012 | unary collapse changes shapes consumed by semantics | paired pre/post normalization |

All are source-derived potential defects/limitations, not executed reproductions. Other known limits: multiword lexical lookup not Earley scanning, explicit gap/epsilon rejected, first alternative not globally ranked, coordination rewrite no-op, no HBDoc extraction. Preserve baseline before applying fixes. SilverCtrl and AteVenture source references documented in SYN-ARC-001. The initial independent whitespace engine qualifies infrastructure only and avoids claiming current linguistic performance.
