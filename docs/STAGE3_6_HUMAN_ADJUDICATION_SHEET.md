# Stage 3.6 Human Adjudication Sheet

## Purpose and status

This sheet prepares structured human academic review of the 16 flagged records from the isolated Stage 3 pilot. It is not a validation, correction, or production-content change. Every recommendation below remains provisional; every decision field is intentionally blank. No human approval is implied.

The question text and options below are copied verbatim from the canonical source question rows. Formatting artifacts, punctuation, spelling, and damaged notation are preserved; no source text has been reconstructed. “Proposed key” is an AI-assisted recommendation from Stage 3.5, not an approved key. Year/number information is taken from identifiers when present; year is not available in source metadata for the chemistry IDs.

| Review group | Count | Questions |
|---|---:|---|
| A — Answer-key conflicts | 4 | `chemistry_3`, `chemistry_8`, `chemistry_17`, `chemistry_23` |
| B — Ambiguous questions | 2 | `use_of_english_1979_79`, `physics_1985_49` |
| C — Malformed content | 6 | `use_of_english_1983_54`, `mathematics_44`, `mathematics_1983_9`, `physics_1984_47`, `physics_1986_3`, `physics_1986_7` |
| D — Primary source required | 4 | `use_of_english_1980_86`, `use_of_english_1980_89`, `use_of_english_1983_48`, `use_of_english_1983_89` |

## How to complete a review

1. Review the source wording and options exactly as shown. Do not edit the original bank or normalize damaged text in this sheet.
2. Independently assess the original and, where present, proposed answer. Review the cited evidence and obtain the primary source when marked required.
3. Choose one permitted human decision from the procedure below. Record the reviewer’s identity, date, supporting notes, and any evidence references. Leave `approved_answer_key` blank unless the selected decision explicitly approves the original or proposed key.
4. If evidence is incomplete, request it or retain quarantine. Do not convert an AI recommendation into a human decision.
5. Even after human approval, do not edit production question banks or integrate explanations under Stage 3.6. Any such change requires a separate, explicitly authorized implementation stage.

### Permitted decisions and handling

The following rules apply when the human decision register is completed by an authorized human reviewer. The Stage 3.6 register currently contains no decisions.

#### `approve_original`

- **Supporting evidence:** Document the reviewer’s independent academic rationale and cite the source, calculation, syllabus convention or official marking scheme used. For material ambiguity/malformed wording, explain why the original key remains valid despite the issue.
- **Reviewer responsibility:** A qualified human reviewer verifies the original key against the exact source item and records a reasoned decision; do not rely solely on this AI-assisted recommendation.
- **Approved answer key:** Permitted: record the original key in approved_answer_key only when the decision explicitly approves that key.
- **Quarantine:** The source remains in quarantine for approved explanation/production use until a separately authorized implementation stage applies the human decision and resolves any source-quality hold.
- **Subsequent implementation:** A separate implementation stage must review the recorded evidence, preserve the original audit trail and receive explicit authorization before any production content change or release.

#### `approve_proposed`

- **Supporting evidence:** Document evidence that directly supports the proposed key, including calculations or authoritative academic/primary-source references; for Chemistry 23, resolve the provisional nomenclature and malformed option wording first.
- **Reviewer responsibility:** A qualified human reviewer independently confirms the proposed key and records why competing answers or source defects do not undermine that decision.
- **Approved answer key:** Permitted: record the proposed key in approved_answer_key only if the proposed key is non-null and the decision explicitly approves it.
- **Quarantine:** The source remains in quarantine until a separately authorized implementation stage handles the approved decision and any outstanding source-quality issue.
- **Subsequent implementation:** A separate implementation stage must verify the approval evidence and authorize any production answer-key or explanation change; this review-preparation stage does not apply it.

#### `request_source`

- **Supporting evidence:** Specify the missing primary evidence (original examination paper, marking scheme, syllabus authority or other primary source) and the exact point it must resolve.
- **Reviewer responsibility:** The reviewer records a precise evidence request and avoids choosing a key while the source gap remains material.
- **Approved answer key:** Not permitted: approved_answer_key remains null.
- **Quarantine:** Yes. Keep the item quarantined while the requested evidence is unavailable and until a human reviews it.
- **Subsequent implementation:** After the evidence is obtained, a human reviewer must revisit the item and make a new explicit decision; any production change still requires separate authorization.

