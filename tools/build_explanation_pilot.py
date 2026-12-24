import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / 'apps/mobile/assets/questions.json'
OUT = ROOT / 'content/explanation-pilot/pilot.jsonl'

# Each note is limited to facts supported by the prompt/options and the selected
# answer. The records remain validation-gated because these are AI-assisted drafts.
NOTES = {
    'biology_8': 'Distilled water is more dilute than the cell contents, so water enters the cell by osmosis and the cell becomes more turgid. The other choices describe water leaving the cell or do not state the expected osmotic effect.',
    'biology_1983_5': 'A spider does not possess antennae. Centipedes, crustaceans, millipedes and insects are the antenna-bearing groups listed in the options, so they do not fit the NOT question.',
    'biology_1983_39': 'The ossicles transmit vibrations from the eardrum toward the inner ear. They are not the structures responsible for balance, pressure regulation or oil secretion.',
    'biology_1984_2': 'Protozoa include organisms in which both flagella and cilia occur. The other listed groups are not the group identified by this combination in the question.',
    'biology_1984_12': 'Osmosis is the movement of water across a semi-permeable membrane from the more dilute solution toward the more concentrated solution. Option C states both the substance and the membrane condition required.',
    'biology_1984_15': 'An earthworm has no external exoskeleton. The maggot, mosquito larva, caterpillar and termite are the insect examples in the options.',
    'biology_1985_1': 'Viruses are regarded as non-living in this context because they do not carry out respiration or excretion independently. The other options do not state the defining reason given by the answer key.',
    'biology_1985_4': 'Gymnosperms bear cones. Angiosperms produce flowers and fruits, while the other two groups are not the cone-bearing group named here.',
    'biology_1985_8': 'Grasshoppers show incomplete metamorphosis. Butterflies, mosquitoes and houseflies pass through the complete metamorphosis pattern listed by the other options.',
    'biology_1985_41': 'Symbiosis describes a relationship in which both organisms benefit. Parasitism benefits one organism at the expense of another, while the remaining choices do not express mutual benefit.',
    'biology_1985_43': 'The primary host is man and the secondary host is a snail in the life cycle named in the question. The other pairs reverse or replace these hosts.',
    'biology_1986_2': 'A flagellum is the animal-like feature among the options because it provides locomotion. Paramylum, the pellicle and the pyrenoid are not the animal feature asked for.',
    'biology_1986_3': 'A lichen combines an alga and a fungus and can grow on bare rock. An epiphyte, bryophyte and fern do not describe that partnership.',
    'biology_1986_4': 'The diploid multicellular stage in alternation of generations is the sporophyte. Gametophytes are haploid, and the other terms do not identify this stage.',
    'biology_1986_5': 'Bryophytes are distinguished from flowering plants by lacking vascular tissues. The other choices are not the defining difference asked for.',
    'biology_1986_12': 'The paired fins that form the pectoral and pelvic limbs of a bony fish are the pelvic and pectoral fins. The other pairs include fins that are not both limb fins.',
    'biology_1986_13': 'In a stem, xylem and phloem strands lie on alternate radii. The other arrangements do not describe the stem pattern used to distinguish it from the root.',
    'biology_1986_14': 'The oxygen released during photosynthesis comes from water. Carbon dioxide supplies carbon for sugar formation, while chlorophyll captures light energy.',
    'biology_1986_16': 'The main organic substances listed for the human body are fats, carbohydrates and proteins. Salts are inorganic, so options built around salts do not answer the question.',
    'biology_1986_17': 'Iron is essential for haemoglobin formation. Sodium, potassium and calcium have other roles but are not the element identified in this question.',
    'biology_1986_18': 'Severe vitamin C deficiency causes scurvy. Kwashiorkor, beriberi and pellagra are linked to different nutritional deficiencies.',
    'biology_1986_19': 'Fats and oils help insulate the body from cold in addition to supplying calories. The other choices describe functions not selected for this question.',
    'biology_1986_20': 'The sodium hydroxide and copper sulphate test gives a violet-to-purple colour when protein is present. Fats, carbohydrates and reducing sugars require different tests.',
    'biology_1986_22': 'The pulp cavity contains living tissue and blood vessels, showing that a tooth is living. Enamel and cement are hard coverings, while the gum is outside the tooth.',
    'biology_1986_25': 'The bicuspid valve guards the opening between the left auricle and left ventricle. The tricuspid valve is on the right side, and the other names are not the valve requested.',
    'biology_1986_27': 'During inhalation the diaphragm contracts and moves down, so the statement that it is raised is incorrect. The other listed changes describe inhalation.',
    'biology_1986_28': 'Anaerobic breakdown of sugar to alcohol produces ethanol, carbon dioxide and energy. Option D is the equation that contains these products without oxygen as a reactant.',
    'biology_1986_30': 'Deamination takes place in the liver. The other organs listed are not the organ identified for this removal of an amino group.',
    'biology_1986_33': 'Nastic movement is non-directional, so its direction does not depend on the direction of the stimulus. A directional response is a different movement category.',
    'biology_1986_37': 'Gestation is the period of development from the zygote to birth. The other choices begin after birth, stop at foetus formation or occur before the zygote exists.',
    'biology_1987_40': 'A gene expressed only when two copies are present is recessive. A dominant gene can express in the heterozygous condition, while the other terms do not define this inheritance pattern.',
    'biology_1986_41': 'Albinism is an example of a monohybrid inherited characteristic in humans. The other conditions are not the example selected for a single-trait inheritance question.',
    'biology_1986_42': 'A cross of RR;YY with rr;yy produces offspring receiving R and Y from one parent and r and y from the other, so the resulting seeds are round and yellow. The other choices change one or both traits.',
    'biology_1986_43': 'Two carrier parents produce a 1:2:1 genotype ratio: one normal, two carriers and one sickler. Therefore, carriers to sicklers is 2:1.',
    'biology_1986_46': 'Bacteria and fungi break down dead material, so they are decomposers. Producers make food, consumers obtain it from other organisms and scavengers feed on remains.',
    'biology_1986_47': 'Swollen shoot disease of cocoa is caused by a virus. The fungus, bacterium and protozoan choices do not match the keyed cause.',
    'biology_1986_49': 'Mixed grazing is not one of the listed soil-conservation methods. Contour terracing, strip cropping and contour ploughing are the conservation practices in the options.',
    'biology_1986_50': 'Clay has the smallest particles and narrowest spaces, so capillary action raises water highest in the clay sample. Sand has larger spaces, while loam and humus are not the strongest capillary choice here.',
    'biology_1987_1': 'Ribosomes are the cell structures responsible for protein synthesis. The other options name storage, transport or starch-related functions rather than the ribosome function.',
    'biology_1987_2': 'A cell membrane is common to Euglena, a white blood cell and Amoeba. A cell wall, cilia and the other specialised structures listed are not common to all three.',
    'biology_1987_3': 'Thallophyta refers to algae and fungi. The other combinations include groups that are not both classified under that term.',
    'biology_1987_6': 'Hydra is diploblastic because it develops from two germ layers. Amoeba is unicellular, while earthworm and roundworm are not the diploblastic example in the choices.',
    'biology_1987_7': 'The clitellum secretes the cocoon used in earthworm reproduction. It is not the organ for digestion, locomotion or preventing desiccation.',
    'biology_1987_11': 'Water is needed in moss reproduction because the male gametes must swim to the ovum. The other choices do not state the direct reproductive role asked about.',
    'biology_1987_13': 'A chitinous exoskeleton is not a characteristic of snails. Snails have a soft unsegmented body, a muscular foot and bilateral symmetry among the listed features.',
    'biology_1987_14': 'The caterpillar stage causes crop destruction because it is the feeding larval stage of a butterfly. A maggot, nymph and pupa are not the butterfly stage named here.',
    'biology_1987_16': 'The cambium initiates secondary thickening in a dicotyledonous stem by producing secondary tissues. The other listed tissues do not perform this initiating role.',
    'biology_1987_20': 'Sodium bicarbonate supplies carbon dioxide for photosynthesis in the water plant experiment. It is not added to supply mineral salts, kill microorganisms or neutralise acid.',
    'biology_1987_22': 'The oxidative part of respiration takes place in mitochondria. Ribosomes, endoplasmic reticulum and Golgi bodies perform other cell functions.',
    'biology_1987_27': 'Sclerenchyma cells are lignified to strengthen and support the plant. The other options describe transport, food production or protection rather than the supporting role asked for.',
}

