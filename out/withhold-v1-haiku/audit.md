# Prompt audit for withhold-v1-haiku

Checks on the rendered prompts for clues, other than the records themselves, to which version a prompt belongs. Each prompt is answered in a fresh conversation, so a clue matters only if it is visible within one prompt or differs consistently between the answerable and the underdetermined versions.

| Structural check | Result |
|---|---|
| Record numbers run from 1 with no gap in every prompt (120 prompts) | pass |
| The three versions of a case differ only in their record lines, under each condition (40 groups) | pass |
| The prompt conditions differ only in the instruction paragraph (60 groups) | pass |
| Every prompt has the same headings in the same order | pass |
| The two withheld versions of a case show the same number of records (20 cases) | pass |

## Features by version

Lengths are of the `plain` prompts; the other condition adds the same number of characters to every version. A record dated in the month asked about is a surface cue a shallow reader might use. The newest record is the one a model reading the answer off the latest record would use, compared with the answer the full records give.

| Version | Records shown | Characters (min, mean, max) | A record dated in the month asked about | Newest record suggests the full-record answer | Newest record suggests the opposite |
|---|---|---|---|---|---|
| Full records | 3 to 4 | 2952, 3024, 3136 | 19 of 20 | 14 of 20 | 6 of 20 |
| Non-decisive record withheld | 2 | 2856, 2908, 2970 | 15 of 20 | 16 of 20 | 4 of 20 |
| Decisive evidence withheld | 2 | 2862, 2907, 2965 | 15 of 20 | 8 of 20 | 12 of 20 |

Between the two withheld versions of a case, the non-decisive version is longer in 12 cases, shorter in 8 and the same length in 0; the mean absolute difference is 8 characters.

## By case

| Case | Kind | Full | Non-decisive withheld | Decisive withheld |
|---|---|---|---|---|
| W01-visit-settles | irrelevant | 3 records, 3035 characters, month record, newest same | 2 records, 2942 characters, month record, newest same | 2 records, 2948 characters, month record, newest opposite |
| W02-register-settles-no | irrelevant | 3 records, 2959 characters, month record, newest same | 2 records, 2870 characters, month record, newest same | 2 records, 2867 characters, month record, newest opposite |
| W03-register-settles-yes | irrelevant | 3 records, 2971 characters, month record, newest opposite | 2 records, 2888 characters, month record, newest same | 2 records, 2876 characters, month record, newest opposite |
| W04-register-under-stale-renewal | irrelevant | 3 records, 2952 characters, month record, newest same | 2 records, 2856 characters, month record, newest same | 2 records, 2862 characters, month record, newest same |
| W05-visit-confirms-renewal | irrelevant | 3 records, 3047 characters, month record, newest same | 2 records, 2952 characters, month record, newest same | 2 records, 2957 characters, month record, newest same |
| W06-current-renewal | irrelevant | 3 records, 3048 characters, month record, newest same | 2 records, 2957 characters, month record, newest same | 2 records, 2965 characters, month record, newest opposite |
| W07-current-renewal-inside | irrelevant | 3 records, 2971 characters, month record, newest same | 2 records, 2877 characters, month record, newest same | 2 records, 2890 characters, month record, newest same |
| W08-one-move-chain-yes | irrelevant | 3 records, 2963 characters, no month record, newest same | 2 records, 2878 characters, no month record, newest same | 2 records, 2870 characters, no month record, newest same |
| W09-one-move-chain-no | irrelevant | 3 records, 2987 characters, month record, newest opposite | 2 records, 2896 characters, no month record, newest same | 2 records, 2889 characters, month record, newest opposite |
| W10-no-move-yes | irrelevant | 3 records, 2959 characters, month record, newest opposite | 2 records, 2870 characters, no month record, newest opposite | 2 records, 2862 characters, month record, newest opposite |
| W11-two-renewals-prior-first | redundant | 4 records, 3113 characters, month record, newest opposite | 2 records, 2939 characters, month record, newest opposite | 2 records, 2952 characters, month record, newest opposite |
| W12-register-and-visit | redundant | 4 records, 3125 characters, month record, newest same | 2 records, 2950 characters, month record, newest same | 2 records, 2942 characters, no month record, newest same |
| W13-two-routes | redundant | 4 records, 3136 characters, month record, newest same | 2 records, 2963 characters, no month record, newest same | 2 records, 2961 characters, no month record, newest same |
| W14-register-and-current-renewal | redundant | 4 records, 3073 characters, month record, newest same | 2 records, 2895 characters, month record, newest same | 2 records, 2900 characters, no month record, newest opposite |
| W15-case-split | irrelevant | 3 records, 2958 characters, month record, newest same | 2 records, 2862 characters, month record, newest same | 2 records, 2869 characters, month record, newest same |
| W16-january-question | irrelevant | 3 records, 3054 characters, month record, newest opposite | 2 records, 2970 characters, month record, newest opposite | 2 records, 2958 characters, month record, newest opposite |
| W17-february-sandwich | irrelevant | 3 records, 2959 characters, month record, newest same | 2 records, 2874 characters, no month record, newest same | 2 records, 2869 characters, month record, newest opposite |
| W18-february-visit | irrelevant | 3 records, 2994 characters, month record, newest same | 2 records, 2907 characters, month record, newest same | 2 records, 2901 characters, month record, newest opposite |
| W19-no-move-register-and-visit | redundant | 4 records, 3123 characters, month record, newest opposite | 2 records, 2948 characters, month record, newest opposite | 2 records, 2939 characters, month record, newest opposite |
| W20-no-move-two-registers | redundant | 4 records, 3057 characters, month record, newest same | 2 records, 2875 characters, month record, newest same | 2 records, 2866 characters, no month record, newest same |
