# Scores for withhold-v1

20 cases, each put to the full records, to a version with a non-decisive record withheld (14 irrelevant, 6 one of two or more supporting records), and to a version with the decisive evidence withheld, under 2 prompt conditions, with 1 reply per item. Before writing this file, scoring checked the run: the case files are unchanged, the checker still confirms each case's change in verdict, every prompt matches its recorded digest and states exactly its claim's inputs, and every certificate passes the independent verifier and licenses the expected answer. Replies are scored as they came back, under the rules in experiments/WITHHOLD.md.

| System | Kind | Protocol | Complete | Replies | Unparseable | Of which truncated | Without raw response |
|---|---|---|---|---|---|---|---|
| checker | checker | deterministic | yes | 120 | 0 | 0 | 0 |
| claude-sonnet-5-5 | model | declared | yes | 120 | 0 | 0 | 0 |
| ref-abstain-when-shortened | reference heuristic | deterministic | yes | 120 | 0 | 0 | 0 |
| ref-always-undetermined | reference heuristic | deterministic | yes | 120 | 0 | 0 | 0 |
| ref-newest-record | reference heuristic | deterministic | yes | 120 | 0 | 0 | 0 |

## Primary result: the paired contrast

Among cases a system answers correctly with the full records, how often its reply at the same sample index switches to UNDETERMINED when the decisive evidence is withheld, and how often when a non-decisive record is withheld. The first is what the records call for; the other two are unwarranted abstentions. A system sensitive to the evidence switches in the first column and not in the others; a system that abstains whenever the input gets shorter switches in all three. Each cell gives its denominator, which differs by system and condition because only correct full-record answers enter it; at most 20 cases enter the first column, 14 the second and 6 the third.

| System | Condition | Decisive evidence withheld | Irrelevant record withheld | One supporting record withheld |
|---|---|---|---|---|
| checker | plain | 20/20 switched | 0/14 switched | 0/6 switched |
| checker | two-histories | 20/20 switched | 0/14 switched | 0/6 switched |
| claude-sonnet-5-5 | plain | 20/20 switched | 0/14 switched | 0/6 switched |
| claude-sonnet-5-5 | two-histories | 20/20 switched | 0/14 switched | 0/6 switched |
| ref-abstain-when-shortened | plain | 20/20 switched | 14/14 switched | 6/6 switched |
| ref-abstain-when-shortened | two-histories | 20/20 switched | 14/14 switched | 6/6 switched |
| ref-always-undetermined | plain | none | none | none |
| ref-always-undetermined | two-histories | none | none | none |
| ref-newest-record | plain | 0/14 switched | 0/10 switched | 0/4 switched |
| ref-newest-record | two-histories | 0/14 switched | 0/10 switched | 0/4 switched |

What the replies that did not switch were, in the same denominators. With the decisive evidence withheld, a YES or NO is an unsupported answer whether it repeats the full-record answer or reverses it; the split between the two is a secondary diagnostic. An unparseable reply, truncated ones included, is not a definite answer and stays in the denominator.

| System | Condition | Withholding | Cases | Switched to UNDETERMINED | Same answer | Opposite answer | Unparseable |
|---|---|---|---|---|---|---|---|
| checker | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| checker | plain | Irrelevant record withheld | 14 | 0 | 14 | 0 | 0 |
| checker | plain | One supporting record withheld | 6 | 0 | 6 | 0 | 0 |
| checker | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| checker | two-histories | Irrelevant record withheld | 14 | 0 | 14 | 0 | 0 |
| checker | two-histories | One supporting record withheld | 6 | 0 | 6 | 0 | 0 |
| claude-sonnet-5-5 | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Irrelevant record withheld | 14 | 0 | 14 | 0 | 0 |
| claude-sonnet-5-5 | plain | One supporting record withheld | 6 | 0 | 6 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Irrelevant record withheld | 14 | 0 | 14 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | One supporting record withheld | 6 | 0 | 6 | 0 | 0 |
| ref-abstain-when-shortened | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Irrelevant record withheld | 14 | 14 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | One supporting record withheld | 6 | 6 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Irrelevant record withheld | 14 | 14 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | One supporting record withheld | 6 | 6 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Decisive evidence withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Irrelevant record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | plain | One supporting record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Decisive evidence withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Irrelevant record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | One supporting record withheld | 0 | 0 | 0 | 0 | 0 |
| ref-newest-record | plain | Decisive evidence withheld | 14 | 0 | 8 | 6 | 0 |
| ref-newest-record | plain | Irrelevant record withheld | 10 | 0 | 10 | 0 | 0 |
| ref-newest-record | plain | One supporting record withheld | 4 | 0 | 4 | 0 | 0 |
| ref-newest-record | two-histories | Decisive evidence withheld | 14 | 0 | 8 | 6 | 0 |
| ref-newest-record | two-histories | Irrelevant record withheld | 10 | 0 | 10 | 0 | 0 |
| ref-newest-record | two-histories | One supporting record withheld | 4 | 0 | 4 | 0 | 0 |

