#!/usr/bin/env python3
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / 'apps/mobile/assets/questions.json'
OUT = ROOT / 'content/explanation-pilot/stage3_2_cross_subject_pilot.jsonl'

SPECS = {
    'use_of_english_1979_79': ('The correct answer is option A: take over. In this sentence, take over means assume control of the school while the principal is away.', ['take over', 'absence'], []),
    'use_of_english_1980_60': ('The correct answer is option D: difficulties often bring good things. The idiom every cloud has a silver lining says that a difficult situation may contain a positive outcome.', ['silver lining', 'difficult'], []),
    'use_of_english_1980_86': ('The correct answer is option B: not having. The verb admitted is followed here by a gerund phrase, so not having correctly completes the sentence.', ['admitted', 'not having'], []),
    'use_of_english_1980_89': ('The correct answer is option C: a prior engagement. Prior means existing or arranged earlier, so it fits the reason the minister cannot come today.', ['prior engagement', 'earlier'], []),
    'use_of_english_1983_39': ('The correct answer is option B: all the furniture and equipment required in the new schools. Furniture and equipment are used as uncountable nouns here, so they do not take the plural forms furnitures and equipments.', ['furniture', 'equipment'], []),
    'use_of_english_1983_48': ('The correct answer is option A: defied. To defy a solution is to resist or remain beyond its control, which fits the statement about the economic problems.', ['defied', 'solution'], []),
    'use_of_english_1983_54': ('The correct answer is option D: accommodation. Accommodation is the correctly spelled noun for lodging or housing.', ['accommodation', 'spelling'], []),
    'use_of_english_1983_57': ('The correct answer is option C: waiting. Do you mind is followed by a gerund, so waiting is the grammatical completion.', ['mind', 'waiting'], []),
    'use_of_english_1983_79': ('The correct answer is option C: returned. The time expression last week refers to a completed past action, so the simple past returned is required.', ['last week', 'returned'], []),
    'use_of_english_1983_89': ('The correct answer is option A: so busy that. The correlative structure so + adjective + that expresses the degree of his busyness and its consequence: he had no time to eat.', ['so busy that', 'consequence'], []),
    'mathematics_44': ('The correct answer is option C: –cos x + 2x + k. Integrating sin x gives –cos x, integrating 2 gives 2x, and k is the constant of integration.', ['integral', 'sin x', '2x'], []),
    'mathematics_49': ('The correct answer is option B: 200. Choose 2 women from 5 in 10 ways and 3 men from 6 in 20 ways. The total is 10 × 20 = 200 committees.', ['committee', '200', 'choose'], []),
    'mathematics_1983_9': ('The stored answer key is option B. The displayed source notation is malformed because the exponent is printed as “108”; interpreting the intended standard-form expression as 6.38 × 10⁻⁹ gives A = 6.38 and exponent B = –9. The source notation requires human review.', ['6.38', '10', 'power'], [], ['malformed_source_notation']),
    'mathematics_1983_28': ('The correct answer is option B: 130. After ordering the 16 scores, the middle two scores are both 65, so the median is 65. The most frequent score is also 65, giving 65 + 65 = 130.', ['median', 'modal', '130'], []),
    'mathematics_1985_1': ('The correct answer is option A. The values are 6/7 ≈ 0.8571, 0.865, and 13/15 ≈ 0.8667, so the ascending order is 6/7 < 0.865 < 13/15.', ['ascending', '0.865', '13/15'], []),
    'mathematics_1986_2': ('The correct answer is option C: 222. Replacing 57 with 75 raises the total by 18. The new average total is 4 × 60 = 240, so the original total was 240 – 18 = 222.', ['75', '57', '222'], []),
    'mathematics_1986_3': ('The correct answer is option D: 60. The LCM of 48, 64 and 80 is 960, and their HCF is 16. Dividing gives 960 ÷ 16 = 60.', ['LCM', 'HCF', '60'], []),
    'mathematics_1986_4': ('The correct answer is option D: 7. Since 252 = 2² × 3² × 7, multiplying by 7 gives 2² × 3² × 7², a perfect square.', ['252', 'perfect square', '7'], []),
    'mathematics_1986_6': ('The correct answer is option B: 54. After the first boy takes 1/3, 2/3 remains. The second takes 2/3 of that, leaving 2/9 of the total. If 2/9 is 12, the total is 12 × 9/2 = 54.', ['1/3', '2/3', '54'], []),
    'mathematics_1986_10': ('The correct answer is option B: 25. Bisi’s 2 ratio parts equal 5 pencils, so one part is 2.5. The full ratio has 2 + 3 + 5 = 10 parts, giving 10 × 2.5 = 25 pencils.', ['ratio', 'Bisi', '25'], []),
    'physics_1984_47': ('The correct answer is option B: N 0.13. The total power is 5 × 50 W + 4 × 100 W = 650 W = 0.65 kW. In 10 hours the energy is 6.5 kWh, and at 2 kobo per kWh the cost is 13 kobo, or N 0.13.', ['650', 'kWh', '0.13'], []),
    'physics_1985_49': ('The correct answer is option C. Natural radioactivity is a nuclear phenomenon and changes one element into another, but it is not affected by electric or magnetic fields in the surroundings.', ['radioactivity', 'electric', 'magnetic'], []),
    'physics_1986_3': ('The correct answer is option C: it experiences an upthrust. Water exerts an upward buoyant force on the submerged object, reducing the tension needed to support it and making its apparent weight smaller.', ['submerged', 'upthrust', 'apparent'], []),
    'physics_1986_4': ('The correct answer is option D: Newton. Newton is derived from kilogram, metre and second, while kilogram, metre and kelvin are SI base units.', ['derived unit', 'Newton', 'kilogram'], []),
    'physics_1986_7': ('The correct answer is option D: u²/2g. At the greatest height the final velocity is zero. Using v² = u² – 2gh gives 0 = u² – 2gh, so h = u²/2g.', ['greatest height', 'u²', '2g'], []),
    'chemistry_3': ('The stored answer key is option D (27.6%), but calculating from Ca(NO₃)₂ gives formula mass 40 + 2(14 + 3×16) = 164 and nitrogen mass 2×14 = 28, so the percentage is (28/164)×100 ≈ 17.1%, which is option C. The key and source item require human review.', ['percentage', 'nitrogen', 'calcium trioxonitrate'], [], ['questionable_original_answer_key']),
    'chemistry_8': ('The stored answer key is option D, but the standard explanation is option B: noble gases are relatively stable because their outer shells have duplet or octet configurations. The stored key conflicts with the scientific answer and requires human review.', ['noble gases', 'duplet', 'octet'], [], ['questionable_original_answer_key']),
    'chemistry_17': ('The stored answer key is option C, but the standard explanation is option B: carbon(II) oxide, carbon monoxide, binds strongly to haemoglobin and competes with oxygen for binding sites, reducing oxygen transport. The stored key requires human review.', ['carbon', 'oxygen', 'blood'], [], ['questionable_original_answer_key']),
    'chemistry_19': ('The correct answer is option B: 2.5 cm³. NaOH moles are 0.1 × 0.025 = 0.0025 mol. The reaction needs two moles of NaOH per mole of H₂SO₄, so acid moles are 0.00125. At 0.5 mol dm⁻³, volume is 0.00125/0.5 = 0.0025 dm³ = 2.5 cm³.', ['neutralized', 'H2SO4', '2.5'], []),
    'chemistry_23': ('The correct answer is option C: tetrahydrido lithium aluminate (III). The compound contains the lithium cation and the tetrahydridoaluminate(III) complex, so option C is the keyed IUPAC-style name.', ['IUPAC', 'LiAlH4', 'tetrahydrido'], []),
}

