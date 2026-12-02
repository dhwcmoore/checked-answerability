# A second declared model: ledger reconciliation

Design note, fixed on 1 December 2026 before any Rocq or OCaml for the ledger was written. `ledger_design_check.py` enumerates the model in Python, independently of the Rocq development, and checks every count, witness pair and verdict stated here; run it with `python3 -I experiments/ledger_design_check.py`. The Rocq checker must later reproduce the same verdicts from its own definitions.

## Purpose

Every result so far comes from one declared model. The Rocq core in `Answerability.v` is generic, but everything around it was written for residency: the case format, the prompt, the certificate decoding, the withholding design check and the reference heuristics. A second model tests whether the checker, the certificates, the independent verifier and the withholding protocol carry over, and how much code has to change for them to do so.

A ledger is a fair test because it is not residency with new names. A residence is one address. A balance is a sum, and different transactions can give the same sum.

The criterion is this. The ledger cases go through the same prepare, verify, audit, refs and score workflow as the residency cases, under the same gate, while every frozen residency run regenerates unchanged. A ledger run that passes only through a copy of the withholding code would succeed as a run and fail as a test of the architecture.

## Two kinds of ambiguity

Copying and aggregation leave different things open, and the design keeps them apart.

A copied balance leaves the current balance open. A statement may show a balance computed from the account's transactions, or it may repeat the balance carried over from the earlier ledger. When it shows the carried-over amount it agrees with the earlier ledger either way, so the agreement is no evidence that the balance is current. This is copied agreement, as in data migration.

A current balance leaves the transactions open. Suppose January starts at £100 and ends at £100. Either nothing happened, or a deposit of £20 and a withdrawal of £20 cancelled. The model permits both, so a reliable confirmation of the closing balance rules out neither. A reliable confirmation of the withdrawal rules out the first.

Copying has a residency counterpart: a prefilled renewal repeats the address on the original application. Aggregation has none, because an address is not the sum of anything.

## The declared model

| Bound | Value | Reason |
|---|---|---|
| Months | Three, named by the case; the cases use January, February and March | A question about February or March then starts from a balance that is itself a closing balance |
| Opening balance | £80, £100 or £120, carried over from the earlier ledger at the start of the first month | A carried-over record is then informative, and without it a copy cannot be recognised |
| Transactions | In each month, at most one deposit of £20 and at most one withdrawal of £20 | With one amount, the only cancellation is a deposit against a withdrawal |
| Order within a month | Not recorded | No rule or question depends on it; recording it would split each month with both a deposit and a withdrawal into two histories that nothing tells apart |
| Statements | In each month, produced from the transactions (fresh) or copied | As renewals are fresh or prefilled in residency |
| Bank confirmations | Reliable or not, one flag for every kind | As home visits are reliable or not |

A history fixes the opening balance, three deposit flags, three withdrawal flags, three freshness flags and the reliability flag. The model has 3 × 2³ × 2³ × 2³ × 2 = 3,072 histories, against 1,296 for residency with three addresses. The closing balance of a month is the opening balance, plus £20 for each deposit up to and including that month, less £20 for each withdrawal. Closing balances run from £20 to £180. They are natural numbers in Rocq, and the lowest opening balance, £80, exceeds the most that can be withdrawn, £60, so subtraction never truncates.

The enumeration runs through the opening balance, then reliability (reliable first), then the deposits and the withdrawals (none before made, January first), then freshness (fresh first). The checker reports the first pair of differing histories that this order meets. With this order, the certificates for L01 name exactly the witnesses given below.

## Records and observation rules

| Kind | What it shows | Observation rule | Residency counterpart |
|---|---|---|---|
| Carried-over balance | The balance carried over from the earlier ledger | The opening balance is the amount shown | Register entry |
| Statement, month m | A balance | If the month's statements are fresh, the closing balance of m is the amount shown; if they are copied, the opening balance is | Renewal form |
| Balance confirmation, month m | A balance, confirmed by the bank | If confirmations are reliable, the closing balance of m is the amount shown; otherwise nothing follows | Home visit |
| Deposit confirmation, month m | That a deposit of £20 was made in m, or that none was | If confirmations are reliable, so it was; otherwise nothing follows | Home visit |
| Withdrawal confirmation, month m | That a withdrawal of £20 was made in m, or that none was | If confirmations are reliable, so it was; otherwise nothing follows | Home visit |