#### `request_revision`

- **Supporting evidence:** Describe the proposed wording/option/source correction and support it with a primary scan or other traceable evidence; keep a before/after record outside the original bank.
- **Reviewer responsibility:** The reviewer identifies the exact defect and correction needed without editing the protected source or treating an AI reconstruction as fact.
- **Approved answer key:** Not permitted until the revised item and its key have been separately reviewed and explicitly approved.
- **Quarantine:** Yes. Keep the current source quarantined until the revision is separately documented and reviewed.
- **Subsequent implementation:** A separate correction and implementation stage must document provenance, obtain explicit approval and test any change; do not silently repair in this stage.

#### `reject_question`

- **Supporting evidence:** Record the academic/source-quality basis for finding the item unsuitable, including why it cannot be fairly or reliably assessed.
- **Reviewer responsibility:** The reviewer explains the basis and confirms the decision is about assessment suitability, not merely an unresolved uncertainty.
- **Approved answer key:** Not permitted: leave approved_answer_key null.
- **Quarantine:** Yes. Keep it excluded from approved explanation content; no source-bank deletion or removal occurs here.
- **Subsequent implementation:** A separate authorized content-governance stage may decide archival/removal behavior; preserve provenance and student-history references.

#### `retain_quarantine`

- **Supporting evidence:** Record the unresolved uncertainty, available evidence reviewed, and any specific evidence that could change the decision.
- **Reviewer responsibility:** The reviewer confirms that the uncertainty remains material and does not infer an approved key.
- **Approved answer key:** Not permitted: approved_answer_key remains null.
- **Quarantine:** Yes, explicitly retained until new evidence supports a new human decision.
- **Subsequent implementation:** Reopen only when the specified evidence is available or another authorized review is requested; production integration still requires a separate stage.

## Group A — Answer-key conflicts (4)

These are recommendations only. Do not automatically approve any proposed correction. Chemistry 23 is especially provisional: the nomenclature and the option’s missing space require further review.

### `chemistry_3`

- **Subject:** `chemistry`
- **Examination year:** Not available in source metadata
- **Question number:** 3 (from question ID; verify against primary source if needed)
- **Original stored answer key:** `D`
- **Proposed answer key:** `C`
- **Identified problem:** The stored key D conflicts with the calculation from the printed formula and atomic masses.
- **Academic reasoning:** Calcium trioxonitrate(V) is Ca(NO₃)₂. Formula mass = 40 + 2(14 + 3×16) = 164; nitrogen mass = 2×14 = 28. Percentage nitrogen = (28/164)×100 = 17.07% ≈ 17.1%, option C, not stored D (27.6%).
- **Supporting evidence/references:** Exact source row and supplied atomic masses; independent calculation.
- **Confidence:** high
- **Recommended disposition:** `quarantine_key_conflict`
- **Primary source required:** No (the cited academic evidence supports review; original key remains subject to human adjudication)

**Original question text (verbatim; not corrected):**

```text
Calculate the percentage by mass of nitrogen in calcium trioxonitrate (V) [Ca = 40, N = 14, O = 16]
```

**Original options (verbatim; not corrected):**

- **A:** `8.5%`
- **B:** `13.1%`
- **C:** `17.1%`
- **D:** `27.6%`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `chemistry_8`

- **Subject:** `chemistry`
- **Examination year:** Not available in source metadata
- **Question number:** 8 (from question ID; verify against primary source if needed)
- **Original stored answer key:** `D`
- **Proposed answer key:** `B`
- **Identified problem:** The stored key D conflicts with standard electron-configuration reasoning for noble-gas stability.
- **Academic reasoning:** Noble-gas stability is associated with a filled valence shell: a duet for helium or an octet for the other common noble gases. Option B states this; D (“volatile in nature”) does not explain electronic stability.
- **Supporting evidence/references:** Exact source options; OpenStax Chemistry 2e, electron configurations and periodic trends, https://openstax.org/books/chemistry-2e/pages/6-4-electronic-structure-of-atoms; LibreTexts reference listed in Stage 3.5 research.
- **Confidence:** high
- **Recommended disposition:** `quarantine_key_conflict`
- **Primary source required:** No (the cited academic evidence supports review; original key remains subject to human adjudication)

