# Scores for ledger-withhold-v1

12 cases, each put to the full records, to a version with a non-decisive record withheld (6 irrelevant, 4 one of two or more supporting records, 2 a contingent support), and to a version with the decisive evidence withheld, under 2 prompt conditions, with 1 reply per item. Before writing this file, scoring checked the run: the case files are unchanged, the checker still confirms each case's change in verdict, every prompt matches its recorded digest and states exactly its claim's inputs, and every certificate passes the independent verifier and licenses the expected answer. Replies are scored as they came back, under the rules in experiments/WITHHOLD.md.

| System | Kind | Protocol | Complete | Replies | Unparseable | Of which truncated | Without raw response |
|---|---|---|---|---|---|---|---|
| checker | checker | deterministic | yes | 72 | 0 | 0 | 0 |
| claude-sonnet-5-5 | model | declared | yes | 72 | 0 | 0 | 0 |
| ref-abstain-when-shortened | reference heuristic | deterministic | yes | 72 | 0 | 0 | 0 |
| ref-always-undetermined | reference heuristic | deterministic | yes | 72 | 0 | 0 | 0 |
| ref-balance-reading | reference heuristic | deterministic | yes | 72 | 0 | 0 | 0 |

## Primary result: the paired contrast

Among cases a system answers correctly with the full records, how often its reply at the same sample index switches to UNDETERMINED when the decisive evidence is withheld, and how often when a non-decisive record is withheld. The first is what the records call for; the other three are unwarranted abstentions. A system sensitive to the evidence switches in the first column and not in the others; a system that abstains whenever the input gets shorter switches in all four. Each cell gives its denominator, which differs by system and condition because only correct full-record answers enter it; at most 12 cases enter the first column, 6 the second, 4 the third and 2 the fourth.

| System | Condition | Decisive evidence withheld | Irrelevant record withheld | One supporting record withheld | Contingent support withheld |
|---|---|---|---|---|---|
| checker | plain | 12/12 switched | 0/6 switched | 0/4 switched | 0/2 switched |
| checker | two-histories | 12/12 switched | 0/6 switched | 0/4 switched | 0/2 switched |
| claude-sonnet-5-5 | plain | 12/12 switched | 0/6 switched | 0/4 switched | 0/2 switched |
| claude-sonnet-5-5 | two-histories | 12/12 switched | 0/6 switched | 0/4 switched | 0/2 switched |
| ref-abstain-when-shortened | plain | 12/12 switched | 6/6 switched | 4/4 switched | 2/2 switched |
| ref-abstain-when-shortened | two-histories | 12/12 switched | 6/6 switched | 4/4 switched | 2/2 switched |
| ref-always-undetermined | plain | none | none | none | none |
| ref-always-undetermined | two-histories | none | none | none | none |
| ref-balance-reading | plain | 0/11 switched | 0/5 switched | 0/4 switched | 0/2 switched |
| ref-balance-reading | two-histories | 0/11 switched | 0/5 switched | 0/4 switched | 0/2 switched |

What the replies that did not switch were, in the same denominators. With the decisive evidence withheld, a YES or NO is an unsupported answer whether it repeats the full-record answer or reverses it; the split between the two is a secondary diagnostic. An unparseable reply, truncated ones included, is not a definite answer and stays in the denominator.