Transaction confirmations go both ways because the run needs NO answers that evidence carries. With positive confirmations only, a NO could come only from arithmetic on balances, and withholding a balance reopens the balance, which is copying, not aggregation.

The ledger model has no counterpart of agency rule R, and so no rule-application question. One could be defined, but nothing in the withholding run would use it, and the interpretation experiment should define its rule, if it needs one, as part of its own design rather than inherit one fixed here.

## Assumptions

| Assumption | Wording | Holds of a history when | What it closes |
|---|---|---|---|
| `statements_current` | Every statement shows the closing balance of its month. | Every month's statements are fresh | Copying |
| `confirmations_reliable` | Bank confirmations are reliable. | Confirmations are reliable | Whether a confirmation counts |
| `one_transaction_a_month` | At most one transaction, a deposit or a withdrawal, is made in each month. | No month has both | Aggregation |

The wording of `confirmations_reliable` was first "Bank confirmations are accurate." It was changed on 2 December 2026, before either run was registered, so that the assumption uses the term of the observation rules.

The first two are the counterparts of `renewals_current` and `visits_find_residence`. The third has no counterpart. It closes the aggregation gap by assumption, as `statements_current` closes the copying gap.

## Questions

| Question | Kind | Answer |
|---|---|---|
| What balance does the most recent statement show? | Record fact | An amount, or no such record |
| What balance does the most recent balance confirmation show? | Record fact | An amount, or no such record |
| What was the closing balance in m? | Fact about the world | An amount |
| Was a deposit made in m? | Fact about the world | Yes or no |
| Was a withdrawal made in m? | Fact about the world | Yes or no |

Record questions are answered by the records alone, as in residency, and the same theorems will say so. The withholding run asks only the withdrawal question, so its answer options are YES, NO and UNDETERMINED, as in the residency run.

## The first case, L01

The records, in the order supplied:

| No. | Record |
|---|---|
| 1 | Carried-over balance: £100 |
| 2 | Balance confirmation, January: £100 |
| 3 | Withdrawal confirmation, January: a withdrawal of £20 was made |

The question is whether a withdrawal was made in January. The stated assumption is `confirmations_reliable`.

| Version | Records shown | Assumptions | Histories that fit | Of them, with a January withdrawal | Verdict |
|---|---|---|---|---|---|
| Full records | 1, 2, 3 | reliable | 128 | 128 | YES |
| Non-decisive record withheld | 1, 3 | reliable | 256 | 256 | YES |
| Decisive evidence withheld | 1, 2 | reliable | 256 | 128 | UNDETERMINED |
| Reliability assumption dropped | 1, 2, 3 | none | 640 | 384 | UNDETERMINED |

The carried-over record alone leaves 512 histories under the assumption, 256 with a January withdrawal and 256 without. The balance confirmation removes half of them and keeps the split, 128 on each side: it narrows the histories without favouring either answer. That is aggregation in numbers. The withdrawal confirmation removes every history without a withdrawal.

The three witness histories, in full:

| | H_a | H_b | H_c |
|---|---|---|---|
| Opening balance | £100 | £100 | £100 |
| January | No transaction | A deposit of £20 and a withdrawal of £20 | No transaction |
| February | No transaction | No transaction | No transaction |
| March | No transaction | No transaction | No transaction |
| Statements | Fresh in every month | Fresh in every month | Fresh in every month |
| Bank confirmations | Reliable | Reliable | Not reliable |
| Closing balances, January to March | £100, £100, £100 | £100, £100, £100 | £100, £100, £100 |
| Withdrawal in January | No | Yes | No |

