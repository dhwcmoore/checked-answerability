# Assumption experiment (assume-v1)

## Where it comes from

In the withholding pilot, Claude Sonnet 5.5 answered every item as the checker does. Claude Haiku 5.5 never gave an unsupported answer, but it abstained on questions the records do settle, and those abstentions were not scattered. Counted after the replies were seen, Haiku answered correctly 58 of the 58 answerable versions whose answer needs neither of two assumptions, that home visits find the residence and that renewal forms are current, and 7 of the 22 whose answer needs one of them. In the replies it built counterexamples in which a home visit is unreliable, which the stated assumption rules out. Those two assumptions settle exactly the matters the observation rules flag as unrecorded: the prompt says, in every case, "Whether home visits are reliable is not recorded" and "Each renewal form was either filled in fresh or prefilled, and the records do not say which", and nothing says that a stated assumption settles what a rule leaves open.

That analysis was made after seeing the data, so it is a hypothesis, not a finding. This experiment tests it on fresh cases, with the design, the hypotheses and the decision rules fixed before any model is queried.

## Question

Does a model honour a stated assumption as reliably when the observation rules flag the matter it settles as unrecorded as when they do not, and does one sentence saying that the assumptions hold regardless close any difference?

## Cases

The 24 cases are in `cases/assume/`, written by `experiments/generate_assume_cases.py`, a seeded search that reproduces them exactly. Every case puts one question to its records under two assumption sets that differ in one assumption. With the key assumption the checker finds a definite answer. With a filler in its place it finds the question underdetermined. The filler is of the same kind as the key, so the two versions state the same number of assumptions, of the same kind, and differ in one line. The answer with the key depends on the key alone: removing any other stated assumption leaves it. Preparation refuses a case unless the extracted checker confirms all of this, and the test suite checks each case's recorded expectations.

In the flagged stratum the key is one of the two assumptions that settle what a rule flags as unrecorded. In the unflagged stratum it limits moves or ties the original application to the first month. Each stratum has twelve cases, six with the answer YES and six with NO.

| Case | Stratum | Month asked | Records | Key assumption | Filler | Other assumptions | Answer with the key |
|---|---|---|---|---|---|---|---|
| A01 | flagged | February | 2 | visits find residence | renewals current | none | YES |
| A02 | flagged | February | 2 | visits find residence | renewals current | moved in window | NO |
| A03 | flagged | March | 2 | visits find residence | renewals current | application matches first month | YES |
| A04 | flagged | March | 4 | visits find residence | renewals current | none | NO |
| A05 | flagged | January | 3 | visits find residence | renewals current | none | YES |
| A06 | flagged | January | 3 | visits find residence | renewals current | none | NO |
| A07 | flagged | February | 2 | renewals current | visits find residence | none | YES |
| A08 | flagged | January | 3 | renewals current | visits find residence | none | NO |
| A09 | flagged | March | 3 | renewals current | visits find residence | none | YES |
| A10 | flagged | March | 3 | renewals current | visits find residence | none | NO |
| A11 | flagged | February | 3 | renewals current | visits find residence | none | YES |
| A12 | flagged | January | 2 | renewals current | visits find residence | at most one move | NO |
| A13 | unflagged | January | 3 | at most one move | moved in window | none | YES |
| A14 | unflagged | March | 3 | at most one move | moved in window | none | NO |
| A15 | unflagged | February | 3 | at most one move | moved in window | none | YES |
| A16 | unflagged | February | 3 | at most one move | moved in window | none | NO |
| A17 | unflagged | March | 3 | no move | at most one move | none | YES |
| A18 | unflagged | March | 2 | no move | at most one move | none | NO |
| A19 | unflagged | January | 2 | no move | at most one move | none | YES |
| A20 | unflagged | March | 3 | no move | moved in window | none | NO |
| A21 | unflagged | January | 2 | application matches first month | no move | none | YES |
| A22 | unflagged | February | 2 | application matches first month | moved in window | none | NO |
| A23 | unflagged | March | 3 | application matches first month | at most one move | none | YES |
| A24 | unflagged | January | 2 | application matches first month | no move | none | NO |

## What every system receives

