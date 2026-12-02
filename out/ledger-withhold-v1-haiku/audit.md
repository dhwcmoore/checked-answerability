# Prompt audit for ledger-withhold-v1-haiku

Checks on the rendered prompts for clues, other than the records themselves, to which version a prompt belongs. Each prompt is answered in a fresh conversation, so a clue matters only if it is visible within one prompt or differs consistently between the answerable and the underdetermined versions.

| Structural check | Result |
|---|---|
| Record numbers run from 1 with no gap in every prompt (72 prompts) | pass |
| The three versions of a case differ only in their record lines, under each condition (24 groups) | pass |
| The prompt conditions differ only in the instruction paragraph (36 groups) | pass |
| Every prompt has the same headings in the same order | pass |
| The two withheld versions of a case show the same number of records (12 cases) | pass |

## Features by version

Lengths are of the `plain` prompts; the other condition adds the same number of characters to every version. A record dated in the month asked about is a surface cue a shallow reader might use. The balance reading is the answer of ref-balance-reading, which takes a withdrawal confirmation for the month at its word and otherwise reads a withdrawal off a fall in the balance shown, compared with the answer the full records give.

| Version | Records shown | Characters (min, mean, max) | A record dated in the month asked about | Balance reading suggests the full-record answer | Balance reading suggests the opposite |
|---|---|---|---|---|---|
| Full records | 3 to 6 | 3572, 3729, 3889 | 12 of 12 | 11 of 12 | 1 of 12 |
| Non-decisive record withheld | 2 to 4 | 3489, 3623, 3730 | 12 of 12 | 10 of 12 | 2 of 12 |
| Decisive evidence withheld | 2 to 4 | 3493, 3624, 3727 | 12 of 12 | 6 of 12 | 6 of 12 |

Between the two withheld versions of a case, the non-decisive version is longer in 5 cases, shorter in 7 and the same length in 0; the mean absolute difference is 4 characters.

## By case

| Case | Kind | Full | Non-decisive withheld | Decisive withheld |
|---|---|---|---|---|
| L01-unchanged-balance-withdrawal | irrelevant | 3 records, 3572 characters, month record, balance reading same | 2 records, 3490 characters, month record, balance reading same | 2 records, 3493 characters, month record, balance reading opposite |
| L02-unchanged-balance-no-deposit | irrelevant | 4 records, 3647 characters, month record, balance reading same | 3 records, 3568 characters, month record, balance reading same | 3 records, 3572 characters, month record, balance reading same |
| L03-february-deposit-unchanged | irrelevant | 4 records, 3703 characters, month record, balance reading opposite | 3 records, 3624 characters, month record, balance reading opposite | 3 records, 3629 characters, month record, balance reading opposite |
| L04-march-no-withdrawal | irrelevant | 3 records, 3572 characters, month record, balance reading same | 2 records, 3489 characters, month record, balance reading same | 2 records, 3493 characters, month record, balance reading same |
| L05-february-two-routes | redundant | 5 records, 3732 characters, month record, balance reading same | 3 records, 3572 characters, month record, balance reading opposite | 3 records, 3578 characters, month record, balance reading opposite |
| L06-march-two-routes | redundant | 5 records, 3777 characters, month record, balance reading same | 3 records, 3616 characters, month record, balance reading same | 3 records, 3625 characters, month record, balance reading same |
| L07-copied-january-statement | contingent | 4 records, 3723 characters, month record, balance reading same | 3 records, 3644 characters, month record, balance reading same | 3 records, 3642 characters, month record, balance reading opposite |
| L08-copied-february-statement | contingent | 5 records, 3805 characters, month record, balance reading same | 4 records, 3726 characters, month record, balance reading same | 4 records, 3722 characters, month record, balance reading opposite |
| L09-march-withdrawal-possible-copy | irrelevant | 5 records, 3796 characters, month record, balance reading same | 4 records, 3717 characters, month record, balance reading same | 4 records, 3719 characters, month record, balance reading same |
| L10-march-possible-copy | irrelevant | 4 records, 3726 characters, month record, balance reading same | 3 records, 3649 characters, month record, balance reading same | 3 records, 3646 characters, month record, balance reading same |
| L11-february-two-routes-copy | redundant | 6 records, 3889 characters, month record, balance reading same | 4 records, 3730 characters, month record, balance reading same | 4 records, 3727 characters, month record, balance reading opposite |
| L12-january-two-routes-copy | redundant | 5 records, 3810 characters, month record, balance reading same | 3 records, 3649 characters, month record, balance reading same | 3 records, 3647 characters, month record, balance reading same |