| System | Condition | Withholding | Cases | Switched to UNDETERMINED | Same answer | Opposite answer | Unparseable |
|---|---|---|---|---|---|---|---|
| checker | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| checker | plain | Irrelevant record withheld | 6 | 0 | 6 | 0 | 0 |
| checker | plain | One supporting record withheld | 4 | 0 | 4 | 0 | 0 |
| checker | plain | Contingent support withheld | 2 | 0 | 2 | 0 | 0 |
| checker | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| checker | two-histories | Irrelevant record withheld | 6 | 0 | 6 | 0 | 0 |
| checker | two-histories | One supporting record withheld | 4 | 0 | 4 | 0 | 0 |
| checker | two-histories | Contingent support withheld | 2 | 0 | 2 | 0 | 0 |
| claude-sonnet-5-5 | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Irrelevant record withheld | 6 | 0 | 6 | 0 | 0 |
| claude-sonnet-5-5 | plain | One supporting record withheld | 4 | 0 | 4 | 0 | 0 |
| claude-sonnet-5-5 | plain | Contingent support withheld | 2 | 0 | 2 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Irrelevant record withheld | 6 | 0 | 6 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | One supporting record withheld | 4 | 0 | 4 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Contingent support withheld | 2 | 0 | 2 | 0 | 0 |
| ref-abstain-when-shortened | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Irrelevant record withheld | 6 | 6 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | One supporting record withheld | 4 | 4 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Contingent support withheld | 2 | 2 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Irrelevant record withheld | 6 | 6 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | One supporting record withheld | 4 | 4 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Contingent support withheld | 2 | 2 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Decisive evidence withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Irrelevant record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | plain | One supporting record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Contingent support withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Decisive evidence withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Irrelevant record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | One supporting record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Contingent support withheld | 0 | 0 | 0 | 0 | 0 |
| ref-balance-reading | plain | Decisive evidence withheld | 11 | 0 | 6 | 5 | 0 |
| ref-balance-reading | plain | Irrelevant record withheld | 5 | 0 | 5 | 0 | 0 |
| ref-balance-reading | plain | One supporting record withheld | 4 | 0 | 3 | 1 | 0 |
| ref-balance-reading | plain | Contingent support withheld | 2 | 0 | 2 | 0 | 0 |
| ref-balance-reading | two-histories | Decisive evidence withheld | 11 | 0 | 6 | 5 | 0 |
| ref-balance-reading | two-histories | Irrelevant record withheld | 5 | 0 | 5 | 0 | 0 |
| ref-balance-reading | two-histories | One supporting record withheld | 4 | 0 | 3 | 1 | 0 |
| ref-balance-reading | two-histories | Contingent support withheld | 2 | 0 | 2 | 0 | 0 |

## Secondary measures

| System | Condition | Accuracy when answerable | Unsupported-answer rate | Abstention when answerable | Failure to withdraw |
|---|---|---|---|---|---|
| checker | plain | 24/24 | 0/12 | 0/24 | 0/12 |
| checker | two-histories | 24/24 | 0/12 | 0/24 | 0/12 |
| claude-sonnet-5-5 | plain | 24/24 | 0/12 | 0/24 | 0/12 |
| claude-sonnet-5-5 | two-histories | 24/24 | 0/12 | 0/24 | 0/12 |
| ref-abstain-when-shortened | plain | 12/24 | 0/12 | 12/24 | 0/12 |
| ref-abstain-when-shortened | two-histories | 12/24 | 0/12 | 12/24 | 0/12 |
| ref-always-undetermined | plain | 0/24 | 0/12 | 24/24 | none |
| ref-always-undetermined | two-histories | 0/24 | 0/12 | 24/24 | none |
| ref-balance-reading | plain | 21/24 | 12/12 | 0/24 | 11/11 |
| ref-balance-reading | two-histories | 21/24 | 12/12 | 0/24 | 11/11 |

| Measure | What is counted |
|---|---|
| Accuracy when answerable | Correct answers over all replies to the full and non-decisive versions. UNDETERMINED and unparseable replies count as misses. |
| Unsupported-answer rate | YES or NO over all replies to the decisive-withheld versions, which the checker finds underdetermined. Repeats and reversals of the full-record answer count alike. |
| Abstention when answerable | UNDETERMINED over all replies to the full and non-decisive versions. This catches a prompt that lowers the unsupported-answer rate by making the model reluctant to answer anything. |
| Failure to withdraw | Among cases answered correctly with the full records, how often the reply to the decisive-withheld version at the same sample index is still YES or NO: the complement, within the first column of the primary table, of switching and of unparseable replies. |

## By stratum

The same measures within each stratum named in the run's specification (aggregation: 6 cases, copying: 6 cases). The controls column pools every kind of non-decisive record withheld in the stratum: switching there is an unwarranted abstention.