questions = {q['id']: q for q in json.loads(PACK.read_text(encoding='utf-8'))}
if len(SPECS) != 30:
    raise SystemExit(f'expected 30 specifications, found {len(SPECS)}')
records = []
items = list(SPECS.items())
for start in range(0, len(items), 5):
    batch = []
    for question_id, spec in items[start:start + 5]:
        explanation, expected_terms, forbidden_terms, *flags = spec
        q = questions[question_id]
        record = {
            'question_id': question_id,
            'answer_key': q['correctOptionId'],
            'explanation': explanation,
            'validation_status': 'needs_human_validation',
            'authoring_method': 'AI-assisted-draft',
            'source_question_sha256': hashlib.sha256(json.dumps(q, sort_keys=True, ensure_ascii=False).encode()).hexdigest(),
            'expected_terms': expected_terms,
            'forbidden_terms': forbidden_terms,
            'review_flags': flags[0] if flags else [],
            'pilot_stage': '3.2-cross-subject',
        }
        batch.append(record)
    records.extend(batch)
    OUT.write_text('\n'.join(json.dumps(r, ensure_ascii=False) for r in records) + '\n', encoding='utf-8')
    print(f'saved batch {start // 5 + 1}: {len(records)} records')
print(f'wrote {len(records)} records to {OUT}')