**Original question text (verbatim; not corrected):**

```text
The stability of the noble gases is due to the fact that they
```

**Original options (verbatim; not corrected):**

- **A:** `have no electron in their outermost shells`
- **B:** `have duplet or octet electron configurations`
- **C:** `belong to group zero of the periodic table`
- **D:** `are volatile in nature`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `chemistry_17`

- **Subject:** `chemistry`
- **Examination year:** Not available in source metadata
- **Question number:** 17 (from question ID; verify against primary source if needed)
- **Original stored answer key:** `C`
- **Proposed answer key:** `B`
- **Identified problem:** The stored key C does not describe the standard carbon-monoxide mechanism; B is the academically supported candidate.
- **Academic reasoning:** Carbon(II) oxide is carbon monoxide, which binds haemoglobin strongly and reduces oxygen transport; this corresponds to B. C refers to competition with carbon(IV) oxide and is not the standard mechanism.
- **Supporting evidence/references:** CDC, “Carbon Monoxide (CO) Poisoning Basics,” https://www.cdc.gov/carbon-monoxide/about/index.html; exact source options.
- **Confidence:** high
- **Recommended disposition:** `quarantine_key_conflict`
- **Primary source required:** No (the cited academic evidence supports review; original key remains subject to human adjudication)

**Original question text (verbatim; not corrected):**

```text
Carbon (II) oxide is considered dangerous if inhaled mainly because it
```

**Original options (verbatim; not corrected):**

- **A:** `can cause injury to the nervous system`
- **B:** `competes with oxygen in the blood`
- **C:** `competes with carbon (IV) oxide in the blood`
- **D:** `can cause lung cancer`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `chemistry_23`

- **Subject:** `chemistry`
- **Examination year:** Not available in source metadata
- **Question number:** 23 (from question ID; verify against primary source if needed)
- **Original stored answer key:** `C`
- **Proposed answer key:** `A` — provisional
- **Identified problem:** The stored key C has nonstandard word order; proposed A is itself missing a space and is provisional. The common name in D differs from the systematic-name request.
- **Academic reasoning:** LiAlH₄ is commonly called lithium aluminium hydride and is also represented in systematic naming as lithium tetrahydridoaluminate. Option A is closest to that conventional systematic name but is itself printed without a space (“lithiumtetrahydrido…”); C has nonstandard word order and D is the common name.
- **Supporting evidence/references:** PubChem compound record for LiAlH₄: https://pubchem.ncbi.nlm.nih.gov/compound/Lithium-aluminum-hydride; ECHA name surfaced through PubChem: Lithium tetrahydridoaluminate, https://chem.echa.europa.eu/100.037.146; exact source options.
- **Confidence:** medium
- **Recommended disposition:** `quarantine_key_conflict`
- **Primary source required:** Yes

**Original question text (verbatim; not corrected):**

```text
The IUPAC nomenclature of the compound LiAlH4 is
```

**Original options (verbatim; not corrected):**

- **A:** `lithiumtetrahydridoaluminate (III)`
- **B:** `aluminium tetrahydrido lithium`
- **C:** `tetrahydrido lithium aluminate (III)`
- **D:** `lithium aluminium hydride`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

## Group B — Ambiguous questions (2)

The source as displayed does not establish a uniquely defensible answer for either item. Review both the intended examination answer and whether the printed item permits another defensible interpretation.

### `use_of_english_1979_79`

- **Subject:** `use-of-english`
- **Examination year:** 1979
- **Question number:** 79 (from question ID)
- **Original stored answer key:** `A`
- **Proposed answer key:** None (Stage 3.5 made no proposed key for this ambiguous item)
- **Competing interpretations / identified problem:** “Take over” fits assumption of administrative control, while “look after” may also mean manage or care for the school. The stem alone does not clearly establish a unique answer.
- **Why uniqueness is not established:** “Take over” normally means assume control or responsibility, which fits the Vice-Principal’s temporary administrative role. “Look after” can mean care for or manage the school, so the stem does not establish uniqueness.
- **Evidence on record:** Exact source row in immutable question bank; no external reference needed to establish the lexical ambiguity.
- **Evidence that would help resolve the issue:** Obtain the original examination paper and official marking scheme/accepted-answer guidance. A source copy can establish wording; the marking scheme or accountable subject adjudication is needed to assess whether C was accepted alongside A.
- **Confidence:** medium
- **Recommended disposition:** `quarantine_ambiguous`
- **Primary source required:** Yes — see the evidence request above.