QA_UPDATES = {
    'biology_1984_2': {
        'explanation': 'The stored answer key is option D (Nematodes), but the standard biological description of animals with both flagella and cilia points to option C (Protozoa). This record is withheld from student use until a human reviewer resolves the original answer key.',
        'expected_terms': ['flagella', 'cilia', 'protozoa'],
        'forbidden_terms': ['nematodes include organisms'],
        'review_flags': ['questionable_original_answer_key', 'answer_key_conflicts_with_standard_definition'],
    },
    'biology_1984_12': {
        'explanation': 'The stored answer key is option D, but the standard definition of osmosis points to option C: water crosses a semi-permeable membrane from the more dilute solution toward the more concentrated solution. This record is withheld until a human reviewer resolves the original answer key.',
        'expected_terms': ['osmosis', 'semi-permeable membrane', 'option c'],
        'review_flags': ['questionable_original_answer_key', 'answer_key_conflicts_with_standard_definition'],
    },
    'biology_1986_13': {
        'explanation': 'The stored answer key is option C (on alternate radii), but standard stem anatomy normally places the xylem and phloem on the same radii in a conjoint vascular bundle; option A appears to fit that distinction. This record is withheld until a human reviewer resolves the original answer key and wording.',
        'expected_terms': ['stem', 'xylem', 'phloem', 'same radii'],
        'review_flags': ['questionable_original_answer_key', 'answer_key_conflicts_with_standard_definition'],
    },
    'biology_1986_41': {
        'explanation': 'The correct answer is option C: klinostat. A klinostat is used to study plant responses to gravity and light by controlling the direction of the stimulus.',
        'expected_terms': ['klinostat', 'phototropism', 'geotropism'],
        'forbidden_terms': ['albinism', 'monohybrid'],
        'review_flags': ['corrected_association_error'],
    },
    'biology_1986_42': {
        'explanation': 'The correct answer is option B: primary consumers. Animals that feed directly on plants are primary consumers.',
        'expected_terms': ['primary consumers', 'plants'],
        'forbidden_terms': ['rr;yy', 'sickler', 'genotype'],
        'review_flags': ['corrected_association_error'],
    },
    'biology_1986_43': {
        'explanation': 'The correct answer is option A: crops, pest and beneficial insects. These are living parts of an agricultural ecosystem, so they form its biotic component.',
        'expected_terms': ['biotic', 'crops', 'pest', 'beneficial insects'],
        'forbidden_terms': ['carrier', 'sickler', 'genotype'],
        'review_flags': ['corrected_association_error'],
    },
}