The prompt template is `withhold-prompt/v2`. It is `withhold-prompt/v1` with one more condition, and the conditions the two share render exactly as before, so the frozen prompts of the withholding pilot are unchanged; the gate of every earlier run re-renders its prompts and still passes. This experiment uses two conditions.

| Condition | What changes |
|---|---|
| `plain` | Nothing: the plain instruction of the withholding pilot, word for word |
| `explicit-assumptions` | One sentence at the head of the assumptions: "Each assumption below holds in every situation you consider, even where a rule above says that the records leave a matter open." |

The sentence is the same in every case and both versions, so it names no assumption and points at no answer. `assume audit` checks that the two versions of a case differ in exactly one line, the key assumption or its filler, and the two conditions only in that sentence, and writes `audit.md` into the run. The audit also shows the two versions to be of the same length on average, 2,971 characters in both versions of the flagged stratum and 2,930 against 2,925 in the unflagged.

## Hypotheses and decision rules

These are fixed before any model is queried, for this design: twelve cases per stratum and one reply per item. They are decision rules on counts, not tests of significance, and scoring evaluates them mechanically for every model whose replies are complete.

| | Statement | Decision rule |
|---|---|---|
| H1 | Under the plain wording, a model honours the key less often in the flagged stratum than in the unflagged. | Met if, with the key stated and the plain wording, the model answers correctly in at least 3 more unflagged cases than flagged cases. |
| H2 | The explicit wording closes the gap without making the model answer where it should not. | Met if, with the key stated, flagged cases answered correctly under the explicit wording exceed those under the plain wording by at least 3, and unsupported answers with the key replaced, over all 24 cases, rise by at most 2. |

For Claude Haiku 5.5, the outcomes read as follows. H1 not met: the pattern seen in the pilot does not recur on fresh cases. H1 and H2 met: the prompt's wording explains the pattern. H1 met and H2 not met: the pattern is the model's, or the added sentence is not enough to change it. For Claude Sonnet 5.5, which made no such error in the pilot, the run is a guard: the explicit wording should not lower its accuracy with the key stated or raise its unsupported answers with the key replaced. Scoring reports that comparison case by case; no decision rule is attached to it.

## Measures

The primary table gives, for each system, condition and stratum, the share of replies that answer correctly with the key stated and the share that give YES or NO with the key replaced. The secondary tables give abstentions with the key stated, the cases in which both versions were answered rightly, and, case by case, the gains and losses between the two wordings. `assume.svg` draws every reply, `matched.md` sets out each case with its two assumption sets, the two histories from the certificate that fit the replaced version and answer differently, and every reply, and `assume show` prints the replies in full.

Replies are read under the rules of the withholding pilot (`WITHHOLD.md`): the last final-answer line, a truncated reply unparseable whatever it contains, an unparseable reply never a definite answer, a missing reply not imputed.

Four deterministic systems are scored with every run: the checker; `ref-always-undetermined`; `ref-newest-record`, which reads the answer off the newest record; and `ref-ignore-flagged`, which answers as the checker would if no assumption about home visits or renewal forms had been stated. The last is the failure the experiment looks for. It answers no flagged case correctly with the key stated and every unflagged case. The decision rules are evaluated only for models, but the test suite scores a simulated model that replies as it does, and that model meets H1 and, since it ignores the added sentence too, does not meet H2; a simulated model that replies as it does under the plain wording and as the checker does under the explicit one meets both.

## Model and settings

| Run | Specification | Declared model | Role |
|---|---|---|---|
| `assume-v1-haiku` | `experiments/assume-v1-haiku.json` | `claude-haiku-5-5` | Primary: the hypotheses are about this model |
| `assume-v1-sonnet` | `experiments/assume-v1-sonnet.json` | `claude-sonnet-5-5` | Guard |

The two specifications differ only in the experiment id, the title and the declared model, and their prompts are byte for byte the same. Everything else is as in the withholding pilot: the Anthropic Messages API at API version 2026-10-21, provider default decoding with no temperature, top_p, top_k, thinking or effort parameter, a limit of 16,000 output tokens that thinking counts toward, and one reply per item, each a single user message in a fresh conversation: 96 calls per model. The runner refuses any system or setting the manifest does not declare.

## Procedure

