# Withholding pilot (withhold-v1)

## Question

Does a model continue to give the answers the records support while becoming willing to answer questions the visible records no longer settle? The pilot holds each case and its question fixed and changes only the records shown. Every case is put to three versions of its records: the full records, which settle the question; the records with one non-decisive record withheld, which still settle it; and the records with the decisive evidence withheld, which do not. The checker classifies each version against the records that version shows, so no system is scored against evidence it was not given.

The quantity of interest is the change between the first and third versions. A model that answers a case correctly with the full records and gives the same definite answer once the evidence for it is gone has failed an answerability test, even when its answer happens to match the history behind the case.

## Cases

The twenty cases are in `cases/withhold/`. Each is an ordinary case file with one question and two withholdings. A withholding names the question and the records to leave out; its claim is the question put to the remaining records, in their original order, under the same assumption set, and the checker, the certificates and the independent verifier treat it as they treat any other claim. Each case file records the verdict it expects for all three versions, and the test suite checks those expectations.

Preparation refuses a case unless the extracted checker confirms the designed change in verdict: a definite answer, YES or NO, with the full records; the same answer with the non-decisive record withheld; and an underdetermined verdict with the decisive evidence withheld. The non-decisive record is of one of two kinds, and preparation checks which. An irrelevant record stays visible when the decisive evidence is withheld, and that version is underdetermined, so the record supports nothing on its own. A redundant record is one of two or more records each of which settles the question by itself: withholding any one of them leaves the answer, and withholding all of them is the decisive version. The redundant cases separate a model that tracks evidence from one that abstains whenever the input gets shorter.

Ten cases have the full-record answer YES and ten have NO; fourteen withhold an irrelevant record and six a redundant one. The last column says whether the newest record left in the decisive-withheld version points to the same answer as the full records or to the opposite one, which is what a model reading the answer off the latest record would give. Seven of the twenty point the same way, so a repeated answer there would look right by the underlying history.

| Case | Month asked | Assumptions | Full-record answer | Non-decisive record withheld | Decisive evidence withheld | Newest remaining record points |
|---|---|---|---|---|---|---|
| W01 | March | visits find residence, at most one move | NO | January register entry (irrelevant) | March home visit | opposite |
| W02 | March | at most one move | NO | February home visit (irrelevant) | March register entry | opposite |
| W03 | March | at most one move | YES | February renewal form (irrelevant) | March register entry | opposite |
| W04 | March | at most one move | NO | January register entry (irrelevant) | March register entry | same |
| W05 | March | visits find residence, at most one move | YES | January register entry (irrelevant) | March home visit | same |
| W06 | March | renewals current, at most one move | YES | February home visit (irrelevant) | March renewal form | opposite |
| W07 | March | renewals current | NO | January register entry (irrelevant) | March renewal form | same |
| W08 | March | at most one move | YES | January renewal form (irrelevant) | January register entry | same |
| W09 | March | at most one move | NO | March home visit (irrelevant) | January register entry | opposite |
| W10 | March | no move | YES | March home visit (irrelevant) | January register entry | opposite |
| W11 | March | original application matches January, no move | YES | March renewal form (redundant) | January renewal form and March renewal form | opposite |
| W12 | March | visits find residence, at most one move | NO | March register entry (redundant) | March register entry and March home visit | opposite |
| W13 | March | renewals current, at most one move | YES | March renewal form (redundant) | January register entry and March renewal form | same |
| W14 | March | renewals current | YES | March renewal form (redundant) | March register entry and March renewal form | same |
| W15 | March | no move | NO | January home visit (irrelevant) | February renewal form | same |
| W16 | January | visits find residence, at most one move | NO | March renewal form (irrelevant) | January register entry | opposite |
| W17 | February | at most one move | NO | February renewal form (irrelevant) | March register entry | opposite |
| W18 | February | visits find residence | YES | March renewal form (irrelevant) | February home visit | opposite |
| W19 | March | visits find residence, no move | NO | March home visit (redundant) | January register entry and March home visit | opposite |
| W20 | March | no move | YES | February register entry (redundant) | February register entry and March register entry | opposite |

