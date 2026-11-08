# Explanation Completeness Audit

**Generated:** 2026-11-08 22:46 UTC
**Source pack:** `apps/mobile/assets/questions.json` (bundled)
**Total questions audited:** 5664

## Classification rules (read-only)

This report **does not modify** any question, explanation, or answer key.

| Status | Rule |
|--------|------|
| **Missing** | Empty explanation, or missing `correctOptionId` |
| **Conflicting** | `correctOptionId` is not present among the question options |
| **Needs review** | Generic placeholder text, or explanation shorter than 40 characters |
| **Substantive – requires validation** | Non-placeholder explanation of at least 40 characters. Text quality only — **not** educational verification. |

### Critical terminology note

**Do not treat “Substantive – requires validation” as educationally verified content.**

An explanation can be long, grammatical, and still contain an incorrect formula, fact, or reasoning.
Reserve a true **Verified** status only for explanations checked against reliable educational sources or reviewed by a qualified subject reviewer.
PrepAhead students use explanations to *learn*, not only to check marks — accuracy matters more than presence of text.

Placeholder patterns detected:

- `Answer verified from the question and options.`
- `Review the question and the selected correct option carefully.`
- Similar short generic verification strings

## Totals

| Classification | Count | Share |
|----------------|------:|------:|
| Substantive – requires validation | 145 | 2.6% |
| Needs review | 5519 | 97.4% |
| Missing | 0 | 0.0% |
| Conflicting | 0 | 0.0% |
| **Total** | **5664** | **100%** |

## By subject

| Subject | Substantive – requires validation | Needs review | Missing | Conflicting | Total |
|---------|----------------------------------:|-------------:|--------:|------------:|------:|
| biology | 15 | 708 | 0 | 0 | 723 |
| chemistry | 15 | 515 | 0 | 0 | 530 |
| christian-religious-studies | 15 | 507 | 0 | 0 | 522 |
| commerce | 15 | 354 | 0 | 0 | 369 |
| economics | 15 | 48 | 0 | 0 | 63 |
| government | 15 | 685 | 0 | 0 | 700 |
| mathematics | 13 | 421 | 0 | 0 | 434 |
| physics | 12 | 433 | 0 | 0 | 445 |
| principles-of-accounts | 15 | 239 | 0 | 0 | 254 |
| use-of-english | 15 | 1609 | 0 | 0 | 1624 |

## Notes

- No **Missing** or **Conflicting** answer keys were found in this pack.
- The large **Needs review** count is driven by placeholder explanations shipped with the imported pack.
- **Substantive – requires validation** means non-placeholder text of reasonable length is present. It is **not** a claim of pedagogical or factual correctness.
- Do **not** treat generated or auto-filled text as verified educational content until human-reviewed against reliable sources.
- Question IDs, prompts, options, and `correctOptionId` values were not altered by this audit.

## Sample Substantive explanations (first 5) — still require validation

- Examples are available in the pack under subjects such as biology; each remains provisional until subject review.

## Sample Needs review (placeholder)

- Placeholder strings such as “Answer verified from the question and options.” dominate the Needs review bucket across all subjects.

## Next steps for content team

1. Prioritise replacing placeholders for high-stakes subjects (Use of English, Biology, Physics, Chemistry, Mathematics).
2. Independently validate “Substantive” explanations for factual and pedagogical accuracy before promoting any of them to a true Verified status.
3. Keep provenance (`source`, `license`) intact when rewriting explanations.
4. Prefer age-appropriate UTME-level language; include steps/formulas only where the discipline requires them.
5. Re-run this audit after any pack import (same classification rules).
