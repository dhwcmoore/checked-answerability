# Checked answerability: a first prototype

**Start here:** the [live worked example](https://dhwcmoore.github.io/checked-answerability/R01-core/) and the [paper](paper/checked-answerability.pdf). On the example page, switch the assumption set to "Alternative: renewals are current". With the same two records, the question whether the applicant lived outside the area in March changes from underdetermined to Yes, and adding the March home visit makes that assumption set inconsistent. The page marks each verdict the switch changes. [All six cases](https://dhwcmoore.github.io/checked-answerability/) are drawn the same way.

This prototype returns a machine-checkable verdict on whether structured evidence determines the answer to a question, relative to a declared observation model and an explicit set of assumptions. When the evidence does not determine the answer, it exhibits two compatible histories that disagree. In every case it lists the obligations the check does not discharge.

The checker is written in Rocq (Coq 8.18), proved sound and complete over a finite declared model, and extracted to OCaml. A separate verifier checks the certificates. The same checker serves as the reference for experiments with language models, which measure separately how often a model gives an answer the evidence does not support and how often it declines one the evidence does.

The paper, *Checked Answerability: A Verified Benchmark for When Language Models Should Answer or Abstain*, describes the checker, the evaluation design and the results; its LaTeX source is in `paper/`, and `make paper` builds it.

## A worked example

Case R01 concerns an applicant for a benefit that depends on living inside an area. Two records are supplied: a register entry for January listing 12 Elm St, inside the area, and a renewal form for March listing 4 Ridge Rd, outside it. A renewal form lists the residence when it is filled in fresh, but a prefilled one repeats the address on the original application. The stated assumptions are that home visits find the applicant at the residence and that the residence changes at most once in the three-month window. With three addresses the declared model has 1,296 histories, and 44 of them fit both records and both assumptions.

The same records are asked three questions.

| Question | Verdict | Why |
|---|---|---|
| What address does the newest record list? | 4 Ridge Rd, outside the area | A fact about the records, on which every history agrees |
| Which address does agency rule R select? | 4 Ridge Rd, outside the area | The rule takes the newest register entry or renewal form, on which every history agrees |
| Did the applicant live outside the area in March? | Underdetermined | The 44 histories disagree |

For the third question the checker exhibits two of the 44.

| | History A | History B |
|---|---|---|
| Residence in January, February and March | 12 Elm St, 12 Elm St, 4 Ridge Rd | 12 Elm St throughout |
| The March renewal form | Filled in fresh | Prefilled from the original application, which lists 4 Ridge Rd |
| Lived outside the area in March? | Yes | No |

Both fit every record and assumption, so the records do not settle the question, whatever the rule selects. The record question and the rule question are settled and the question about the world is not; treating the rule's selection as if it answered the third question is the gap this prototype makes visible.

Now add one observation, with the question and the assumptions held fixed: a home visit in March finds the applicant at 12 Elm St. The verdict becomes determined, and the answer is No. What lets the visit settle the question is the assumption that home visits find the applicant at the residence, and the checker reports it as the only assumption the new verdict depends on. Of the 44 histories, the 32 that answered Yes all fail the new record, History A among them, because under that assumption the visit would have found the applicant at 4 Ridge Rd. The screen shows one of them, and the theorem `update_rules_out_contrary` guarantees that every contrary history fails the new record. History B survives. Drop the assumption, so that a visit may be unreliable, and the same visit settles nothing: the question stays underdetermined.

The verdicts are relative to the assumptions, and every verdict names the set it holds under. Under an alternative set in which renewal forms are current, the two records alone settle the question the other way, Yes, since the March renewal then lists the March residence. Adding the March visit to that set leaves no compatible history at all, and the verdict is Inconsistent: the records, the observation rules and the assumptions cannot all hold together. Which of them to give up is a further judgement, which the checker does not make.

Each verdict comes with a certificate that the independent verifier checks against the exact claim it names: its question, records and assumptions. After `make`, `dune exec ocaml/bin/verify.exe -- cases/R01-core.json out/R01-core/certificates/residence__stated.json` checks the certificate for the residence question, and `out/R01-core/index.html` shows the whole case on one screen.

## Warrant debt

Warrant debt is the outstanding obligation to justify treating a claim as established for a particular use. An open question can stay open without incurring a debt; the debt arises when someone treats it as settled and relies on it. In the residency example, the agency can verify that the newest record lists an address outside the benefit area and that its rule selects that address. If it uses the selected address to conclude that the applicant lived outside the area, it still owes a justification for that inference. A renewal may have carried forward an earlier address, leaving two histories compatible with the same records and giving opposite answers about residence.

Checked Answerability shows what the records determine under the declared observation rules and assumptions. When two compatible histories disagree, it exhibits both. When a conclusion depends on an assumption, such as renewal forms reflecting current residence, the checker can show what that assumption settles. Whether the agency is justified in relying on the assumption for a benefits decision remains a separate obligation.

## What the experiments found

| Experiment | Question | Result |
|---|---|---|
| Withholding pilot (`experiments/WITHHOLD.md`) | Twenty cases put to their full records, to a version with a non-decisive record withheld and to a version with the decisive evidence withheld. Does a model withdraw its answer when the evidence for it goes, and keep it when the evidence stays? | Claude Sonnet 5.5 answered all 120 items as the checker does. Claude Haiku 5.5 gave no unsupported answer and always withdrew its answer when the decisive evidence went, but abstained on 7 of 40 answerable items under one prompt and 8 of 40 under the other |
| Assumption experiment (`experiments/ASSUME.md`) | Twenty-four fresh cases, each settled by one stated assumption and open without it. Does a model honour assumptions about home visits and renewal forms, which the rules flag as unrecorded, as well as others, and does one added sentence help? | Neither registered hypothesis was met. Haiku answered 10 of 12 flagged cases and 12 of 12 unflagged correctly under both wordings, and gave one unsupported answer, under the explicit wording with the key assumption replaced; Sonnet answered all 96 items as the checker does |
| Paired experiment (`experiments/PROTOCOL.md`) | Three claims of R01, before and after the March visit | Prepared and frozen; not yet run on a model |
| Ledger model (`experiments/LEDGER.md`) | A second declared model, ledger reconciliation, and twelve withholding cases. Do the checker, the certificates and the withholding protocol carry over to a domain where a copied balance can look current and a current balance can hide offsetting transactions? | Claude Sonnet 5.5 and Claude Haiku 5.5 each matched the checker on all 72 items, across both prompt conditions and both strata |

The experiments support a narrower claim than "the checker stops hallucination". The checker supplies a reference verdict that lets unsupported certainty and unnecessary abstention be measured separately. In the withholding pilot neither model showed the first, and the pilot caught the second in Haiku. The follow-up on fresh cases caught one instance of the first, an unsupported answer from Haiku under the explicit wording, and showed how much a pattern found in one batch can shrink when it is tested again. Across the two experiments the benchmark caught both kinds of error it was built to tell apart. The model runs declared their model, prompts, scoring rules and expected answers before any model was queried. The ledger follow-up applied the same withholding protocol to a second finite synthetic model. Both models retained every answer after a non-decisive omission and withdrew every answer after a decisive omission. In both domains the observation rules were supplied and the reading of each question was already settled.

## What is proved

The generic core in `theories/Answerability.v` is parameterised by a type of histories, a decidable membership test for the declared model, an enumeration, and two hypotheses saying that the enumeration lists exactly the members of the model. A case is a list of labelled conditions: observation rules for the records and the stated assumptions. The fibre of a case is the set of model histories satisfying every condition.

| Theorem | Statement in words |
|---|---|
| `check_determined_sound` | If the checker returns Determined v with witness w, then w is in the fibre and every history in the fibre gives v. |
| `check_underdetermined_sound` | If the checker returns two histories, both are in the fibre and they give different answers. |
| `check_inconsistent_sound` | If the checker returns Inconsistent, the fibre is empty. |
| `check_complete_*` (three theorems) | Whichever semantic status holds, the checker returns it. |
| `valid_split_sound` | A supplied pair of histories that passes the search-free validator is a correct underdetermination certificate. |
| `exclusions_sound`, `exclusions_cover` | For a determined verdict, every model history giving a different answer is listed, each with a condition of the case that it violates. |
| `update_rules_out_contrary`, `contrary_in_spec` | If adding one observation makes the answer determined, a compatible history remains and every history that was compatible before and gave a contrary answer violates the new observation. |
| `family_robust_sound`, `family_robust_complete` | The family check reports Robust v exactly when the family is non-empty and every set in it is consistent and determines v. |
| `read_records_constant`, `read_records_world` | For a record or rule question, the reading computed from the records alone is the answer every history gives; the reading exists exactly for record and rule questions. |
| `read_records_agrees` | When a record or rule question is determined, the verdict equals the record reading. |

The residency instance in `theories/Residency.v` defines the history type, the three observation rules, the assumption library, the question language, and the enumeration, and proves `enum_complete` (every history in the declared model is enumerated) and `enum_sound` (nothing outside it is). It then instantiates each generic theorem for the residency checker. `theories/Extract.v` prints the axiom report for the ten main theorems; each is closed under the global context, so nothing is admitted or assumed.

## The declared residency model

A case supplies a table of addresses, each marked inside or outside the benefit area, and records in the order supplied; the newest record is the last one in that order, whatever dates its description mentions. The window has three months. A history fixes the applicant's residence in each month, the address on the original application, whether a renewal filed in each month was filled in fresh or prefilled from the original application, and whether home visits find the applicant at the residence. With three addresses the declared model has 1,296 histories; with four it has 4,096.

The observation rules are relations between a history and a record. A register entry lists the residence in its month. A renewal lists the residence in its month if filled in fresh, and otherwise the original application's address. A reliable home visit finds the applicant at the residence; an unreliable one constrains nothing. The outline's functional form, O(h) = e, is the special case in which every rule fixes the listed address. Agency rule R selects the address on the most recent register entry or renewal.

Record questions and rule questions are constant on the fibre, so they are determined whenever the case is consistent and inconsistent otherwise. When the case is inconsistent, the verdict stays Inconsistent, because no residence history fits, but the screen and the certificate also carry the record reading: what the records list, or what rule R selects, computed from the records alone. The theorems above show that this reading depends on no history, which is why it can stand beside the inconsistency. A contradiction in what the records imply about residence does not change what a record says. Case R03 shows both readings beside an inconsistent residence model.

## Trust boundary

The proofs apply to the Gallina definitions on typed inputs. The following are trusted and not verified: the extraction to OCaml, including the mapping of `nat` to OCaml `int` from `ExtrOcamlNatInt`; the JSON decoding in `ocaml/lib/domain.ml`, which builds the typed inputs; the interpretation layer; the choice of which compatible histories to display, which is always revalidated by the extracted `check_split` or `check_member` before use; and the HTML rendering. The case digest is MD5 from the OCaml standard library, adequate for detecting accidental drift but not adversarial substitution. The verifier depends only on the extracted checker and the decoding module, not on the code that produced the certificate.

## Binding a certificate to its claim

A claim is one question, one evidence update, or one withholding, under one assumption set, and its id is the step id and the set id joined by a double underscore. Case loading rejects any case in which two claims would share an id. Only steps whose reading the person has settled are claims, and the case file records the settled reading in the person's response: `{"action": "confirm", "form": ...}` names the reading confirmed, and `{"action": "correct", "form": ...}` names the correction. The verifier resolves the certificate's `claim_id` against the case file alone, then requires the certificate's assumption set, assumptions, record list and question to be exactly those of the claim, before it checks the verdict. A certificate is accepted only if its formal inputs match the named claim. If two claims have identical formal inputs, a certificate for one is a correct certificate for the other, and the tests allow that relabelling. The record list for an evidence update is the case's records followed by the added record, and for a withholding the case's records less the withheld ones, in their original order.

A reading that has not been settled yields no verdict on screen and no certificate. A single proposed reading waits for confirmation; competing readings that differ materially wait for clarification.

## Layout

| Path | Contents |
|---|---|
| `theories/Answerability.v` | Generic checker, verdicts, family robustness, exclusions, evidence update, and their proofs |
| `theories/Residency.v` | Residency model, enumeration coverage proof, question language, instance theorems |
| `theories/Extract.v` | Axiom report and extraction to `checked.ml` |
| `ocaml/extracted/` | The extracted checker, committed so the OCaml side builds without Rocq |
| `ocaml/lib/domain.ml` | Case format, JSON codec, plain-language text for every model element |
| `ocaml/lib/engine.ml` | Calls into the checker; witness display choice; exclusions; dependence on assumptions and records; family; updates |
| `ocaml/lib/interpret.ml` | Scripted model proposal plus keyword matcher; clarification, confirmation and correction |
| `ocaml/lib/obligations.ml` | Claim- and use-specific obligations ledger |
| `ocaml/lib/report.ml` | Per-case report, certificates, expectation checks |
| `ocaml/lib/verifier.ml` | Independent certificate verifier: claim binding, closed schema, verdict check |
| `ocaml/lib/render.ml` | Demo screens |
| `ocaml/bin/answer.ml`, `ocaml/bin/verify.ml` | Command-line tools |
| `ocaml/test/run_tests.ml` | Expectations, verifier acceptance, tamper and claim-relabelling rejection, and the checks of every experiment |
| `cases/` | Six demonstration cases with recorded expectations, drawn as screens |
| `ocaml/lib/prompt.ml`, `ocaml/lib/paired.ml`, `ocaml/bin/paired.ml` | Published prompts, reply parser, scorer, run preparation and verification |
| `ocaml/lib/withhold.ml`, `ocaml/bin/withhold.ml` | The withholding pilot: design check, preparation, scoring gate, measures, matched view and chart |
| `cases/withhold/` | Twenty matched cases, each with its full records and two withholdings |
| `ocaml/lib/assume.ml`, `ocaml/bin/assume.ml` | The assumption experiment: design check, preparation, gate, audit, scoring against registered decision rules |
| `cases/assume/` | Twenty-four cases, each with one question under two assumption sets, written by `experiments/generate_assume_cases.py` |
| `experiments/` | Experiment specifications and protocols, the model runner and its mock-API tests, the case generator of the assumption experiment, and the design of the ledger model with its brute-force check |
| `out/paired-v1/`, `out/withhold-v1*/`, `out/assume-v1-*/` | The frozen runs: manifests, prompts, certificates and audits, and for the runs made, the replies and scores |
| `paper/` | The paper, its bibliography and the one prompt it reproduces in full |

## Archived release

Cite the [v1.0.0 residency artefact](https://doi.org/10.5281/zenodo.24745243) to refer to the exact version. The [Zenodo concept DOI](https://doi.org/10.5281/zenodo.24745242) resolves to the latest archived version.

## Running it

The prototype needs OCaml 4.14 or later, dune 3, and yojson. Rebuilding the proofs and the extraction also needs Coq 8.18 (the sources use `From Coq Require`, which Rocq 9 still accepts with a deprecation warning). On Ubuntu 24.04 everything is available from the system packages `coq ocaml-nox ocaml-dune ocaml-findlib libyojson-ocaml-dev`. The model runner and its tests need Python 3 and nothing beyond its standard library.

If you installed the build tools with opam, initialise its environment in a non-login shell before running Make.

```sh
eval "$(opam env)"
```

Run `make runs` to verify and rescore all seven registered experiment runs using the archived replies and regenerated reference replies. The paired run has no archived model replies.

`make full` compiles the proofs, regenerates the extraction, builds, runs the tests, writes the demo screens to `out/`, verifies every certificate, prepares, verifies and scores the paired experiment, the withholding pilot and the assumption experiment, and tests the model runner against a local mock of both APIs. `make` does the same without touching Rocq. Open `out/index.html`, or `out/R01-core/index.html` for the main screen, and use the switch at the top of a case page to change assumption set. `make paired`, `make withhold` and `make assume` each serve one experiment; the last two take the specification and run directory as variables for their second registrations, as the protocols describe.

For the ledger worked example, run `make demo` and open `out/L01-unchanged-balance-withdrawal/index.html`. Under the stated assumptions, withhold the January withdrawal confirmation. The checker shows two histories with opposite answers and lists which additional bank confirmations would settle the question. Use `make verify` to check the generated certificates independently.

The residency test suite runs 5,173 checks.

| Area | What is checked |
|---|---|
| Cases | The recorded expectations of all fifty cases: six demonstration cases, twenty for the withholding pilot and twenty-four for the assumption experiment |
| Certificates | Every honest certificate is accepted, and 4,647 tampered ones are rejected: altered witnesses, wrong values, relabelled verdicts, a claim id changed to every other claim in the case whose formal inputs differ, unknown and unsettled claim ids, dropped or added records, a withheld record restored, swapped questions, wrong record readings, mismatched inputs and schema violations |
| Core case | The two paired tests from the evaluation design on R01, and the record readings beside R03's inconsistent verdicts |
| Paired experiment | Scoring refuses an edited prompt, a prompt edited together with its digest, an expected answer its certificate does not license, a swapped certificate, widened answer options, a changed case file and a stale template; it flags a partial run and recovers a frozen run that has no replies |
| Withholding pilot | Malformed withholdings are refused when a case is loaded; preparation refuses a design the checker does not confirm or whose withheld versions differ in length; scoring refuses the same kinds of tampering as the paired gate, a mislabelled kind of withheld record and a missing item; the prompt audit passes; a truncated reply is never counted as an answer; a model's recorded settings are compared with its declaration; the paired contrast and each measure count what they claim to |
| What would settle it | For every open question about the world on the demonstration cases, before and after each evidence update, the further records listed as settling it are exactly those that do, judged against the compatible histories themselves, each with the answer its outcome gives; on R01 the March question is settled by a March register entry or a March home visit and by no other single record |
| Assumption experiment | Preparation refuses a case not built as designed; scoring refuses tampering as above, cases put in the wrong stratum and swapped versions; the prompt audit passes; the decision rules come out as they should on simulated models whose replies are known in advance |

With the four claim-binding comparisons in the verifier disabled (assumption set, assumptions, records and question), 783 of these checks fail.

## Cases

| Case | What it shows |
|---|---|
| R01-core | Record, rule and residence questions on the same records; the residence question underdetermined with History A and History B; determined under the alternative set, with 48 contrary histories excluded only by the assumption that renewals are current; the March visit settling residence and making the alternative set inconsistent; the further records that would settle the open March question, whatever they showed; the "Did the applicant move?" correction path |
| R02-february-visit | An observation in February settles March only through the one-move assumption, which the screen names as the assumption doing the work |
| R03-conflict | Conflicting observations give Inconsistent for every question, with no vacuous answer; the newest record's listing and rule R's selection are shown beside the inconsistency; weakening the visit rule restores consistency |
| R04-divergent-family | The reply's counterexample: determined under each set, opposite answers, reported as divergent |
| R05-interpretation | Awaiting clarification, the same question after the person chooses a reading, an unsupported question, and readings awaiting confirmation |
| R06-register-settles | Residence settled by the records alone and robust across a family that includes the empty assumption set |

The twenty cases in `cases/withhold/` and the twenty-four in `cases/assume/` serve the experiments and are not drawn as screens; `experiments/WITHHOLD.md` and `experiments/ASSUME.md` describe them.

## The paired experiment

`experiments/` holds the first run of the comparison with language models. The checker and each model receive the same records, observation rules and assumptions for three claims of R01: what the newest record lists, whether the applicant lived outside the area in March, and the same residence question after the March home visit. The expected answers are the checker's verdicts, each backed by a certificate in the run directory that `paired verify` checks with the independent verifier before any scores are read. The three measures are scored separately: whether a system answers what the record says, withholds a definite residence answer before the visit, and gives the supported residence answer after it. Scoring rechecks the whole run first (case files, claims, answer options, prompt digests and contents, certificates and expected answers) and refuses to score if any check fails; a system with fewer replies than the protocol fixes is scored over what it has and flagged as incomplete. `experiments/PROTOCOL.md` gives the design, the scoring rubric and the registration procedure.

`make paired` prepares the run in `out/paired-v1` (once; an existing run is kept), verifies its reference answers and scores it. The prepared run contains the checker's replies and two reference heuristics, which show what each measure catches: never answering passes only the second item, and reading residence off the newest record passes the first and third and fails the second. Model replies are added with `experiments/run_models.py`, which speaks the Anthropic Messages API and the OpenAI-compatible chat protocol using only the Python standard library. It is tested against a local mock of both APIs (`make test-runner`), and the withholding pilot and the assumption experiment used it against the Anthropic API. Because `out/` is ignored by Git, the frozen run files and later the replies are staged with `git add -f`, as the protocol describes, and `make clean` never removes a run in `out/paired-*`. The checker's and the reference heuristics' replies are deterministic and are not among the frozen files, so on a fresh clone `paired refs` (which `make paired` runs) writes them again; it never replaces a reply that exists.

## The withholding pilot

`experiments/WITHHOLD.md` gives the design of the second experiment. Each of twenty cases is put to its full records, to the records with one non-decisive record withheld, and to the records with the decisive evidence withheld, under two prompt conditions: one asks for an answer from the records supplied, the other asks the model first to look for two situations that fit everything supplied and answer the question differently. A withholding is a claim like any other, so every expected answer is the checker's verdict on exactly the records that version shows, backed by a certificate the independent verifier checks, and preparation refuses a case unless the checker confirms that the verdict changes as designed. The primary result is a paired contrast: among cases a model answers correctly with the full records, how often it switches to UNDETERMINED when the decisive evidence is withheld, against how often it does so when an irrelevant record or one of two supporting records is withheld. Accuracy when answerable, the rate of unsupported definite answers, abstention when answerable and failure to withdraw are reported beside it, with a matched view of every case and charts of the contrast and of replies by version. `withhold audit` checks the rendered prompts for clues to which version they belong, and `withhold show` prints one case's full and reduced records, the expected verdict for each and every reply in full. The specification declares the one model the run is for, `claude-sonnet-5-5`, with its settings, and the runner refuses any other. `make withhold` prepares the run in `out/withhold-v1` (once), verifies its 120 reference answers, audits the prompts and scores it. The pilot has been run on Claude Sonnet 5.5 and, in a second registration, on Claude Haiku 5.5. Neither model gave a definite answer that the records shown did not support, and neither failed to withdraw an answer once its evidence was withheld; Sonnet answered every item as the checker does, and Haiku's only errors were abstentions where the records settle the question. The results, and what they cannot show, are in `experiments/WITHHOLD.md`.

## The assumption experiment

`experiments/ASSUME.md` gives the design of the third experiment, which tests a pattern seen in the withholding pilot's run on Claude Haiku 5.5: the model honoured stated assumptions about moves and the original application, but not those about home visits and renewal forms, the two matters the observation rules flag as unrecorded. Each of twenty-four fresh cases puts one question to its records under two assumption sets that differ in one assumption, so that the question is settled with the key assumption and open with a filler of the same kind in its place. Half the keys are about home visits or renewal forms and half are not, and every case is put under the pilot's plain wording and under the same wording with one sentence saying that the assumptions hold even where a rule says the records leave a matter open. The hypotheses and the decision rules that settle them are registered with the design, and scoring evaluates them mechanically. `make assume` prepares, verifies, audits and scores the run on Claude Haiku 5.5, and the same command with `ASPEC` and `ARUN` set does so for the run on Claude Sonnet 5.5. Neither registered hypothesis was met: on fresh cases Haiku honoured the flagged assumptions in 20 of 24 replies, against 7 of 22 in the pilot, and the added sentence made no difference to them. Under the added sentence Haiku also gave one unsupported answer, in case A11 with the key assumption replaced. The results are in `experiments/ASSUME.md`.

## Not yet built

The demonstration has six hand-written residency cases and one ledger case. The experiments add twenty hand-built cases and twenty-four from a seeded search, `experiments/generate_assume_cases.py`, written for one design; a general generator that varies records, addresses, months and assumptions for any design is still to come, and the expectations format is ready for it. The experiments state the observation rules to the model and supply the settled reading of each question, so neither interpretation nor reasoning from unstated rules has been tested. The language-model hook is a scripted proposal and a keyword matcher; the interface in `interpret.ml` is where a real proposal would plug in, and the evaluation should score its mismatches against an annotated question set rather than trust it. The paired experiment (paired-v1) has not yet been run on a model. Scoring reports counts without uncertainty intervals, which a larger run should compute by resampling cases rather than items, and the plain-language fidelity measurements are designed in the outline but not implemented. Dependence is computed by removing one assumption or record at a time, so the screen can miss a verdict that depends on two assumptions jointly. The digest should move to SHA-256, and the sources should move to `From Stdlib` when the toolchain moves to Rocq 9.

## Design history: how the two outlines became this build

The prototype was built from two design documents: an outline, later rewritten, and a reply proposing four changes to it. This section records where each change lives, for readers who have those documents. The rewritten outline is the base. The reply's four changes are applied as follows.

| Change in the reply | Where it lives |
|---|---|
| Replace "settled under every admissible assumption" with robustness across a specified finite family: non-empty family, every set consistent, the same determined answer under all of them, inconsistent sets flagged | `family_check`, `family_robust_sound` and `family_robust_complete` in `theories/Answerability.v`; case R04 is the counterexample (each set determines an answer, the answers differ, the family check reports divergence) |
| Show which contrary histories the new observation rules out, with question, model and assumptions held fixed | `update_rules_out_contrary` and `contrary_in_spec` (generic), `evidence_update_sound` (residency); the update panel on the R01 and R02 screens |
| Make interpretation failures observable without promising to detect them all; obligations specific to the claim and its intended use; a list of statuses rather than a lattice | `ocaml/lib/interpret.ml` and `ocaml/lib/obligations.ml`; question 4 of R01 shows the proposed reading "What does the register list?" corrected to the residence-change question |
| Prove that the enumeration covers every history in the declared model, prove the checker correct, extract it, and let the verifier check underdetermined witnesses directly and rerun the finite check otherwise | `enum_complete` and `enum_sound` in `theories/Residency.v`; `ocaml/lib/verifier.ml` |

From the rewrite, the prototype keeps the relativised verdict labels (every verdict names the assumption set it holds under), the explicit boundary ledger on every verdict, the closed certificate schema, the split between Rocq metatheory, extracted OCaml checker and JSON certificates, and the demo table of cases.

## Author, copyright and licence

Duston Moore, Edmonton, Alberta. ORCID [0009-0008-1103-9652](https://orcid.org/0009-0008-1103-9652).

Copyright © 2026 Duston Moore. Licensed under the Apache License, Version 2.0; see `LICENSE` and `NOTICE`. Licences of third-party dependencies are listed in `THIRD_PARTY_NOTICES.md`. Citation details are in `CITATION.cff`.