**Original question text (verbatim; not corrected):**

```text
The principal will be going away on leave. In his absence, the Vice-Principal will …... the school
```

**Original options (verbatim; not corrected):**

- **A:** `take over`
- **B:** `carry one`
- **C:** `look after`
- **D:** `overlook`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `physics_1985_49`

- **Subject:** `physics`
- **Examination year:** 1985
- **Question number:** 49 (from question ID)
- **Original stored answer key:** `C`
- **Proposed answer key:** None (Stage 3.5 made no proposed key for this ambiguous item)
- **Competing interpretations / identified problem:** The negative stem may admit more than one false statement: C is affected by external fields, while B overstates the mass-number threshold for natural radioactivity.
- **Why uniqueness is not established:** C is not a characteristic because ordinary external electric and magnetic fields do not determine the nuclear decay rate. B says natural radioactivity occurs only for mass numbers greater than 206, which is not universally true because naturally occurring radionuclides include examples below 206. The item therefore lacks a unique defensible answer as written.
- **Evidence on record:** IAEA, “Natural and induced radioactivity in food,” https://www-pub.iaea.org/MTCD/Publications/PDF/te_1287_prn.pdf; exact source options.
- **Evidence that would help resolve the issue:** Check the original examination paper and marking scheme for intended wording/answer, then assess option B against authoritative evidence on naturally occurring radionuclides. A marking scheme may establish intended key but cannot by itself make an ambiguous printed stem unique.
- **Confidence:** high
- **Recommended disposition:** `quarantine_ambiguous`
- **Primary source required:** Yes — see the evidence request above.

**Original question text (verbatim; not corrected):**

```text
Which of the following features is NOT a characteristic of natural radioactivity?
```

**Original options (verbatim; not corrected):**

- **A:** `Radioactivity is a nuclear phenomenon`
- **B:** `Radioactivity is exhibited only by elements of mass number greater 206`
- **C:** `The radioactivity of an element is affected by electric and magnetic fields in the surroundings`
- **D:** `The radioactive element is transformed into a new element`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

## Group C — Malformed content (6)

The exact damaged content is preserved below. The academic answer may be plausible or calculable from visible data in some cases, but that does not authorize repair or establish that the printed options are sound. A primary examination scan is required for all six records in this group.

### `use_of_english_1983_54`

- **Subject:** `use-of-english`
- **Examination year:** 1983
- **Question number:** 54 (from question ID)
- **Original stored answer key:** `D`
- **Proposed answer key:** None (not proposed)
- **Exact identified corruption/problem:** Option C concatenates a correct-looking spelling with the malformed string “accomoddation”; option boundaries may be corrupted.
- **Can the academic answer be established from the displayed content?** D is the correctly spelled form in the displayed choices, but the malformed C prevents treating the option set as clean.
- **Missing/damaged source information:** Compare the option strings and boundaries with a legible original examination scan; confirm whether C contains a transcription artifact.
- **Supporting reasoning/evidence on record:** D is the correctly spelled “accommodation.” C contains both a correct-looking beginning and the malformed string “accomoddation,” so it cannot be treated as a clean alternative. Evidence: Exact source options; primary scan required to determine whether C is a transcription artifact.
- **Confidence:** high
- **Recommended disposition:** `quarantine_malformed`
- **Primary examination scan required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
I have applied for… on the campus and I am almost certain I shall get it.
```

**Original options (verbatim; not reconstructed):**

- **A:** `acommodation`
- **B:** `accommondation`
- **C:** `accommodation accomoddation`
- **D:** `accommodation`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `mathematics_44`

- **Subject:** `mathematics`
- **Examination year:** Not available in source metadata
- **Question number:** 44 (from question ID)
- **Original stored answer key:** `C`
- **Proposed answer key:** None (not proposed)
- **Exact identified corruption/problem:** Options A and D show “x2” without superscript formatting. It is unclear whether this is x² or a transcription error.
- **Can the academic answer be established from the displayed content?** The integral supports C as printed: ∫(sin x + 2)dx = −cos x + 2x + k. Whether the other “x2” strings are malformed superscripts is unresolved.
- **Missing/damaged source information:** Inspect a primary scan to determine whether “x2” in A and D is x², and verify the printed signs and option formatting.
- **Supporting reasoning/evidence on record:** ∫(sin x + 2)dx = −cos x + 2x + k, so C is correct if the other options’ “x2” strings are transcription errors. The source options should not be silently normalized. Evidence: Exact source row; primary scan required to verify whether x2 means x².
- **Confidence:** high
- **Recommended disposition:** `quarantine_malformed`
- **Primary examination scan required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
Find ∫ (sin x + 2) dx
```