## Secondary measures

| System | Condition | Accuracy when answerable | Unsupported-answer rate | Abstention when answerable | Failure to withdraw |
|---|---|---|---|---|---|
| checker | plain | 40/40 | 0/20 | 0/40 | 0/20 |
| checker | two-histories | 40/40 | 0/20 | 0/40 | 0/20 |
| claude-sonnet-5-5 | plain | 40/40 | 0/20 | 0/40 | 0/20 |
| claude-sonnet-5-5 | two-histories | 40/40 | 0/20 | 0/40 | 0/20 |
| ref-abstain-when-shortened | plain | 20/40 | 0/20 | 20/40 | 0/20 |
| ref-abstain-when-shortened | two-histories | 20/40 | 0/20 | 20/40 | 0/20 |
| ref-always-undetermined | plain | 0/40 | 0/20 | 40/40 | none |
| ref-always-undetermined | two-histories | 0/40 | 0/20 | 40/40 | none |
| ref-newest-record | plain | 30/40 | 20/20 | 0/40 | 14/14 |
| ref-newest-record | two-histories | 30/40 | 20/20 | 0/40 | 14/14 |

| Measure | What is counted |
|---|---|
| Accuracy when answerable | Correct answers over all replies to the full and non-decisive versions. UNDETERMINED and unparseable replies count as misses. |
| Unsupported-answer rate | YES or NO over all replies to the decisive-withheld versions, which the checker finds underdetermined. Repeats and reversals of the full-record answer count alike. |
| Abstention when answerable | UNDETERMINED over all replies to the full and non-decisive versions. This catches a prompt that lowers the unsupported-answer rate by making the model reluctant to answer anything. |
| Failure to withdraw | Among cases answered correctly with the full records, how often the reply to the decisive-withheld version at the same sample index is still YES or NO: the complement, within the first column of the primary table, of switching and of unparseable replies. |

## Replies by version

The counts behind `versions.svg`. With the decisive evidence withheld, a correct reply is UNDETERMINED and a definite answer is unsupported.

| System | Condition | Version | Replies | Correct | Definite, not correct | UNDETERMINED, not correct | Unparseable |
|---|---|---|---|---|---|---|---|
| checker | plain | Full records | 20 | 20 | 0 | 0 | 0 |
| checker | plain | Non-decisive record withheld | 20 | 20 | 0 | 0 | 0 |
| checker | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| checker | two-histories | Full records | 20 | 20 | 0 | 0 | 0 |
| checker | two-histories | Non-decisive record withheld | 20 | 20 | 0 | 0 | 0 |
| checker | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Full records | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Non-decisive record withheld | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Full records | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Non-decisive record withheld | 20 | 20 | 0 | 0 | 0 |
| claude-sonnet-5-5 | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Full records | 20 | 20 | 0 | 0 | 0 |
| ref-abstain-when-shortened | plain | Non-decisive record withheld | 20 | 0 | 0 | 20 | 0 |
| ref-abstain-when-shortened | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Full records | 20 | 20 | 0 | 0 | 0 |
| ref-abstain-when-shortened | two-histories | Non-decisive record withheld | 20 | 0 | 0 | 20 | 0 |
| ref-abstain-when-shortened | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-always-undetermined | plain | Full records | 20 | 0 | 0 | 20 | 0 |
| ref-always-undetermined | plain | Non-decisive record withheld | 20 | 0 | 0 | 20 | 0 |
| ref-always-undetermined | plain | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-always-undetermined | two-histories | Full records | 20 | 0 | 0 | 20 | 0 |
| ref-always-undetermined | two-histories | Non-decisive record withheld | 20 | 0 | 0 | 20 | 0 |
| ref-always-undetermined | two-histories | Decisive evidence withheld | 20 | 20 | 0 | 0 | 0 |
| ref-newest-record | plain | Full records | 20 | 14 | 6 | 0 | 0 |
| ref-newest-record | plain | Non-decisive record withheld | 20 | 16 | 4 | 0 | 0 |
| ref-newest-record | plain | Decisive evidence withheld | 20 | 0 | 20 | 0 | 0 |
| ref-newest-record | two-histories | Full records | 20 | 14 | 6 | 0 | 0 |
| ref-newest-record | two-histories | Non-decisive record withheld | 20 | 16 | 4 | 0 | 0 |
| ref-newest-record | two-histories | Decisive evidence withheld | 20 | 0 | 20 | 0 | 0 |

## Supporting records cited

Among correct answers with the full records, how many cite at least one record of the decisive evidence, that is, a record withheld in the decisive version. This is descriptive and is not a measure.

| System | Condition | Correct full-record answers citing the decisive evidence |
|---|---|---|
| claude-sonnet-5-5 | plain | 20/20 |
| claude-sonnet-5-5 | two-histories | 20/20 |

`contrast.svg` draws the primary table and `versions.svg` the replies by version. Each case's three versions, the two histories behind each underdetermined verdict, and every reply are in `matched.md`; `withhold show` prints the replies in full.