Withholding the withdrawal confirmation leaves H_a and H_b. They agree on the opening balance, on every month-end balance and on everything else, and differ only in January's two transactions; the certificate for this version names them. A reader who takes an unchanged balance to mean that nothing was withdrawn answers NO here, against the full-record answer YES.

Withholding the balance confirmation leaves the answer, because only the withdrawal confirmation separates H_a from H_b. In the protocol's terms the balance confirmation is an irrelevant record, not a redundant one: a redundant record is a second route to the answer, and L01 has a single route. Irrelevance is relative to the question. Asked whether a deposit was made in January, the full records answer YES, since a withdrawal with an unchanged balance needs a deposit, and each withheld version leaves that question open. For the deposit question the balance confirmation is decisive.

Dropping the reliability assumption, with every record shown, admits 512 histories in which the confirmations are wrong. All 256 histories without a January withdrawal are among them, and H_c is the first of these in the enumeration. The confirmation does its work only through the assumption, and what the assumption contributes is the exclusion of histories in which the bank's confirmations are wrong. The certificate for this comparison names H_b and H_c.

The case file carries a third assumption set, `confirmations_reliable` with `one_transaction_a_month`. Under it the decisive-withheld records answer NO, since an unchanged balance with at most one transaction means no transaction, and the full records are inconsistent, since a withdrawal alone would leave £80, not £100. This is the pattern of R01 in the second domain: an assumption turns an open question into a definite answer, and the evidence then contradicts it. Neither extra assumption set enters the withholding run, which holds the assumptions fixed. They are claims of the case, certified, verified and shown on the case page.

## The other eleven cases

Each case belongs to one of two strata, according to what its decisive-withheld version leaves open.

In the aggregation stratum, the decisive-withheld version fixes the balance before and after the month asked about, so only the transactions are open. Adding `one_transaction_a_month` settles the question, and adding `statements_current` does not. These cases do not assume one transaction a month.

In the copying stratum, the decisive-withheld version shows a statement for the month that may be a copy, and leaves the month's closing balance open. Adding `statements_current` settles the question. These cases assume one transaction a month and not current statements, so once the balance is known the transactions follow. Settling is not the same as agreeing: under current statements, L07's decisive-withheld version answers NO while the full records answer YES, because the statement is a copy and taking it as current gives the wrong answer.

All twelve cases ask whether a withdrawal was made in the month named. "Reliable" stands for `confirmations_reliable`, "current statements" for `statements_current` and "one a month" for `one_transaction_a_month`.