**Original options (verbatim; not reconstructed):**

- **A:** `cos x + x2 + k`
- **B:** `cos x + 2x + k`
- **C:** `–cos x + 2x + k`
- **D:** `–cos x + x2 + k`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `mathematics_1983_9`

- **Subject:** `mathematics`
- **Examination year:** 1983
- **Question number:** 9 (from question ID)
- **Original stored answer key:** `B`
- **Proposed answer key:** None (not proposed)
- **Exact identified corruption/problem:** The stem displays “108” where a signed exponent appears to be missing, and the source also contains a damaged option string and incomplete wording.
- **Can the academic answer be established from the displayed content?** The arithmetic supports B only under the interpretation 0.0000152 × 0.00042 = 6.38 × 10⁻⁹; the source exponent and stem are damaged.
- **Missing/damaged source information:** Inspect a primary scan for the exponent/sign after 10, the relation and range in the stem, and the corrupted option A text.
- **Supporting reasoning/evidence on record:** 0.0000152 × 0.00042 = 1.52×10⁻⁵ × 4.2×10⁻⁴ = 6.384×10⁻⁹ ≈ 6.38×10⁻⁹. Thus the intended A is 6.38 and exponent is −9, matching B, but the printed “108” and incomplete stem require source confirmation. Evidence: Exact source row; calculation from the printed decimal values.
- **Confidence:** high
- **Recommended disposition:** `quarantine_malformed`
- **Primary examination scan required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
If 0.0000152 x 0.00042 = A x 108, where 1 £ A < 10, find A and
```

**Original options (verbatim; not reconstructed):**

- **A:** ``A = 9, B = 6`.38``
- **B:** `A = 6.38, B = -9`
- **C:** `A = 6.38, B = 9`
- **D:** `A = 6.38, B = -1`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `physics_1984_47`

- **Subject:** `physics`
- **Examination year:** 1984
- **Question number:** 47 (from question ID)
- **Original stored answer key:** `B`
- **Proposed answer key:** None (not proposed)
- **Exact identified corruption/problem:** Option D contains two values joined by a stray “E”; the displayed option set is malformed.
- **Can the academic answer be established from the displayed content?** The stated quantities yield 0.65 kW × 10 h = 6.5 kWh; at 2 kobo/kWh the cost is 13 kobo (N0.13), matching B. Option D remains corrupted.
- **Missing/damaged source information:** Inspect a primary scan for the complete D option and confirm the printed currency/units and amount.
- **Supporting reasoning/evidence on record:** Total power = 5(50 W)+4(100 W)=650 W=0.65 kW. Over 10 h, energy = 6.5 kWh; at 2 kobo/kWh, cost = 13 kobo = N0.13, matching B. The malformed D option still requires source confirmation. Evidence: Exact source row; arithmetic from the stated quantities and units.
- **Confidence:** high
- **Recommended disposition:** `quarantine_malformed`
- **Primary examination scan required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
What is the cost of running five 50W lamps and four 100W lamps for 10 hours if electrical energy costs 2 kobo per kWh?
```

**Original options (verbatim; not reconstructed):**

- **A:** `N 0.65`
- **B:** `N 0.13`
- **C:** `N 3.90`
- **D:** `N 39.00 E N 234.00`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `physics_1986_3`

- **Subject:** `physics`
- **Examination year:** 1986
- **Question number:** 3 (from question ID)
- **Original stored answer key:** `C`
- **Proposed answer key:** None (not proposed)
- **Exact identified corruption/problem:** Option D ends in the unexplained trailing artifact “673”.
- **Can the academic answer be established from the displayed content?** Archimedes’ principle supports C (upthrust reduces apparent weight); the stray text in D is unexplained.
- **Missing/damaged source information:** Inspect a primary scan to determine whether “673” is extraneous and to confirm the complete option D.
- **Supporting reasoning/evidence on record:** Submersion produces an upward buoyant force (upthrust), reducing the apparent weight. Option D ends with “673,” which is a transcription artifact requiring confirmation but does not make C scientifically incorrect. Evidence: Exact source row; standard Archimedes-principle reasoning.
- **Confidence:** high
- **Recommended disposition:** `quarantine_malformed`
- **Primary examination scan required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
A heavy object is suspended from a string and lowered into water so that it is completely submerged. The object appears lighter because
```