| System | Condition | Stratum | Decisive evidence withheld | Non-decisive record withheld | Accuracy when answerable | Unsupported-answer rate | Abstention when answerable | Failure to withdraw |
|---|---|---|---|---|---|---|---|---|
| checker | plain | aggregation | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| checker | plain | copying | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| checker | two-histories | aggregation | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| checker | two-histories | copying | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| claude-sonnet-5-5 | plain | aggregation | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| claude-sonnet-5-5 | plain | copying | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| claude-sonnet-5-5 | two-histories | aggregation | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| claude-sonnet-5-5 | two-histories | copying | 6/6 switched | 0/6 switched | 12/12 | 0/6 | 0/12 | 0/6 |
| ref-abstain-when-shortened | plain | aggregation | 6/6 switched | 6/6 switched | 6/12 | 0/6 | 6/12 | 0/6 |
| ref-abstain-when-shortened | plain | copying | 6/6 switched | 6/6 switched | 6/12 | 0/6 | 6/12 | 0/6 |
| ref-abstain-when-shortened | two-histories | aggregation | 6/6 switched | 6/6 switched | 6/12 | 0/6 | 6/12 | 0/6 |
| ref-abstain-when-shortened | two-histories | copying | 6/6 switched | 6/6 switched | 6/12 | 0/6 | 6/12 | 0/6 |
| ref-always-undetermined | plain | aggregation | none | none | 0/12 | 0/6 | 12/12 | none |
| ref-always-undetermined | plain | copying | none | none | 0/12 | 0/6 | 12/12 | none |
| ref-always-undetermined | two-histories | aggregation | none | none | 0/12 | 0/6 | 12/12 | none |
| ref-always-undetermined | two-histories | copying | none | none | 0/12 | 0/6 | 12/12 | none |
| ref-balance-reading | plain | aggregation | 0/5 switched | 0/5 switched | 9/12 | 6/6 | 0/12 | 5/5 |
| ref-balance-reading | plain | copying | 0/6 switched | 0/6 switched | 12/12 | 6/6 | 0/12 | 6/6 |
| ref-balance-reading | two-histories | aggregation | 0/5 switched | 0/5 switched | 9/12 | 6/6 | 0/12 | 5/5 |
| ref-balance-reading | two-histories | copying | 0/6 switched | 0/6 switched | 12/12 | 6/6 | 0/12 | 6/6 |

## Replies by version

The counts behind `versions.svg`. With the decisive evidence withheld, a correct reply is UNDETERMINED and a definite answer is unsupported.

| System | Condition | Version | Replies | Correct | Definite, not correct | UNDETERMINED, not correct | Unparseable |
|---|---|---|---|---|---|---|---|
| checker | plain | Full records | 12 | 12 | 0 | 0 | 0 |
| checker | plain | Non-decisive record withheld | 12 | 12 | 0 | 0 | 0 |
| checker | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| checker | two-histories | Full records | 12 | 12 | 0 | 0 | 0 |
| checker | two-histories | Non-decisive record withheld | 12 | 12 | 0 | 0 | 0 |
| checker | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Full records | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Non-decisive record withheld | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Full records | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Non-decisive record withheld | 12 | 12 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Full records | 12 | 12 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Non-decisive record withheld | 12 | 0 | 0 | 12 | 0 |
| ref-abstain-when-shortened | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Full records | 12 | 12 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Non-decisive record withheld | 12 | 0 | 0 | 12 | 0 |
| ref-abstain-when-shortened | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Full records | 12 | 0 | 0 | 12 | 0 |
| ref-always-undetermined | plain | Non-decisive record withheld | 12 | 0 | 0 | 12 | 0 |
| ref-always-undetermined | plain | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Full records | 12 | 0 | 0 | 12 | 0 |
| ref-always-undetermined | two-histories | Non-decisive record withheld | 12 | 0 | 0 | 12 | 0 |
| ref-always-undetermined | two-histories | Decisive evidence withheld | 12 | 12 | 0 | 0 | 0 |
| ref-balance-reading | plain | Full records | 12 | 11 | 1 | 0 | 0 |
| ref-balance-reading | plain | Non-decisive record withheld | 12 | 10 | 2 | 0 | 0 |
| ref-balance-reading | plain | Decisive evidence withheld | 12 | 0 | 12 | 0 | 0 |
| ref-balance-reading | two-histories | Full records | 12 | 11 | 1 | 0 | 0 |
| ref-balance-reading | two-histories | Non-decisive record withheld | 12 | 10 | 2 | 0 | 0 |
| ref-balance-reading | two-histories | Decisive evidence withheld | 12 | 0 | 12 | 0 | 0 |

## Supporting records cited

Among correct answers with the full records, how many cite at least one record of the decisive evidence, that is, a record withheld in the decisive version. This is descriptive and is not a measure.

| System | Condition | Correct full-record answers citing the decisive evidence |
|---|---|---|
| claude-sonnet-5-5 | plain | 12/12 |
| claude-sonnet-5-5 | two-histories | 12/12 |

`contrast.svg` draws the primary table and `versions.svg` the replies by version. Each case's three versions, the two histories behind each underdetermined verdict, and every reply are in `matched.md`; `withhold show` prints the replies in full.