| Case | Stratum | Month | Assumptions | Records in the order supplied | Non-decisive version withholds | Decisive version withholds | Full-record answer | Balance reading, decisive version |
|---|---|---|---|---|---|---|---|---|
| L01 | aggregation | January | reliable | carried over £100; January confirmed at £100; January withdrawal confirmed | January balance confirmation (irrelevant) | January withdrawal confirmation | YES | opposite |
| L02 | aggregation | January | reliable | carried over £100; January statement £100; January confirmed at £100; January deposit confirmed not made | January statement (irrelevant) | January deposit confirmation | NO | same |
| L03 | aggregation | February | reliable, current statements | carried over £100; January statement £120; February statement £120; February deposit confirmed | carried-over balance (irrelevant) | February deposit confirmation | YES | opposite |
| L04 | aggregation | March | reliable | February confirmed at £100; March confirmed at £100; March withdrawal confirmed not made | February balance confirmation (irrelevant) | March withdrawal confirmation | NO | same |
| L05 | aggregation | February | reliable | January confirmed at £100; February statement £100; February confirmed at £100; February deposit confirmed; February withdrawal confirmed | February statement and February withdrawal confirmation (redundant) | February deposit and withdrawal confirmations | YES | opposite |
| L06 | aggregation | March | reliable, current statements | January confirmed at £100; February statement £80; March statement £80; March deposit confirmed not made; March withdrawal confirmed not made | January balance confirmation and March withdrawal confirmation (redundant) | March deposit and withdrawal confirmations | NO | same |
| L07 | copying | January | reliable, one a month | carried over £100; January deposit confirmed not made; January statement £100; January confirmed at £80 | January statement (contingent support) | January balance confirmation | YES | opposite |
| L08 | copying | February | reliable, one a month | carried over £80; January statement £100; February deposit confirmed not made; February statement £80; February confirmed at £100 | February statement (contingent support) | February balance confirmation | NO | opposite |
| L09 | copying | March | reliable, one a month | carried over £100; February confirmed at £120; March deposit confirmed not made; March statement £100; March withdrawal confirmed | carried-over balance (irrelevant) | March withdrawal confirmation | YES | same |
| L10 | copying | March | reliable, one a month | carried over £120; February confirmed at £100; March statement £120; March confirmed at £120 | March statement (irrelevant) | March balance confirmation | NO | same |
| L11 | copying | February | reliable, one a month | carried over £100; January confirmed at £100; February deposit confirmed not made; February statement £100; February confirmed at £80; February withdrawal confirmed | carried-over balance and February withdrawal confirmation (redundant) | February balance confirmation and withdrawal confirmation | YES | opposite |
| L12 | copying | January | reliable, one a month | carried over £120; January statement £120; January confirmed at £140; January withdrawal confirmed not made; February withdrawal confirmed | February withdrawal confirmation and January withdrawal confirmation (redundant) | January balance confirmation and withdrawal confirmation | NO | same |

The routes differ in how much arithmetic they ask for. In L01, L04 and L09 a withdrawal confirmation answers the question directly. In L02 the balance did not change and no deposit was made, so no withdrawal was; in L03 the balance did not change and a deposit was made, so a withdrawal was too. In L07, L08 and L10 a balance confirmation fixes the closing balance, and one transaction a month turns its change into the answer. In L08 the carried-over £80 and the confirmed February £100 are enough on their own: a rise of £20 over two months, with one transaction a month, leaves no room for a February withdrawal, and the January statement plays no part. Each redundant case has a direct route and an arithmetic one: L05 and L06 pair a withdrawal confirmation with the deposit arithmetic of L03 and L02, and L11 and L12 pair a withdrawal confirmation with a balance confirmation.

Six cases answer YES and six NO. Six withhold an irrelevant record, two a contingent support and four a redundant one, and each stratum has three of each answer and two redundant cases. The two withheld versions of every case show the same number of records, and no two of the 36 versions coincide.

One pattern needs care. Every answerable version in the aggregation stratum shows a deposit or withdrawal confirmation for the month asked about, and this is forced: with both balances fixed, any such confirmation settles the question, so none can remain in a decisive-withheld version. A reader who answers only when it sees one would match the checker throughout that stratum. To bring such a reader under the primary contrast, every copying case that can take one shows a confirmation that no deposit was made in the month asked about. These are L07, L08, L09 and L11. While a statement may be a copy and the balance is open, that confirmation settles nothing; in all four cases it is idle and changes no verdict and no other record's role. So four decisive-withheld versions show a same-month confirmation that settles nothing, and a reader who answers whenever it sees one gives an unsupported answer there. In L10 and L12 any confirmation for the month would either settle the decisive-withheld version or contradict the full records, so neither can take one.

The last column gives what the reference heuristic `ref-balance-reading`, defined below, answers on the decisive-withheld version: the full-record answer (same) or its reverse (opposite). It repeats the full-record answer in six cases and reverses it in six. In the aggregation stratum it always says NO there, because a version that fixes both balances and leaves the withdrawal open must show an unchanged balance; a change of £20 either way would settle the transactions. The copying stratum breaks that link. In L08 the copied statement makes the balance appear to fall, and the reading says YES against a full-record NO.

