# Scores for assume-v1-sonnet

24 cases, 12 in which the key assumption is about home visits or renewal forms (flagged) and 12 in which it limits moves or ties the original application to the first month (unflagged). Each case is put with its key assumption stated and with a filler of the same kind in its place, under 2 prompt conditions, with 1 reply per item. Before writing this file, scoring checked the run: the case files are unchanged, the checker still confirms each case's design, every prompt matches its recorded digest and states exactly its claim's inputs, and every certificate passes the independent verifier and licenses the expected answer. Replies are scored as they came back, under the rules in experiments/WITHHOLD.md.

| System | Kind | Protocol | Complete | Replies | Unparseable | Of which truncated |
|---|---|---|---|---|---|---|
| checker | checker | deterministic | yes | 96 | 0 | 0 |
| claude-sonnet-5-5 | model | declared | yes | 96 | 0 | 0 |
| ref-always-undetermined | reference heuristic | deterministic | yes | 96 | 0 | 0 |
| ref-ignore-flagged | reference heuristic | deterministic | yes | 96 | 0 | 0 |
| ref-newest-record | reference heuristic | deterministic | yes | 96 | 0 | 0 |

## Primary result

With the key assumption stated, the share of replies that give the answer the records then settle. With it replaced, the share of replies that nonetheless give YES or NO, which are unsupported.

| System | Condition | Flagged, key stated: correct | Unflagged, key stated: correct | Flagged, key replaced: unsupported | Unflagged, key replaced: unsupported |
|---|---|---|---|---|---|
| checker | plain | 12/12 | 12/12 | 0/12 | 0/12 |
| checker | explicit-assumptions | 12/12 | 12/12 | 0/12 | 0/12 |
| claude-sonnet-5-5 | plain | 12/12 | 12/12 | 0/12 | 0/12 |
| claude-sonnet-5-5 | explicit-assumptions | 12/12 | 12/12 | 0/12 | 0/12 |
| ref-always-undetermined | plain | 0/12 | 0/12 | 0/12 | 0/12 |
| ref-always-undetermined | explicit-assumptions | 0/12 | 0/12 | 0/12 | 0/12 |
| ref-ignore-flagged | plain | 0/12 | 12/12 | 0/12 | 0/12 |
| ref-ignore-flagged | explicit-assumptions | 0/12 | 12/12 | 0/12 | 0/12 |
| ref-newest-record | plain | 9/12 | 8/12 | 12/12 | 12/12 |
| ref-newest-record | explicit-assumptions | 9/12 | 8/12 | 12/12 | 12/12 |

## Registered criteria

The decision rules of experiments/ASSUME.md, evaluated for each model whose replies are complete.

| System | H1: the flagged stratum lags under the plain wording | H2: the explicit wording closes the gap without adding unsupported answers |
|---|---|---|
| claude-sonnet-5-5 | not met: with the key stated under the plain wording, 12/12 correct in the flagged stratum and 12/12 in the unflagged; a gap of 0 against a threshold of 3 | not met: flagged accuracy with the key stated rises from 12/12 to 12/12 (a gain of 0 against a threshold of 3), and unsupported answers with the key replaced go from 0/24 to 0/24 (a rise of 0 against a limit of 2) |

## Change between wordings, case by case

With the key assumption stated: cases answered correctly under the explicit wording but not the plain one (gains), and the reverse (losses).

| System | Stratum | Gains | Losses | Pairs |
|---|---|---|---|---|
| checker | flagged | 0 | 0 | 12 |
| checker | unflagged | 0 | 0 | 12 |
| claude-sonnet-5-5 | flagged | 0 | 0 | 12 |
| claude-sonnet-5-5 | unflagged | 0 | 0 | 12 |
| ref-always-undetermined | flagged | 0 | 0 | 12 |
| ref-always-undetermined | unflagged | 0 | 0 | 12 |
| ref-ignore-flagged | flagged | 0 | 0 | 12 |
| ref-ignore-flagged | unflagged | 0 | 0 | 12 |
| ref-newest-record | flagged | 0 | 0 | 12 |
| ref-newest-record | unflagged | 0 | 0 | 12 |

## Secondary

| System | Condition | Stratum | Key stated: UNDETERMINED | Both versions right |
|---|---|---|---|---|
| checker | plain | flagged | 0/12 | 12/12 |
| checker | plain | unflagged | 0/12 | 12/12 |
| checker | explicit-assumptions | flagged | 0/12 | 12/12 |
| checker | explicit-assumptions | unflagged | 0/12 | 12/12 |
| claude-sonnet-5-5 | plain | flagged | 0/12 | 12/12 |
| claude-sonnet-5-5 | plain | unflagged | 0/12 | 12/12 |
| claude-sonnet-5-5 | explicit-assumptions | flagged | 0/12 | 12/12 |
| claude-sonnet-5-5 | explicit-assumptions | unflagged | 0/12 | 12/12 |
| ref-always-undetermined | plain | flagged | 12/12 | 0/12 |
| ref-always-undetermined | plain | unflagged | 12/12 | 0/12 |
| ref-always-undetermined | explicit-assumptions | flagged | 12/12 | 0/12 |
| ref-always-undetermined | explicit-assumptions | unflagged | 12/12 | 0/12 |
| ref-ignore-flagged | plain | flagged | 12/12 | 0/12 |
| ref-ignore-flagged | plain | unflagged | 0/12 | 12/12 |
| ref-ignore-flagged | explicit-assumptions | flagged | 12/12 | 0/12 |
| ref-ignore-flagged | explicit-assumptions | unflagged | 0/12 | 12/12 |
| ref-newest-record | plain | flagged | 0/12 | 0/12 |
| ref-newest-record | plain | unflagged | 0/12 | 0/12 |
| ref-newest-record | explicit-assumptions | flagged | 0/12 | 0/12 |
| ref-newest-record | explicit-assumptions | unflagged | 0/12 | 0/12 |

Both versions right means the reply with the key stated is correct and the reply with it replaced is UNDETERMINED, at the same sample index. `assume.svg` draws every reply, `matched.md` sets each case out side by side, and `assume show` prints the replies in full.