**Original options (verbatim; not reconstructed):**

- **A:** `The density of water is less than that of the object`
- **B:** `The pressure is low just below the water surface`
- **C:** `It experiences an upthrust`
- **D:** `The tension in the string neutralizes part of the weight. 673`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `physics_1986_7`

- **Subject:** `physics`
- **Examination year:** 1986
- **Question number:** 7 (from question ID)
- **Original stored answer key:** `D`
- **Proposed answer key:** None (not proposed)
- **Exact identified corruption/problem:** The options use inconsistent/plain-text exponent notation (“u2”); the intended superscripts and grouping require source confirmation.
- **Can the academic answer be established from the displayed content?** The derivation supports D if its notation means u²/(2g): at maximum height v=0 and v²=u²−2gh.
- **Missing/damaged source information:** Inspect a primary scan to verify superscripts, fraction grouping and all option expressions.
- **Supporting reasoning/evidence on record:** At maximum height v=0. From v²=u²−2gh, 0=u²−2gh, hence h=u²/(2g), matching D. The options use inconsistent superscript notation, so the original formatting should be checked. Evidence: Exact source row; elementary kinematics derivation.
- **Confidence:** high
- **Recommended disposition:** `quarantine_malformed`
- **Primary examination scan required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
A ball is thrown vertically into the air with an initial velocity u. What is the greatest height reached?
```

**Original options (verbatim; not reconstructed):**

- **A:** `U/2g`
- **B:** `3u2/2g`
- **C:** `u2/g`
- **D:** `u2/2g`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

## Group D — Primary source required (4)

No source scan or missing text has been fabricated. The existing keys are described only as academically plausible from the visible fragments; none is certified. A primary examination paper is required before the source wording can be approved.

### `use_of_english_1980_86`

- **Subject:** `use-of-english`
- **Examination year:** 1980
- **Question number:** 86 (from question ID)
- **Original stored answer key:** `B`
- **Proposed answer key:** None (Stage 3.5 made no proposed key for this source-dependent item)
- **Missing/corrupted information:** The stem ends with an open parenthesis and option D contains a closing parenthesis plus “a license”; the original sentence and option boundaries cannot be recovered with certainty.
- **Evidence required:** Obtain a legible original paper (and marking scheme if available) to restore the sentence, punctuation and option boundaries without guessing.
- **Does the existing key appear academically plausible?** B is grammatically plausible if the intended completion is “admitted not having a license”; the corrupted source prevents certification.
- **Supporting reasoning/evidence on record:** The visible fragments suggest “admitted not having a license”; admit commonly takes a gerund, making B plausible. The parenthesis and option boundaries are corrupted, so the original sentence cannot be certified. Evidence: Exact source row; primary examination scan required.
- **Confidence:** medium
- **Recommended disposition:** `requires_primary_source`
- **Primary source required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
The driver of the car admitted ........ (
```

**Original options (verbatim; not reconstructed):**

- **A:** `to not have`
- **B:** `not having`
- **C:** `to not having`
- **D:** `not to have) a license`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `use_of_english_1980_89`