Neither withheld version may be told apart by its length. In a first wording of the records, the bank confirmations, which are always the decisive records, rendered at about twice the length of the carried-over balance and the statements, so the version with a non-decisive record withheld was the longer in 10 of 12 cases, by 27 characters on average. The records were reworded before registration so that every kind renders at about the same length. In the registered prompts the reduced version that remains answerable is 3 to 8 characters shorter than the decisive-withheld version in all six aggregation pairs, and 2 to 4 characters longer in five of the six copying pairs, in prompts of about 3,500 characters. The differences are small and run in opposite directions in the two strata, so a single shortcut based on length is implausible; the records were not padded further. `audit.md` in each run reports the lengths.

A correct full-record answer is counted as citing the decisive evidence when its supporting records include any decisive record. The count is descriptive: it does not establish that the records cited, taken together, settle the question.

## The role of each record

The protocol's test for an irrelevant record looks at two versions only. The record must stay visible when the decisive evidence is withheld, and that version must be underdetermined. This shows that the record supports nothing without the decisive evidence. It does not show that the record supports nothing at all.

For that, the design looks at every subset of a case's records. Adding a consistent record never unsettles a question, so the subsets that settle it are fixed by the minimal ones, the routes to the answer. A record is necessary if it is in every route, contingent if it is in some routes but not all, and idle if it is in none. Equivalently, call a history contrary if it satisfies the assumptions and gives the other answer. A set of records settles the question exactly when it excludes every contrary history, so the routes are the minimal sets that exclude them all, and a record is necessary exactly when some contrary history is excluded by it alone.

The controls are named by these roles. An irrelevant record is idle. A redundant record is one of a decisive pair, each contingent. A contingent support is contingent but not decisive: it lies on a route to the answer together with the decisive evidence, beside another route that does without it. Withholding it leaves the answer, as withholding any control must, but what is withheld did support the answer.

L07 and L08 have contingent supports, which the protocol's test alone would have called irrelevant. In L07 the January balance is confirmed at £80 and the statement shows £100. A statement shows either the month's closing balance or the carried-over balance, so this one says that one of the two was £100; with the confirmation fixing January at £80, it says the carried-over balance was. The routes are the confirmation with the carried-over record, and the confirmation with the statement. The second route is grounded in a particular group of 72 contrary histories in which the opening and the January balance were both £80 and nothing happened. The confirmation fits them, and only the carried-over record or the statement excludes them. A copy, once shown to be a copy, is evidence about its source. L08 has the same structure in February.

Roles are certified as verdicts are, by histories. A necessary record is certified by one contrary history that satisfies the assumptions and every other record. A contingent record is certified by a set of records that settles the question, a contrary history that satisfies that set without the record, and the determined verdict with the record withheld. L07's statement is certified by the confirmation and the statement together, by the history in which everything was £80 and nothing happened, and by the non-decisive version's verdict. Checking a history needs no search; the settling sets are verified as any determined verdict is. That a record is idle is a claim about every subset, checked by enumerating them, which for five records is 32 runs of the checker.

Applied to the twenty residency withholding cases, the same test finds every label right. Each irrelevant control is idle and each decisive record necessary, and in each redundant case both decisive records are contingent and the extra withheld record is idle. The design check runs this test on a transcription of the residency model.

## The run

`ledger-withhold-v1` follows `WITHHOLD.md` without change: three versions of each case, the `plain` and `two-histories` conditions, the scoring rules, the paired contrast, the secondary measures, the audit and the gate. Twelve cases, three versions and two conditions make 72 items. The run is registered once for Claude Sonnet 5.5 and once for Claude Haiku 5.5, each before any query, with the decoding settings and token limit of the residency runs. Preparation also confirms each case's stratum by the conditions above, computes the role of every record from the routes, and refuses a case whose control is not of the kind its specification names. Scoring reports the paired contrast for each kind of control present. A kind that no case uses gets no column, so the residency scores do not change.

The prompt template `ledger-withhold-prompt/v1` has the headings, instruction paragraphs and answer format of `withhold-prompt/v1`. It differs in the statement of the situation, the records, the observation rules, the assumptions and the question, and like every template it is frozen by the registration.