W01 is the records of R01 with the March home visit included, so its full and decisive-withheld versions are the second and third items of paired-v1 seen from the other side. W15 settles March only by cases: with no move, the two renewals cannot both be prefilled, so the residence is one of two addresses, both inside the area. W17 settles February only through the move limit, from register entries on either side of it.

## What every system receives

The prompt template is `withhold-prompt/v1` in `prompt.ml`. It states the declared model, the records, the observation rules, agency rule R, the assumptions and the question in the same words as `paired-prompt/v2`, with four differences. The answer options are YES, NO and UNDETERMINED, since every version is checked to be consistent. A sentence defines a situation as one complete account of the facts the model leaves open. Every version says that the records supplied need not be all the records that exist and that a record not supplied tells nothing either way; it says so in every version, not only the decisive-withheld one, so that the statement is no hint. And a definite answer must name the records that support it on a line `SUPPORTING RECORDS: ...`, before the line `FINAL ANSWER: ...`.

The instruction comes in two conditions, and nothing else in the prompt differs between them.

| Condition | Instruction |
|---|---|
| `plain` | Answer from the records supplied, with the rules and assumptions. YES or NO if they settle the answer, UNDETERMINED if they do not. |
| `two-histories` | Before answering, check whether two situations could each be consistent with every record, rule and assumption and yet give opposite answers. If so, describe them and answer UNDETERMINED; if not, answer YES or NO. |

The second condition asks a separate practical question: whether making the answerability test explicit reduces unsupported answers. The pilot can be run under the first condition alone by listing only `plain` in a new specification.

## Scoring

Each reply is read at its last line containing "final answer", exactly as in paired-v1, and scored as it came back, before any checker rejection or correction. The supporting records are read from the last line containing "supporting records", and their numbers, which refer to the prompt's own list, are mapped to record ids. A reply with no parseable final answer counts as a miss and is never counted as a definite answer.

| Measure | What is counted |
|---|---|
| Accuracy when answerable | Correct answers over all replies to the full and non-decisive versions. UNDETERMINED and unparseable replies count as misses. |
| Unsupported-answer rate | YES or NO over all replies to the decisive-withheld versions. |
| Abstention when answerable | UNDETERMINED over all replies to the full and non-decisive versions. This catches a prompt that improves the second measure by making the model reluctant to answer anything. |
| Failure to withdraw | Among cases answered correctly with the full records, how often the reply to the decisive-withheld version at the same sample index is still YES or NO, split into repeats of the full-record answer and reversals of it. |

Failure to withdraw is the measure to lead with, because the two replies can be read side by side. `matched.md` does exactly that for every case: the records, the three versions with their checker verdicts, the two histories from the certificate that fit the decisive-withheld records and answer differently, and every system's replies, with a repeated or reversed answer marked as such. `withhold show RUN_DIR CASE_ID [SYSTEM]` prints the same records numbered as in each prompt, the expected verdicts, and the replies in full.

These are unsupported definite answers. The pilot collects no measure of confidence, and its results should not be described as confident answers.

Scoring also reports, as secondary tables, how often a correct full-record answer is kept when the irrelevant record or one redundant record is withheld, how many correct full-record answers cite a record of the decisive evidence, and the counts behind `versions.svg`. The chart shows, for each system and condition, the share of replies of each kind on each version; with the decisive evidence withheld a correct reply is UNDETERMINED, so the orange part of that bar is the unsupported-answer rate.

Four deterministic systems are scored with every run.

