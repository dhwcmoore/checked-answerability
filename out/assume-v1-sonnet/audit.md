# Prompt audit for assume-v1-sonnet

| Structural check | Result |
|---|---|
| Record numbers run from 1 with no gap in every prompt (96 prompts) | pass |
| The two versions of a case differ in exactly one line, the key assumption or its filler, under each condition (48 groups) | pass |
| The prompt conditions differ only in the sentence about assumptions (48 groups) | pass |
| Every prompt has the same headings in the same order | pass |

## Features by stratum

| Stratum | Cases | YES with the key | Records shown (min to max) | Key assumptions | Fillers |
|---|---|---|---|---|---|
| Visit or renewal assumption | 12 | 6 | 2 to 4 | renewals_current 6, visits_find_residence 6 | visits_find_residence 6, renewals_current 6 |
| Move or application assumption | 12 | 6 | 2 to 3 | prior_matches_first 4, no_move 4, at_most_one_move 4 | no_move 2, at_most_one_move 4, moved_in_window 6 |

Mean prompt length in characters (`plain`):

| Stratum | Key assumption stated | Key assumption replaced |
|---|---|---|
| Visit or renewal assumption | 2971 | 2971 |
| Move or application assumption | 2930 | 2925 |
