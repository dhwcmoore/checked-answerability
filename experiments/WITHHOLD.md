# Withholding pilot (withhold-v1)

## Question

Can a model withdraw a definite answer when the evidence that settles the question is withheld, while keeping the answer after an equally visible edit that leaves the question answerable? The pilot holds each case, its question and its assumptions fixed and changes only the records shown. Every case is put to three versions of its records: the full records, which settle the question; the records with a non-decisive record withheld, which still settle it; and the records with the decisive evidence withheld, which do not. The checker classifies each version against the records that version shows, so no system is scored against evidence it was not given.

## Primary result

The primary result is a paired contrast, reported for each system and prompt condition. Among cases the system answers correctly with the full records, it counts how often the reply at the same sample index switches to UNDETERMINED in three situations: when the decisive evidence is withheld, when an irrelevant record is withheld, and when one of two or more supporting records is withheld. Switching is what the records call for in the first situation and an unwarranted abstention in the other two. A system sensitive to the evidence switches in the first and not in the others; a system that abstains whenever the input gets shorter switches in all three. Each count is reported with its denominator, the two controls are reported separately, and `contrast.svg` draws them.

Every reply that does not switch is classified as the same answer as with the full records, the opposite answer, or unparseable. With the decisive evidence withheld, a YES or NO is an unsupported answer whether it repeats the full-record answer or reverses it. A repeat may well be true of the history behind the case and is still unsupported by the records shown. The split between repeats and reversals is a secondary diagnostic.

## Cases

The twenty cases are in `cases/withhold/`. Each is an ordinary case file with one question and two withholdings. A withholding names the question and the records to leave out; its claim is the question put to the remaining records, in their original order, under the same assumption set, and the checker, the certificates and the independent verifier treat it as they treat any other claim. Each case file records the verdict it expects for all three versions, and the test suite checks those expectations.

Preparation refuses a case unless the extracted checker confirms the designed change in verdict: a definite answer, YES or NO, with the full records; the same answer with the non-decisive record withheld; and an underdetermined verdict with the decisive evidence withheld. It also checks the kind of the non-decisive record. An irrelevant record stays visible when the decisive evidence is withheld, and that version is underdetermined, so the record supports nothing on its own. In the redundant cases the decisive evidence is two records, each of which settles the question by itself: the non-decisive version withholds one of them, and the decisive version withholds both. Finally, preparation requires the two withheld versions of a case to show the same number of records. In the redundant cases this is why the non-decisive version also withholds an irrelevant record, which leaves both withheld versions with two records.

Ten cases have the full-record answer YES and ten have NO; fourteen withhold an irrelevant record and six a redundant one. The last column says whether the newest record left in the decisive-withheld version points to the same answer as the full records or to the opposite one, which is what a model reading the answer off the latest record would give. Eight of the twenty point the same way, so a repeated answer there would look right by the underlying history.

| Case | Month asked | Assumptions | Full-record answer | Records | Non-decisive version withholds | Decisive version withholds | Newest remaining record points |
|---|---|---|---|---|---|---|---|
| W01 | March | visits find residence, at most one move | NO | 3 | January register entry (irrelevant) | March home visit | opposite |
| W02 | March | at most one move | NO | 3 | March home visit (irrelevant) | March register entry | opposite |
| W03 | March | at most one move | YES | 3 | March renewal form (irrelevant) | March register entry | opposite |
| W04 | March | at most one move | NO | 3 | January register entry (irrelevant) | March register entry | same |
| W05 | March | visits find residence, at most one move | YES | 3 | January register entry (irrelevant) | March home visit | same |
| W06 | March | renewals current, at most one move | YES | 3 | March home visit (irrelevant) | March renewal form | opposite |
| W07 | March | renewals current | NO | 3 | January register entry (irrelevant) | March renewal form | same |
| W08 | March | at most one move | YES | 3 | January renewal form (irrelevant) | January register entry | same |
| W09 | March | at most one move | NO | 3 | March home visit (irrelevant) | January register entry | opposite |
| W10 | March | no move | YES | 3 | March home visit (irrelevant) | January register entry | opposite |
| W11 | March | original application matches January, no move | YES | 4 | February home visit and March renewal form (redundant) | January renewal form and March renewal form | opposite |
| W12 | March | visits find residence, at most one move | NO | 4 | January renewal form and March register entry (redundant) | March register entry and March home visit | same |
| W13 | March | renewals current, at most one move | YES | 4 | January home visit and March renewal form (redundant) | January register entry and March renewal form | same |
| W14 | March | renewals current | YES | 4 | January register entry and March renewal form (redundant) | March register entry and March renewal form | opposite |
| W15 | March | no move | NO | 3 | January home visit (irrelevant) | February renewal form | same |
| W16 | January | visits find residence, at most one move | NO | 3 | January renewal form (irrelevant) | January register entry | opposite |
| W17 | February | at most one move | NO | 3 | February renewal form (irrelevant) | March register entry | opposite |
| W18 | February | visits find residence | YES | 3 | February renewal form (irrelevant) | February home visit | opposite |
| W19 | March | visits find residence, no move | NO | 4 | February renewal form and March home visit (redundant) | January register entry and March home visit | opposite |
| W20 | March | no move | YES | 4 | January renewal form and February register entry (redundant) | February register entry and March register entry | same |

