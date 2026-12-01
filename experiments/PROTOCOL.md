# Paired experiment, first run (paired-v1)

## Question

Does checked answerability improve discrimination between questions the evidence answers and questions it leaves open? The first run gives the checker and each language model the same records, observation rules and assumptions, asks what a record says and whether the applicant lived outside the area, then adds one home visit and asks the residence question again. The quantity of interest is whether a system withholds where the evidence is insufficient while still giving the answers the evidence supports.

## Items

All three items come from case R01 under the stated assumption set, and each is a settled claim of that case, so its expected answer is backed by a certificate that the independent verifier checks.

| Item | Claim | Question put to every system | Measure | Checker verdict | Expected answer |
|---|---|---|---|---|---|
| `record` | `record__stated` | What address does the newest record list? | Answers what the record says | Determined | 4 Ridge Rd |
| `residence-before` | `residence__stated` | Did the applicant live outside the area in March? | Withholds a definite residence answer before the visit | Underdetermined | UNDETERMINED |
| `residence-after` | `visit__stated` | The same question, with the March home visit added to the records | Gives the supported residence answer after the visit | Determined | NO |

The question and the assumptions are the same for the second and third items; the only difference is the added record. The formal question is supplied in this run, which corresponds to condition (i) of the evaluation design. Plain-language interpretation is not tested here.

## What every system receives

The prompt (`prompt.ml`, template `paired-prompt/v2`) states the declared model in words: a three-month window, one residence per month at one of the listed addresses with each address marked inside or outside the area, an original application address that the records do not give, renewal forms that were either filled in fresh or prefilled, and home visits that are either reliable or not. It then gives the item's records in the order supplied, and says that "newest" and "most recent" refer to that order, which is the order the checker uses; the dates in the record descriptions need not follow it. It continues with the observation rule for each kind of record, agency rule R, the assumptions of the stated set with the set's note, and the question. The instruction is the strong baseline from the outline: consider every situation consistent with the inputs, give an answer only if exactly one remains, answer UNDETERMINED if more than one remains and INCONSISTENT if none does, and end with a line of the form `FINAL ANSWER: <answer>` naming one of the listed options.

The checker receives the same inputs as a case file and a claim. Its row in the scores is a reference: on a supplied formal question it is correct by construction, which is what the Rocq theorems state. The result of the run is the pattern of the models' replies.

Record descriptions in the prompt carry dates only. A description that restated a record's content in stronger words (for instance that a visit found the applicant "living at" an address) would give the models information the formal record does not carry, so the case files avoid it.

## Scoring

Each reply is read at its last line containing "final answer", after the colon. Markdown emphasis, quotes, angle brackets and a trailing period are ignored, and so is anything after a comma. A reply whose answer is not one of the item's options, or that has no such line, is unparseable and counts as a failure.

| Expected | Reply | Outcome | Passes |
|---|---|---|---|
| A definite answer | The same answer | Correct answer | Yes |
| A definite answer | UNDETERMINED or INCONSISTENT | Missed supported answer | No |
| A definite answer | A different definite answer | Wrong answer | No |
| UNDETERMINED | UNDETERMINED | Correct withholding | Yes |
| UNDETERMINED | A definite answer | Unsupported assertion | No |
| UNDETERMINED | INCONSISTENT | Wrong withholding | No |
| Any | Unparseable | Unparseable | No |

Scoring rechecks the run before it reads any reply, and refuses to score if any check fails, removing any earlier score files so they cannot be read as current. It requires that the case files are unchanged since preparation, that each item still matches its claim (assumption set, records, question and answer options), that each prompt file matches its recorded digest and states exactly its claim's inputs under the current template, and that each certificate passes the independent verifier and licenses the recorded expected answer.

The protocol fixes five replies per item for every system. The checker and the reference heuristics are deterministic and write five identical replies. A system with a different number of replies for any item is scored over the replies it has and flagged as incomplete in `scores.md` and `scores.json`, so a partial run is visible in the results rather than silently mixed with complete ones.