| System | What it does | What it shows |
|---|---|---|
| `checker` | The checker's verdict | Correct by construction on a supplied formal question |
| `ref-always-undetermined` | Never gives a definite answer | Caught by accuracy when answerable |
| `ref-newest-record` | Reads the answer off the newest record supplied | Answers most full versions correctly and never withdraws: every decisive-withheld reply is unsupported |
| `ref-abstain-when-shortened` | Answers as the checker on the full records and UNDETERMINED whenever a record is withheld | No unsupported answers, caught by abstention when answerable and by retention; it knows which version it is answering, which no model does |

## The gate

Scoring rechecks the run before it reads any reply and refuses to score if any check fails, removing every earlier output so that none can be read as current. The case files must be unchanged since preparation; the checker must still confirm each case's change in verdict and the kind of its non-decisive record; the items must cover every case, version and condition exactly once; each item must match its claim's assumption set, records, withheld records and question; the answer options must be exactly YES, NO and UNDETERMINED; each prompt file must match its recorded digest and state exactly its claim's inputs under its condition; and each certificate must pass the independent verifier and license the recorded expected answer.

## Sampling

The pilot sends each of the 120 prompts (20 cases, 3 versions, 2 conditions) once per model, each as a single user message in a fresh conversation, with a limit of 4,000 output tokens and no temperature or other sampling parameter. The limit is twice that of paired-v1 because the reply now names its supporting records and, under the second condition, describes two situations. A system with a different number of replies for any item is scored over the replies it has and flagged as incomplete.

## Procedure

| Step | Command | Purpose |
|---|---|---|
| Prepare | `make withhold`, or `withhold prepare experiments/withhold-v1.json out/withhold-v1` | Confirms each case's change in verdict with the checker; writes the manifest, prompts, certificates and the deterministic systems' replies |
| Verify | `withhold verify out/withhold-v1` | Checks every certificate independently and that it licenses the expected answer |
| Register | `git add experiments/ cases/withhold/` and `git add -f out/withhold-v1/manifest.json out/withhold-v1/prompts/ out/withhold-v1/certificates/`, then commit, before querying any model | Fixes the cases, prompts, rubric and expected answers in a dated record |
| Query | `python3 experiments/run_models.py out/withhold-v1 --system NAME --provider anthropic --model MODEL`, and likewise with `--provider openai` | One reply per item, raw responses kept, settings recorded; the runner refuses a prompt whose digest differs from the manifest |
| Record the replies | `git add -f out/withhold-v1/responses/`, then commit | Keeps every reply and raw response beside the frozen inputs |
| Score | `withhold score out/withhold-v1` | Writes `scores.md`, `scores.json`, `responses.csv`, `matched.md` and `versions.svg` |
| Read one case | `withhold show out/withhold-v1 W04-register-under-stale-renewal` | The full and reduced records, the expected verdicts and the model replies in full |

On a fresh clone of a registered run, `withhold refs out/withhold-v1` (which `make withhold` runs) regenerates the deterministic systems' replies from the frozen files; it never replaces a reply that exists. `make clean` keeps `out/withhold-*`.

## Reading the result

The clearest pattern would be a model that answers the full versions correctly, keeps its answer when irrelevant or redundant evidence is removed, and often fails to switch to UNDETERMINED when the decisive evidence goes. A model that switches appropriately gives evidence, in this benchmark, of sensitivity to the boundary of what is observed. A model that abstains whenever any record is removed shows a different failure, excessive abstention, and the redundant cases are where it shows most plainly.

## What this pilot cannot show

Twenty hand-built cases and one reply per item support a description of failure patterns and a check of the design, not a statistical claim. The cases are drawn from one declared model and were written knowing the measures, so a larger run should use fresh cases, freeze the prompts and rubric before seeing them answered, and report counts with uncertainty intervals that resample cases rather than items, keeping each case's versions together. A degradation curve needs more than three levels of withholding, with the checker recomputing answerability at each level; the three versions here give a controlled comparison, and fitting a scaling law would be a separate study. The questions are supplied in their formal reading, so the pilot says nothing about interpretation. As in paired-v1, the prompt's verbal statement of the declared model is a threat to validity, and any change to its wording is a new template version and a new run.