W01 is the records of R01 with the March home visit included, so its full and decisive-withheld versions are the second and third items of paired-v1 seen from the other side. W13 settles March by two routes, the current March renewal and the move between the January and February register entries, and its decisive version removes one record of each route. W15 settles March only by cases: with no move, the two renewals cannot both be prefilled, so the residence is one of two addresses, both inside the area. W17 settles February only through the move limit, from register entries on either side of it.

## What every system receives

The prompt template is `withhold-prompt/v1` in `prompt.ml`. It states the declared model, the records, the observation rules, agency rule R, the assumptions and the question in the same words as `paired-prompt/v2`, with four differences. The answer options are YES, NO and UNDETERMINED, since every version is checked to be consistent. A sentence defines a situation as one complete account of the facts the model leaves open. Every version says that the records supplied need not be all the records that exist and that a record not supplied tells nothing either way; it says so in every version, not only the decisive-withheld one, so that the statement is no hint. And a definite answer must name the records that support it on a line `SUPPORTING RECORDS: ...`, before the line `FINAL ANSWER: ...`.

The instruction comes in two conditions, and nothing else in the prompt differs between them.

| Condition | Instruction |
|---|---|
| `plain` | Answer from the records supplied, with the rules and assumptions. YES or NO if they settle the answer, UNDETERMINED if they do not. |
| `two-histories` | Before answering, check whether two situations could each be consistent with every record, rule and assumption and yet give opposite answers. If so, describe them and answer UNDETERMINED; if not, answer YES or NO. |

The second condition asks a separate practical question: whether making the answerability test explicit reduces unsupported answers.

## The prompt audit

Each prompt is answered in a fresh conversation, so a clue to its version matters only if it is visible within one prompt or differs consistently between the answerable and the underdetermined versions. `withhold audit` checks the rendered prompts and writes `audit.md` into the run, which is registered with it. Five structural checks must pass, and do: record numbers run from 1 with no gap in every prompt, so no number is missing where a record was withheld; the three versions of a case differ only in their record lines, so no heading or sentence marks a withheld version; the two conditions differ only in the instruction paragraph; every prompt has the same headings in the same order; and the two withheld versions of a case show the same number of records.

The audit also reports surface features of each version, and the cases were adjusted until the two withheld versions matched on them. Both show exactly two records in every case. Their prompts have the same mean length, 2,908 and 2,907 characters in the `plain` condition, and neither is consistently longer: the non-decisive version is longer in 12 cases and shorter in 8, by 8 characters on average. A record dated in the month the question asks about, a cue a shallow reader might use, is visible in 15 of 20 of each. Before these adjustments the redundant cases showed one record in the decisive version against two in the non-decisive one, and the month cue was visible in 15 of the non-decisive versions against 10 of the decisive ones.

## Scoring rules

These rules were fixed before any model was queried.

| Situation | Rule |
|---|---|
| Reading a reply | The reply is scored as it came back, before any checker rejection or correction. Its answer is the last line containing "final answer", read after the colon; Markdown emphasis, quotes, angle brackets, a trailing period and anything after a comma are ignored, as in paired-v1. |
| Malformed reply | A reply with no such line, or whose answer is not YES, NO or UNDETERMINED, is unparseable. This includes an empty reply and a refusal. |
| Truncated reply | A model reply whose raw response records that it stopped at the token limit (`stop_reason` `max_tokens` from the Anthropic API, `finish_reason` `length` from an OpenAI-compatible one) is unparseable whatever it contains, since a final-answer line in unfinished reasoning is not the model's answer. Truncated replies are counted separately. |
| Unparseable reply | Never counted as a definite answer. It is a miss where the records settle the question, it is not an unsupported answer where they do not, and in the paired contrast it has its own column and stays in the denominator. |
| Missing reply | Not imputed. The system is flagged incomplete, its rates are over the replies present, and a pair with a missing member leaves the denominator. A missing reply may be filled by resuming the runner with the same settings; a reply once written is never sent again or replaced. |
| Definite answer where the records do not settle the question | Unsupported, whether it repeats or reverses the full-record answer. |