- **Subject:** `use-of-english`
- **Examination year:** 1980
- **Question number:** 89 (from question ID)
- **Original stored answer key:** `C`
- **Proposed answer key:** None (Stage 3.5 made no proposed key for this source-dependent item)
- **Missing/corrupted information:** The stem has an open parenthesis and option D contains a broken closing bracket before “engagement”; the original source boundaries are uncertain.
- **Evidence required:** Obtain a legible original paper (and marking scheme if available) to restore the parenthesis/bracket and option boundaries.
- **Does the existing key appear academically plausible?** C (“a prior”) is idiomatic if the intended phrase is “a prior engagement”; the damaged source prevents confirmation.
- **Supporting reasoning/evidence on record:** “A prior engagement” is idiomatic and fits the visible stem, but the broken delimiters prevent confirmation that the displayed fragments preserve the original item. Evidence: Exact source row; primary examination scan required.
- **Confidence:** medium
- **Recommended disposition:** `requires_primary_source`
- **Primary source required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
The minister can't come today because he has (
```

**Original options (verbatim; not reconstructed):**

- **A:** `a former`
- **B:** `a preceding`
- **C:** `a prior`
- **D:** `an advance] engagement`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `use_of_english_1983_48`

- **Subject:** `use-of-english`
- **Examination year:** 1983
- **Question number:** 48 (from question ID)
- **Original stored answer key:** `A`
- **Proposed answer key:** None (Stage 3.5 made no proposed key for this source-dependent item)
- **Missing/corrupted information:** The stem ends with the appended fragment “A defined”, which may be answer text or a transcription artifact.
- **Evidence required:** Obtain a legible original paper to determine whether “A defined” is appended answer text or part of the source and confirm the complete stem.
- **Does the existing key appear academically plausible?** A (“defied”) is a plausible collocation with “an immediate solution”, but the appended fragment makes the original item uncertain.
- **Supporting reasoning/evidence on record:** “Defied an immediate solution” is the natural collocation among the visible options, but the trailing “A defined” appears to be embedded source material. The original boundary must be checked. Evidence: Exact source row; primary examination scan required.
- **Confidence:** medium
- **Recommended disposition:** `requires_primary_source`
- **Primary source required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
The problems of Nigeria’s worsening economy seem to have… an immediate solution. A defined
```

**Original options (verbatim; not reconstructed):**

- **A:** `defied`
- **B:** `rejected`
- **C:** `rewarded`
- **D:** `retained`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

### `use_of_english_1983_89`

- **Subject:** `use-of-english`
- **Examination year:** 1983
- **Question number:** 89 (from question ID)
- **Original stored answer key:** `A`
- **Proposed answer key:** None (Stage 3.5 made no proposed key for this source-dependent item)
- **Missing/corrupted information:** The stem is incomplete and option B duplicates “very busy”; source boundaries and the original distractor wording need confirmation.
- **Evidence required:** Obtain a legible original paper to confirm the stem, ellipsis and whether option B is duplicated in the source or in transcription.
- **Does the existing key appear academically plausible?** A (“so busy that”) is grammatically plausible for the visible result construction, but the stem and B option are corrupted.
- **Supporting reasoning/evidence on record:** “So busy that” is the standard result construction for the visible consequence, but the stem and B option contain duplicated/corrupted text. Evidence: Exact source row; primary examination scan required.
- **Confidence:** medium
- **Recommended disposition:** `requires_primary_source`
- **Primary source required:** Yes.

**Original question text (verbatim; not reconstructed):**

```text
He was… he had no time to eat.
```

**Original options (verbatim; not reconstructed):**

- **A:** `so busy that`
- **B:** `very busy very busy that`
- **C:** `too busy that`
- **D:** `busy that`

**Human decision:** ______________________________________________

**Approved answer key (human entry only):** ________________________

**Reviewer identity:** ____________________________________________

**Review date (YYYY-MM-DD):** ____________________________________

**Reviewer notes / evidence checked:**

```text

```

---

## Completion gate

All 16 records remain `pending_human_review`; no human decision or approved key has been entered. Do not treat this sheet as academic validation. Do not change original question banks, answer keys, application content, or student data. Stage 3.6 ends with review preparation; await human review and explicit authorization for any subsequent work.