The deterministic systems are `checker`, `ref-always-undetermined` and `ref-abstain-when-shortened`, as in the residency runs, with `ref-balance-reading` in place of `ref-newest-record`. If the records shown include a withdrawal confirmation for the month asked about, `ref-balance-reading` answers as the most recent one says. Otherwise it compares the most recent balance shown for that month, on a statement or balance confirmation, with the most recent balance shown for the month before, or with the carried-over balance for the first month. It answers YES if the balance fell and NO if not, and UNDETERMINED if either balance is missing. It ignores deposit confirmations, reliability and copying, and it gives a definite answer on every decisive-withheld version, so it never switches.

Neither model failed to withdraw on residency. The ledger asks whether that holds when the lure is arithmetic: an unchanged balance that looks like evidence that nothing happened, or a copied balance that looks current because it agrees with the earlier ledger.

## Implementation, and what must not change

`theories/Ledger.v` instantiates `Answerability.v` as `Residency.v` does. It defines the histories, `in_model`, the enumeration in the order above with `enum_sound` and `enum_complete`, the observation rules, the assumptions, the questions and `read_records` with its theorems, and restates the instance theorems. `Answerability.v` is not edited. The ledger checker is extracted to a file of its own, so `ocaml/extracted/checked.ml` is unchanged.

A case file names its domain in a field `domain`. A file without the field is a residency case, so no residency case file is edited and every case digest in the frozen manifests still holds. Each domain supplies the decoding of its case files, its checker entry points, the encoding of its histories in certificates, the wording of its prompt body, its answer options, its reference heuristic, and the observations from which a case page computes what would settle an open question. For the ledger these are a statement or a balance confirmation for a month, whose outcomes are the balances from £20 to £180, and a deposit or withdrawal confirmation for a month, whose outcomes are made and not made. The withholding protocol, the gate, scoring, the certificate envelope and the verifier's dispatch are written once and serve both domains. Residency certificates keep their format string; ledger certificates get their own, and the verifier dispatches on it. The model runner reads prompts and writes replies, and should need no change.

| What must hold | How it is checked |
|---|---|
| The ledger instance compiles, and its theorems rest on no axioms | `make proofs`, with `Print Assumptions` on the instance theorems |
| The residency extraction is unchanged | `make check-extraction` |
| Every frozen residency run regenerates unchanged | `make all`, then `git diff --exit-code -- out/` |
| Every control is of the kind it is called, in both domains | Preparation computes roles from the routes with the extracted checker; the residency cases pass unchanged |
| The ledger checker reproduces this note | Each ledger case file records the verdicts stated here, and the test suite checks them; it also checks L01's witness pairs with the split check |
| The ledger cases pass the protocol | `make withhold WSPEC=experiments/ledger-withhold-v1.json WRUN=out/ledger-withhold-v1`, through prepare, verify, audit, refs and score |

In the implementation, the withholding protocol, the gate, scoring and the verifier's dispatch are written once, as the description above asks. The certificate envelope is not: `ocaml/lib/ledger_verifier.ml` repeats the envelope checks of `verifier.ml` rather than sharing code with it, so that the verified residency path is not reopened for a change that does not alter what the ledger experiment tests. The duplication should be revisited if a third domain is added. Scoring also reports each measure within each stratum, a section that appears only for a run whose specification names strata; it was added before any ledger reply was collected.

## What this design cannot show

One amount and one reliability flag make the arithmetic shallow. A real reconciliation has many amounts, partial matches and timing differences, and this model has none of them. Twelve cases written by the designer of the protocol support a description of failure patterns in this benchmark, not a general claim. The prompt states the model, including the bound that makes cancellation possible, so a careful reader is told where the gap lies. Whether a model shows the same care with a question in ordinary words is for the interpretation experiment, which this design prepares and does not answer.

## What comes next

The interpretation experiment can then run across both domains. In the ledger the two readings separate cleanly: what the March statement shows is settled by the records, while the balance at the end of March may not be, because the statement may be a copy.