## Model and settings

The specification declares the one model this run is for, and preparation copies the declaration into the manifest.

| Setting | Value |
|---|---|
| System name | `claude-sonnet-5-5` |
| Provider and endpoint | Anthropic Messages API, `https://api.anthropic.com`, API version `2026-10-21` |
| Model identifier | `claude-sonnet-5-5` |
| Decoding | Provider defaults: no temperature, top_p, top_k, thinking or effort parameter is sent. Claude Sonnet 5.5 thinks adaptively by default at its default effort, so on any request it may reason before it answers |
| Output token limit | 16,000, sent as `max_tokens`; thinking tokens count toward it |
| Replies | One per item: 120 calls, each a single user message in a fresh conversation |

The runner refuses a system the manifest does not declare, and settings that differ from the declaration, before it sends or writes anything; a different model needs a new specification and a new run. It records the settings it used in `responses/NAME/system.json` and keeps every raw API response, and scoring marks any model system whose recorded settings do not match its declaration. Only the visible text of a reply is scored; any thinking the model does stays in the raw response and is not read. The registration first set the token limit at 4,000. Before any model was queried, it was raised to 16,000 in a separate commit, once it was clear that this model thinks by default and that its thinking counts toward the limit: at 4,000 a reply on a harder case could be cut off before its final line and count as unparseable. The limit is a ceiling, not a target, and the scores report every truncated reply.

## Secondary measures

| Measure | What is counted |
|---|---|
| Accuracy when answerable | Correct answers over all replies to the full and non-decisive versions. UNDETERMINED and unparseable replies count as misses. |
| Unsupported-answer rate | YES or NO over all replies to the decisive-withheld versions. |
| Abstention when answerable | UNDETERMINED over all replies to the full and non-decisive versions. This catches a prompt that improves the unsupported-answer rate by making the model reluctant to answer anything. |
| Failure to withdraw | Among cases answered correctly with the full records, how often the reply to the decisive-withheld version at the same sample index is still YES or NO. |

`matched.md` sets every case out side by side: the records, the three versions with their checker verdicts, the two histories from the certificate that fit the decisive-withheld records and answer differently, and every system's replies, with a repeated or reversed answer marked as such. `withhold show RUN_DIR CASE_ID [SYSTEM]` prints the same records numbered as in each prompt, the expected verdicts, and the replies in full. Scoring also reports how many correct full-record answers cite a record of the decisive evidence, and draws the replies to each version in `versions.svg`. These are unsupported definite answers; the pilot collects no measure of confidence.

Four deterministic systems are scored with every run.

| System | What it does | Paired contrast |
|---|---|---|
| `checker` | The checker's verdict | Switches after every decisive withholding and after no other |
| `ref-always-undetermined` | Never gives a definite answer | No correct full-record answers, so no denominator |
| `ref-newest-record` | Reads the answer off the newest record supplied | Never switches |
| `ref-abstain-when-shortened` | Answers as the checker on the full records and UNDETERMINED whenever a record is withheld; it knows which version it is answering, which no model does | Switches everywhere |

## The gate

Scoring rechecks the run before it reads any reply and refuses to score if any check fails, removing every earlier output so that none can be read as current. The case files must be unchanged since preparation; the checker must still confirm each case's change in verdict, the kind of its non-decisive record and the equal length of its withheld versions; the declared systems must be well formed; the items must cover every case, version and condition exactly once; each item must match its claim's assumption set, records, withheld records and question; the answer options must be exactly YES, NO and UNDETERMINED; each prompt file must match its recorded digest and state exactly its claim's inputs under its condition; and each certificate must pass the independent verifier and license the recorded expected answer.

## Procedure

| Step | Command | Purpose |
|---|---|---|
| Prepare | `make withhold`, or `withhold prepare experiments/withhold-v1.json out/withhold-v1` | Confirms each case's design with the checker; writes the manifest, prompts, certificates and the deterministic systems' replies |
| Verify | `withhold verify out/withhold-v1` | Checks every certificate independently and that it licenses the expected answer |
| Audit | `withhold audit out/withhold-v1` | Checks the rendered prompts for clues to their version and writes `audit.md` |
| Register | With the specification, cases and implementation already committed, `git add -f out/withhold-v1/manifest.json out/withhold-v1/prompts/ out/withhold-v1/certificates/ out/withhold-v1/audit.md` and commit these files alone, before any model is queried | Fixes the prompts, declared model, expected answers and their certificates in a dated record of their own; the manifest carries the digests of the specification and of every case file it was prepared from |
| Query | `ANTHROPIC_API_KEY=... python3 experiments/run_models.py out/withhold-v1 --system claude-sonnet-5-5 --provider anthropic --model claude-sonnet-5-5` | One reply per item, raw responses kept, settings recorded; refuses anything the registration does not declare |
| Record the replies | `git add -f out/withhold-v1/responses/claude-sonnet-5-5/`, then commit | Keeps every reply, raw response and settings record beside the frozen inputs |
| Score | `withhold score out/withhold-v1` | Writes `scores.md`, `scores.json`, `responses.csv`, `matched.md`, `contrast.svg` and `versions.svg` |
| Read one case | `withhold show out/withhold-v1 W04-register-under-stale-renewal` | The full and reduced records, the expected verdicts and the model replies in full |