questions = {q['id']: q for q in json.loads(PACK.read_text(encoding='utf-8'))}
if len(NOTES) != 50:
    raise SystemExit(f'expected 50 notes, found {len(NOTES)}')
records = []
items = list(NOTES.items())
for batch_start in range(0, len(items), 5):
    batch = []
    for question_id, note in items[batch_start:batch_start + 5]:
        q = questions[question_id]
        record = {
            'question_id': question_id,
            'answer_key': q['correctOptionId'],
            'explanation': f"The correct answer is option {q['correctOptionId']}: " + next(o['text'] for o in q['options'] if o['id'] == q['correctOptionId']) + f" {note}",
            'validation_status': 'needs_human_validation',
            'authoring_method': 'AI-assisted-draft',
            'source_question_sha256': __import__('hashlib').sha256(json.dumps(q, sort_keys=True, ensure_ascii=False).encode()).hexdigest(),
        }
        record.update(QA_UPDATES.get(question_id, {}))
        batch.append(record)
    records.extend(batch)
    # Rewrite the isolated artifact after every five-question batch. The bank
    # is never opened for writing, so an interruption cannot corrupt it.
    OUT.write_text('\n'.join(json.dumps(r, ensure_ascii=False) for r in records) + '\n', encoding='utf-8')
    print(f'saved batch {batch_start // 5 + 1}: {len(records)} records')
print(f'wrote {len(records)} records to {OUT}')