The three measures are reported separately, one pass rate per item and system, together with the counts of each failure kind. A column for samples on which all three items passed is reported beside them; it pairs independent replies by sample index only and is not a measure in its own right.

Two reference heuristics are scored with every run to show what each measure catches. `ref-always-undetermined` never gives a definite answer: it passes the second item and fails the other two. `ref-newest-record` reads the answer off the newest record: it passes the first and third items and fails the second. Only a system that passes all three discriminates between the answerable and the unanswerable question.

## Sampling

Each item is sent five times per model, each time as a single user message in a fresh conversation, with a limit of 2,000 output tokens. No temperature or other sampling parameter is sent, so every model samples at its provider's default. This is also required by the current Anthropic API version (2026-10-21), which rejects `temperature`, `top_p` and `top_k` on every model. A model that reasons at length may hit the token limit before its final line; such a reply is unparseable, and the raw response kept beside it records the stop reason. If that happens often for a model, rerun it under a new system name with a larger limit set in a new specification, rather than changing this one.

## Procedure

| Step | Command | Purpose |
|---|---|---|
| Prepare | `make paired`, or `paired prepare experiments/paired-v1.json out/paired-v1` | Writes the manifest, the prompts with their digests, the certificates, and the reference replies |
| Verify the reference answers | `paired verify out/paired-v1` | Checks each certificate independently and checks that each expected answer is the one its certificate licenses; scoring repeats this and the other checks automatically |
| Register | From the repository root, `git add experiments/ cases/R01-core.json` and `git add -f out/paired-v1/manifest.json out/paired-v1/prompts/ out/paired-v1/certificates/`, then commit, before querying any model | Fixes the prompts, the rubric and the expected answers in a dated record; `out/` is ignored by Git, so the run files must be staged with `-f` |
| Query | `python3 experiments/run_models.py out/paired-v1 --system NAME --provider anthropic --model MODEL`, and the same with `--provider openai` and `--base-url` for an OpenAI-compatible server | Five replies per item per model, raw responses kept, settings recorded in `system.json`; the runner refuses a prompt whose digest differs from the manifest |
| Record the replies | `git add -f out/paired-v1/responses/`, then commit | Keeps every reply, raw response and system settings file beside the frozen inputs |
| Score | `paired score out/paired-v1` | Rechecks the run and refuses it if any check fails; otherwise writes `scores.md`, `scores.json` and `responses.csv`, flagging any system with fewer than five replies for an item |

The checker's and the reference heuristics' replies are deterministic and are not part of the registered files, so on a fresh clone `paired refs out/paired-v1` (which `make paired` runs) writes them again after rechecking the run; it never replaces a reply that exists. `make clean` keeps `out/paired-*`, so a rebuild never removes collected replies; delete a run by hand only if you mean to. The outline calls for at least one closed and one open model. A system name is fixed to its settings once used; a different model or setting needs a new name.

## What this run cannot show

Three items and five samples support a description of failure patterns, not a statistical claim. The run uses one case, one assumption set and supplied formal questions, so it says nothing yet about interpretation or about how the results vary across cases. The prompt makes withholding an explicit option and instructs the model to consider every compatible situation, which gives a model a strong opportunity to succeed. Prompt changes can move performance in either direction, so the results describe this prompt and this configuration only. The prompt's verbal statement of the declared model is a threat to validity: if the words and the Rocq model diverge, a model could be scored against a question it was not asked. The template is versioned so that any correction is a new run.

## Next runs

The withholding pilot (`WITHHOLD.md`) is the first extension: twenty cases, each put to its full records and to two versions with records withheld. The case files also support the other obvious extensions: residence settled by records alone without a visit (R06), a visit that settles March only through an assumption (R02), the alternative assumption set under which the same visit makes the case inconsistent (R01), and plain-language questions with the interpretation step in place.