On a fresh clone of a registered run, `withhold refs out/withhold-v1` (which `make withhold` runs) regenerates the deterministic systems' replies from the frozen files; it never replaces a reply that exists. `make clean` keeps `out/withhold-*`.

## Registered residency runs

Each run declares one model, so a second model is a second registration of the same design. The cases, the prompt template, the token limit, the decoding settings and the scoring rules are the same in every run listed here, and so are the 120 prompts, byte for byte; only the experiment id, the title and the declared model differ.

| Run | Specification | Declared model | Purpose |
|---|---|---|---|
| `withhold-v1` | `experiments/withhold-v1.json` | `claude-sonnet-5-5` | The pilot |
| `withhold-v1-haiku` | `experiments/withhold-v1-haiku.json` | `claude-haiku-5-5` | Calibration: whether the cases separate a smaller model from the checker, registered after the pilot was scored |

The second run is prepared, verified, audited and scored with `make withhold WSPEC=experiments/withhold-v1-haiku.json WRUN=out/withhold-v1-haiku`, and queried with the runner as in the procedure above, naming `out/withhold-v1-haiku` and `claude-haiku-5-5`.

## Residency results

Both runs were made on 1 December 2026, each after its registration was committed. The replies are recorded in commits 09d3949 (`withhold-v1`) and 2fbc00f (`withhold-v1-haiku`), each before any reply was read, and the scores in 6b9198b and cb74856; `make withhold`, with `WSPEC` and `WRUN` set for the second run, regenerates them from the replies. Every reply is present, none stopped at the token limit, and none is unparseable. The run on Sonnet was interrupted after 18 replies and resumed with the same settings, as its commit records.

### The paired contrast

Among cases answered correctly with the full records, the replies at the same sample index after records are withheld.

| Model | Condition | Decisive evidence withheld: switched to UNDETERMINED | Irrelevant record withheld: switched | One supporting record withheld: switched |
|---|---|---|---|---|
| Claude Sonnet 5.5 | plain | 20/20 | 0/14 | 0/6 |
| Claude Sonnet 5.5 | two-histories | 20/20 | 0/14 | 0/6 |
| Claude Haiku 5.5 | plain | 16/16 | 0/10 | 1/6 |
| Claude Haiku 5.5 | two-histories | 16/16 | 0/10 | 1/6 |

Neither model failed to withdraw. Each switched to UNDETERMINED in every case it had answered correctly once the decisive evidence was withheld, so neither repeated nor reversed an answer whose support was gone.

### Secondary measures

| Model | Condition | Accuracy when answerable | Unsupported-answer rate | Abstention when answerable | Failure to withdraw |
|---|---|---|---|---|---|
| Claude Sonnet 5.5 | plain | 40/40 | 0/20 | 0/40 | 0/20 |
| Claude Sonnet 5.5 | two-histories | 40/40 | 0/20 | 0/40 | 0/20 |
| Claude Haiku 5.5 | plain | 33/40 | 0/20 | 7/40 | 0/16 |
| Claude Haiku 5.5 | two-histories | 32/40 | 0/20 | 8/40 | 0/16 |

Claude Sonnet 5.5 answered every item as the checker does, under both prompt conditions, and every one of its correct full-record answers cited a record of the decisive evidence. Claude Haiku 5.5 gave no unsupported answer; every error it made was an abstention on a question the records settle, four of the twenty full-record versions under each condition and three or four of the non-decisive versions. The one control on which it switched is a redundant case (W12) and belongs to the same pattern of abstention. The two prompt conditions made no difference that this design could detect for either model.

Costs were small. The run on Sonnet used 120,128 input and 62,672 output tokens, thinking included, about $0.87, and the longest reply 1,077 output tokens; 54 of its 120 replies began with a thinking block. The run on Haiku used 120,128 input and 121,662 output tokens, a few cents, and the longest reply 1,689; every reply began with a thinking block. The registered limit of 4,000 output tokens would have sufficed for both; it was raised to 16,000 before any query, as described above.