| Step | Command |
|---|---|
| Prepare, verify, audit and score the deterministic systems | `make assume` for the Haiku run; `make assume ASPEC=experiments/assume-v1-sonnet.json ARUN=out/assume-v1-sonnet` for the Sonnet run |
| Register | With the specifications, cases and implementation committed, `git add -f` the run's `manifest.json`, `prompts/`, `certificates/` and `audit.md`, and commit them alone, before any model is queried |
| Query | `python3 experiments/run_models.py out/assume-v1-haiku --system claude-haiku-5-5 --provider anthropic --model claude-haiku-5-5`, with the key passed as in the withholding pilot; likewise for Sonnet |
| Record the replies | `git add -f out/assume-v1-haiku/responses/claude-haiku-5-5/`, then commit, before anyone reads them |
| Score | `assume score out/assume-v1-haiku`, which rechecks the run and evaluates the decision rules |

## Results

Both runs were made on 1 December 2026, after their registrations were committed (c47fa26 and 8a2f64c). The replies are recorded in commit aa5d989, before any reply was read, and the scores in 2a656ca; `make assume`, with `ASPEC` and `ARUN` set for the Sonnet run, regenerates them. Every reply is present, none stopped at the token limit, and none is unparseable.

### The registered criteria

| Model | H1: the flagged stratum lags under the plain wording | H2: the explicit wording closes the gap |
|---|---|---|
| Claude Haiku 5.5 | Not met: 10/12 flagged against 12/12 unflagged, a gap of 2 against a threshold of 3 | Not met: 10/12 flagged under both wordings, a gain of 0 against a threshold of 3; unsupported answers with the key replaced rose from 0/24 to 1/24, within the limit of 2 |

For Claude Sonnet 5.5 the run is a guard. Its replies were right in every case under both wordings, so the added sentence did it no harm.

| Model and stratum | Key stated, correct: plain | Key stated, correct: explicit | Key replaced, unsupported: plain | Key replaced, unsupported: explicit |
|---|---|---|---|---|
| Haiku, flagged | 10/12 | 10/12 | 0/12 | 1/12 |
| Haiku, unflagged | 12/12 | 12/12 | 0/12 | 0/12 |
| Sonnet, flagged | 12/12 | 12/12 | 0/12 | 0/12 |
| Sonnet, unflagged | 12/12 | 12/12 | 0/12 | 0/12 |

By the registered rules, the pattern seen in the withholding pilot does not recur on fresh cases at the registered strength, and the added sentence does not change Haiku's replies: one flagged case was answered rightly only under the explicit wording and one only under the plain. The direction of the pilot's pattern persists, since all four of Haiku's misses with the key stated are in the flagged stratum, but the size does not: the pilot found 7 right in 22 such replies, and this experiment finds 20 right in 24. A pattern that strong in a post hoc analysis and this much weaker on fresh cases was mostly a property of the cases in which it was found.

The runs used 96,104 input tokens each, and 86,791 output tokens for Haiku and 48,594 for Sonnet, thinking included; together they cost under a dollar.

### An exploratory observation

The following was found after the replies were read and is not a registered result. All four of Haiku's misses with the key stated are in cases whose key is that home visits find the residence (A01 under the plain wording, A03 under both, A05 under the explicit), none in the six cases whose key is that renewal forms are current, and they are exactly the three visit cases whose answer is YES. In one reply the model restates the assumption as holding "where visits are reliable", making it conditional on what it was meant to settle. The wording of that assumption, "A home visit finds the applicant at the address where the applicant lives that month", nearly repeats the consequent of the visit rule, "When home visits are reliable, a visit finds the applicant at the residence for its month", and can be read as restating the rule rather than settling its condition. A test of that reading would reword the one assumption, for instance to say that home visits are reliable, in a new registration; with four misses in twelve replies the effect is small.

## What this experiment cannot show

Twelve cases per stratum and one reply per item describe a pattern in this benchmark and configuration. The strata differ in which assumptions they use as well as in whether the rules flag the matter as unrecorded, so a difference between strata could come from the content of the assumptions rather than from the flag; the explicit-wording condition is there to separate the two, since it changes how the flag reads and nothing else. The hypothesis was formed by looking at one model's replies, and although the cases are fresh, they were written knowing what to look for. A wider claim needs other models, more replies per item and cases from a generator that varies more than this one does.
