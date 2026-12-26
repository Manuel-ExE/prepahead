# Stage 3.5 Academic Adjudication and Quarantine

## Scope and integrity

This report covers exactly the 16 records in the Stage 3.4 review register. It is an AI-assisted academic adjudication, not human validation. No original question, answer key, student history, app data, or Stage 3.4 register was modified. No full-bank audit was rerun and Stage 4 was not started.

Starting commit: `5f9870a9aad315358346d9a574bff3b1bf982472`  
Branch: `feature/aceutme-inspired-study-tools`

## Proposed answer-key recommendations

| Question | Original key | Proposed key | Assessment | Disposition |
|---|---:|---:|---|---|
| `chemistry_3` | `D` | `C` | Stored key conflicts with a direct stoichiometric calculation. | `quarantine_key_conflict` |
| `chemistry_8` | `D` | `B` | Stored key conflicts with standard electron-configuration reasoning. | `quarantine_key_conflict` |
| `chemistry_17` | `C` | `B` | Stored key conflicts with standard carbon-monoxide toxicology. | `quarantine_key_conflict` |
| `chemistry_23` | `C` | `A` | Stored key is not conventionally worded; A is provisional closest match, not a human-approved correction. | `quarantine_key_conflict` |

The four recommendations are provisional and do not alter the stored keys: Chemistry 3 D→C, Chemistry 8 D→B, Chemistry 17 C→B, and Chemistry 23 C→A provisionally.

## Ambiguous questions

- `use_of_english_1979_79`: quarantined because “take over” is the stronger administrative answer but “look after” remains semantically plausible.
- `physics_1985_49`: quarantined because C is the intended answer, but B is also overbroad in the negative-stem item.

## Malformed or source-dependent questions

The remaining malformed records are quarantined or require a primary scan: `use_of_english_1980_86`, `use_of_english_1980_89`, `use_of_english_1983_48`, `use_of_english_1983_54`, `use_of_english_1983_89`, `mathematics_44`, `mathematics_1983_9`, `physics_1984_47`, `physics_1986_3`, and `physics_1986_7`. The report does not silently repair any source text.

## Disposition totals

- `quarantine_ambiguous`: 2
- `quarantine_key_conflict`: 4
- `quarantine_malformed`: 6
- `requires_primary_source`: 4

## Evidence and uncertainty

- Chemistry 3 is supported by a direct formula-mass calculation from the printed atomic masses.
- Chemistry 8 is supported by standard electron-configuration teaching: filled valence shells explain noble-gas stability.
- Chemistry 17 is supported by CDC carbon-monoxide poisoning guidance and the haemoglobin/oxygen mechanism.
- Chemistry 23 remains medium-confidence because naming conventions and the option’s own missing space make A only a provisional closest match; human syllabus/marking-scheme review is required.
- Physics 1985/49 remains ambiguous because the negative stem allows both the external-field statement and the “only mass number greater than 206” statement to be challenged.

## Pending status and approval gate

All 16 records have `human_review_status: pending_human_review` and `human_decision: null`. These are recommendations only. No record is marked human-validated. Stage 4 must not begin until human adjudication is complete.

## References

1. CDC, “Carbon Monoxide (CO) Poisoning Basics,” https://www.cdc.gov/carbon-monoxide/about/index.html
2. PubChem, “Lithium aluminum hydride,” https://pubchem.ncbi.nlm.nih.gov/compound/Lithium-aluminum-hydride
3. ECHA substance record, “Lithium tetrahydridoaluminate,” https://chem.echa.europa.eu/100.037.146
4. IAEA, “Natural and induced radioactivity in food,” https://www-pub.iaea.org/MTCD/Publications/PDF/te_1287_prn.pdf
5. OpenStax, Chemistry 2e, electronic structure and periodic trends, https://openstax.org/books/chemistry-2e/pages/6-4-electronic-structure-of-atoms