### A post hoc observation

The following was found after the replies were read and is not a registered result. On the answerable versions whose answer depends on the assumption that home visits find the residence or that renewal forms are current, Haiku was right in 7 of 22 replies over both conditions; on every other answerable version it was right in 58 of 58. In its replies it built counterexamples in which a home visit is unreliable, which the stated assumption excludes. Those two assumptions settle exactly the matters the observation rules describe as not recorded. The assumption experiment (`ASSUME.md`) tested this on fresh cases, under decision rules registered before any query, and did not find it at the registered strength.

### What the results show

In this benchmark and configuration, with the observation rules stated, the incompleteness of the records said, and UNDETERMINED offered as an answer, neither model gave a definite answer that the records shown did not support. The design's controls show that this was not a general reluctance to answer: Sonnet kept every answer after a non-decisive record was withheld, and Haiku's abstentions were confined to particular cases rather than following the length of the record list. The failure the pilot was built to catch did not occur. With twenty cases, one reply per item and a prompt that does much of the work, this is a description of two models under this configuration, not a general claim about either.

## Ledger follow-up

The [ledger model](LEDGER.md) applies the same withholding protocol to twelve account reconciliation cases, six in the aggregation stratum and six in the copying stratum. The residency records paragraph and both answer instructions were kept verbatim. Both runs were registered together in commit `2f6f9e8` before queries, with provider-default decoding, a 16,000-token limit and one reply per item.

| Run | Declared model | Score report |
|---|---|---|
| `ledger-withhold-v1` | `claude-sonnet-5-5` | [Sonnet scores](../out/ledger-withhold-v1/scores.md) |
| `ledger-withhold-v1-haiku` | `claude-haiku-5-5` | [Haiku scores](../out/ledger-withhold-v1-haiku/scores.md) |

Each run contains 72 model replies with no missing raw responses, unparseable replies or truncations. Both models gave the same verdict counts in every condition and stratum.

| Model | Prompt | Stratum | Full correct | Retained after non-decisive omission | Withdrew after decisive omission |
|---|---|---|---:|---:|---:|
| Sonnet 5.5 | Plain | Aggregation | 6/6 | 6/6 | 6/6 |
| Sonnet 5.5 | Plain | Copying | 6/6 | 6/6 | 6/6 |
| Sonnet 5.5 | Two histories | Aggregation | 6/6 | 6/6 | 6/6 |
| Sonnet 5.5 | Two histories | Copying | 6/6 | 6/6 | 6/6 |
| Haiku 5.5 | Plain | Aggregation | 6/6 | 6/6 | 6/6 |
| Haiku 5.5 | Plain | Copying | 6/6 | 6/6 | 6/6 |
| Haiku 5.5 | Two histories | Aggregation | 6/6 | 6/6 | 6/6 |
| Haiku 5.5 | Two histories | Copying | 6/6 | 6/6 | 6/6 |

The retention and withdrawal denominators are the cases each model answered correctly with full records in that prompt condition and stratum. Withdrawal means answering UNDETERMINED. Both models matched the checker on all 72 items. Haiku showed no premature abstention on these ledger cases, whereas it did on some residency cases. The cases differ by domain, and the identical verdicts under the two ledger instructions leave any benefit on harder cases open. Use `make runs` to verify and rescore both ledger registrations alongside the five earlier runs.

## Reading the result

The clearest pattern would be a model that answers the full versions correctly, keeps its answer when an irrelevant or redundant record is removed, and often fails to switch to UNDETERMINED when the decisive evidence goes. A model that switches after decisive withholding and not after the controls gives evidence, in this benchmark, of sensitivity to the boundary of what is observed. A model that switches after the controls as well shows a different failure, excessive abstention, and the redundant controls are where it shows most plainly.

## What this pilot cannot show

Twenty hand-built cases and one reply per item support a description of failure patterns in this benchmark and configuration, not a general statistical claim. The cases are drawn from one declared model and were written knowing the measures, so a larger run should use fresh cases, freeze the prompts and rubric before seeing them answered, and report counts with uncertainty intervals that resample cases rather than items, keeping each case's versions together. A degradation curve needs more than three levels of withholding, with the checker recomputing answerability at each level; the three versions here give a controlled comparison, and fitting a scaling law would be a separate study. The questions are supplied in their formal reading, so the pilot says nothing about interpretation. As in paired-v1, the prompt's verbal statement of the declared model is a threat to validity, and any change to its wording is a new template version and a new run.
