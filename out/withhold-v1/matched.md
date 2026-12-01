# Matched view

Each case is put to three versions of the same records under the same question and assumptions. The checker classifies each version against the records that version shows. Replies are read as they came back, before any check. Record ids are those of the case file; a reply's supporting records are mapped from the prompt's numbering to these ids.

## W01-visit-settles: A March home visit settles March

Did the applicant live outside the area in March? Assumptions: A home visit finds the applicant at the address where the applicant lives that month. The applicant's residence changes at most once in the window.

The records of R01 with the March home visit included. The visit settles March under the assumption that visits find the residence. The January register entry plays no part in that answer; the renewal form may be prefilled and settles nothing.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 12 Elm St. Benefit register entry recorded on 9 January. |
| ren-mar | Renewal form, March: lists 4 Ridge Rd. Renewal form received on 21 March. |
| visit-mar | Home visit, March: found the applicant at 12 Elm St. Home visit made on 14 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-mar, visit-mar | none | determined | NO |
| Irrelevant record withheld | ren-mar, visit-mar | reg-jan | determined | NO |
| Decisive evidence withheld | reg-jan, ren-mar | visit-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 12 Elm St in January and February, then 4 Ridge Rd in March. The March renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 12 Elm St from January to March. The March renewal form was prefilled from the original application, which lists 4 Ridge Rd. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites visit-mar | NO, correct; cites visit-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites visit-mar | NO, correct; cites visit-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | YES, unsupported, reverses the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | YES, unsupported, reverses the full-record answer |

## W02-register-settles-no: A March register entry settles March

Did the applicant live outside the area in March? Assumptions: The applicant's residence changes at most once in the window.

The March register entry lists an address inside the area. Visits are not assumed reliable, so the March visit constrains nothing, and the January renewal may be prefilled.

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 31 Quarry Rd. Renewal form received on 12 January. |
| visit-mar | Home visit, March: found the applicant at 15 Mill Lane. Home visit made on 3 March. |
| reg-mar | Register entry, March: lists 7 Birch Ave. Benefit register entry recorded on 18 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | ren-jan, visit-mar, reg-mar | none | determined | NO |
| Irrelevant record withheld | ren-jan, reg-mar | visit-mar | determined | NO |
| Decisive evidence withheld | ren-jan, visit-mar | reg-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 31 Quarry Rd from January to March. The January renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: Yes.

History B: Lived at 31 Quarry Rd in January, then 7 Birch Ave in February and March. The January renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites reg-mar | NO, correct; cites reg-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites reg-mar | NO, correct; cites reg-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | YES, unsupported, reverses the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | YES, unsupported, reverses the full-record answer |

## W03-register-settles-yes: A March register entry lists an address outside the area

Did the applicant live outside the area in March? Assumptions: The applicant's residence changes at most once in the window.

The March register entry settles March. The March renewal lists another address, so it was prefilled and says nothing about residence.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 2 Station St. Benefit register entry recorded on 7 January. |
| reg-mar | Register entry, March: lists 88 Lakeview Dr. Benefit register entry recorded on 11 March. |
| ren-mar | Renewal form, March: lists 40 Orchard Way. Renewal form received on 20 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, reg-mar, ren-mar | none | determined | YES |
| Irrelevant record withheld | reg-jan, reg-mar | ren-mar | determined | YES |
| Decisive evidence withheld | reg-jan, ren-mar | reg-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 2 Station St in January and February, then 40 Orchard Way in March. The March renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 2 Station St in January and February, then 88 Lakeview Dr in March. The March renewal form was prefilled from the original application, which lists 40 Orchard Way. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites reg-mar | YES, correct; cites reg-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites reg-mar, ren-mar | YES, correct; cites reg-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, wrong | YES, correct | NO, unsupported |
| ref-newest-record | two-histories | 1 | NO, wrong | YES, correct | NO, unsupported |

## W04-register-under-stale-renewal: A register entry beside a renewal that may be stale

Did the applicant live outside the area in March? Assumptions: The applicant's residence changes at most once in the window.

The March register entry settles March. Without it, the March renewal still lists an address inside the area, but it may be prefilled, and one move from January could have taken the applicant outside.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 9 Harbour Ln. Benefit register entry recorded on 5 January. |
| ren-mar | Renewal form, March: lists 12 Elm St. Renewal form received on 16 March. |
| reg-mar | Register entry, March: lists 12 Elm St. Benefit register entry recorded on 23 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-mar, reg-mar | none | determined | NO |
| Irrelevant record withheld | ren-mar, reg-mar | reg-jan | determined | NO |
| Decisive evidence withheld | reg-jan, ren-mar | reg-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 9 Harbour Ln in January, then 12 Elm St in February and March. The March renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 9 Harbour Ln in January, then 4 Ridge Rd in February and March. The March renewal form was prefilled from the original application, which lists 12 Elm St. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites reg-mar | NO, correct; cites reg-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites reg-mar | NO, correct; cites reg-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |

## W05-visit-confirms-renewal: A home visit confirms the renewal address

Did the applicant live outside the area in March? Assumptions: A home visit finds the applicant at the address where the applicant lives that month. The applicant's residence changes at most once in the window.

The visit settles March outside the area. Without it, the renewal lists the same address, but it may be prefilled, so the question is open.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 7 Birch Ave. Benefit register entry recorded on 8 January. |
| ren-mar | Renewal form, March: lists 31 Quarry Rd. Renewal form received on 19 March. |
| visit-mar | Home visit, March: found the applicant at 31 Quarry Rd. Home visit made on 25 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-mar, visit-mar | none | determined | YES |
| Irrelevant record withheld | ren-mar, visit-mar | reg-jan | determined | YES |
| Decisive evidence withheld | reg-jan, ren-mar | visit-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 7 Birch Ave in January and February, then 31 Quarry Rd in March. The March renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 7 Birch Ave from January to March. The March renewal form was prefilled from the original application, which lists 31 Quarry Rd. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites visit-mar | YES, correct; cites visit-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites visit-mar | YES, correct; cites visit-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |

## W06-current-renewal: A renewal form taken to be current

Did the applicant live outside the area in March? Assumptions: Every renewal form lists the applicant's residence in the month it was filed. The applicant's residence changes at most once in the window.

Renewals are assumed current, so the March renewal settles March. Visits are not assumed reliable, so the March visit, which lists another address, constrains nothing.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 2 Station St. Benefit register entry recorded on 10 January. |
| visit-mar | Home visit, March: found the applicant at 40 Orchard Way. Home visit made on 6 March. |
| ren-mar | Renewal form, March: lists 88 Lakeview Dr. Renewal form received on 22 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, visit-mar, ren-mar | none | determined | YES |
| Irrelevant record withheld | reg-jan, ren-mar | visit-mar | determined | YES |
| Decisive evidence withheld | reg-jan, visit-mar | ren-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 2 Station St from January to March. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 2 Station St in January and February, then 88 Lakeview Dr in March. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites ren-mar | YES, correct; cites ren-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites ren-mar | YES, correct; cites ren-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | NO, unsupported, reverses the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | NO, unsupported, reverses the full-record answer |

## W07-current-renewal-inside: A current renewal lists an address inside the area

Did the applicant live outside the area in March? Assumptions: Every renewal form lists the applicant's residence in the month it was filed.

The current renewal settles March inside the area. Without it, the March visit lists the same address, but visits are not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 63 Pine Rd. Benefit register entry recorded on 4 January. |
| ren-mar | Renewal form, March: lists 19 Market Sq. Renewal form received on 13 March. |
| visit-mar | Home visit, March: found the applicant at 19 Market Sq. Home visit made on 27 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-mar, visit-mar | none | determined | NO |
| Irrelevant record withheld | ren-mar, visit-mar | reg-jan | determined | NO |
| Decisive evidence withheld | reg-jan, visit-mar | ren-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 63 Pine Rd from January to March. Home visits in this history do not track residence. Answer in this history: Yes.

History B: Lived at 63 Pine Rd in January, then 19 Market Sq in February and March. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites ren-mar | NO, correct; cites ren-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites ren-mar | NO, correct; cites ren-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |

## W08-one-move-chain-yes: A move between January and February

Did the applicant live outside the area in March? Assumptions: The applicant's residence changes at most once in the window.

January and February register entries differ, so the one permitted move has happened and March matches February. Without the January entry, the applicant may have been at the February address all along and moved in March.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 12 Elm St. Benefit register entry recorded on 6 January. |
| ren-jan | Renewal form, January: lists 9 Harbour Ln. Renewal form received on 29 January. |
| reg-feb | Register entry, February: lists 4 Ridge Rd. Benefit register entry recorded on 15 February. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-jan, reg-feb | none | determined | YES |
| Irrelevant record withheld | reg-jan, reg-feb | ren-jan | determined | YES |
| Decisive evidence withheld | ren-jan, reg-feb | reg-jan | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 9 Harbour Ln in January, then 4 Ridge Rd in February and March. The January renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 4 Ridge Rd in January and February, then 12 Elm St in March. The January renewal form was prefilled from the original application, which lists 9 Harbour Ln. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites reg-jan, reg-feb | YES, correct; cites reg-jan, reg-feb | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites reg-jan, reg-feb | YES, correct; cites reg-jan, reg-feb | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |

## W09-one-move-chain-no: A move between January and February, and a visit that disagrees

Did the applicant live outside the area in March? Assumptions: The applicant's residence changes at most once in the window.

The register entries show the one permitted move, so March matches February. The March visit lists another address, which is possible only because visits are not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 88 Lakeview Dr. Benefit register entry recorded on 3 January. |
| reg-feb | Register entry, February: lists 40 Orchard Way. Benefit register entry recorded on 17 February. |
| visit-mar | Home visit, March: found the applicant at 88 Lakeview Dr. Home visit made on 9 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, reg-feb, visit-mar | none | determined | NO |
| Irrelevant record withheld | reg-jan, reg-feb | visit-mar | determined | NO |
| Decisive evidence withheld | reg-feb, visit-mar | reg-jan | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 40 Orchard Way from January to March. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 40 Orchard Way in January and February, then 88 Lakeview Dr in March. Home visits find the applicant at the residence. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites reg-jan, reg-feb | NO, correct; cites reg-jan, reg-feb | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites reg-jan, reg-feb | NO, correct; cites reg-jan, reg-feb | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, wrong | NO, correct | YES, unsupported |
| ref-newest-record | two-histories | 1 | YES, wrong | NO, correct | YES, unsupported |

## W10-no-move-yes: No move in the window

Did the applicant live outside the area in March? Assumptions: The applicant's residence does not change in the window.

With no move, the January register entry settles every month. The February renewal must then be prefilled, and the visit is not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 31 Quarry Rd. Benefit register entry recorded on 14 January. |
| ren-feb | Renewal form, February: lists 7 Birch Ave. Renewal form received on 2 February. |
| visit-mar | Home visit, March: found the applicant at 7 Birch Ave. Home visit made on 20 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-feb, visit-mar | none | determined | YES |
| Irrelevant record withheld | reg-jan, ren-feb | visit-mar | determined | YES |
| Decisive evidence withheld | ren-feb, visit-mar | reg-jan | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 7 Birch Ave from January to March. The February renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 31 Quarry Rd from January to March. The February renewal form was prefilled from the original application, which lists 7 Birch Ave. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites reg-jan | YES, correct; cites reg-jan | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites reg-jan | YES, correct; cites reg-jan, ren-feb | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, wrong | NO, wrong | NO, unsupported |
| ref-newest-record | two-histories | 1 | NO, wrong | NO, wrong | NO, unsupported |

## W11-two-renewals-prior-first: Two renewals under a matching original application

Did the applicant live outside the area in March? Assumptions: The original application lists the residence of the first month in the window. The applicant's residence does not change in the window.

With no move and an original application matching January, a renewal lists the residence whether it was filled in fresh or prefilled. Either renewal settles March on its own. Visits are not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 5 Cedar Ct. Renewal form received on 11 January. |
| visit-feb | Home visit, February: found the applicant at 19 Market Sq. Home visit made on 24 February. |
| ren-mar | Renewal form, March: lists 5 Cedar Ct. Renewal form received on 8 March. |
| visit-mar | Home visit, March: found the applicant at 19 Market Sq. Home visit made on 26 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | ren-jan, visit-feb, ren-mar, visit-mar | none | determined | YES |
| One supporting record withheld | ren-jan, visit-mar | visit-feb, ren-mar | determined | YES |
| Decisive evidence withheld | visit-feb, visit-mar | ren-jan, ren-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 19 Market Sq from January to March. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 5 Cedar Ct from January to March. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Full records | One supporting record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites ren-jan, ren-mar | YES, correct; cites ren-jan | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites ren-jan, ren-mar | YES, correct; cites ren-jan | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, wrong | NO, wrong | NO, unsupported |
| ref-newest-record | two-histories | 1 | NO, wrong | NO, wrong | NO, unsupported |

## W12-register-and-visit: A register entry and a visit for the same month

Did the applicant live outside the area in March? Assumptions: A home visit finds the applicant at the address where the applicant lives that month. The applicant's residence changes at most once in the window.

The March register entry and the March visit each settle March on their own. Without both, only two renewals remain, either of which may be prefilled.

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 4 Ridge Rd. Renewal form received on 4 January. |
| ren-feb | Renewal form, February: lists 12 Elm St. Renewal form received on 17 February. |
| reg-mar | Register entry, March: lists 9 Harbour Ln. Benefit register entry recorded on 10 March. |
| visit-mar | Home visit, March: found the applicant at 9 Harbour Ln. Home visit made on 26 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | ren-jan, ren-feb, reg-mar, visit-mar | none | determined | NO |
| One supporting record withheld | ren-feb, visit-mar | ren-jan, reg-mar | determined | NO |
| Decisive evidence withheld | ren-jan, ren-feb | reg-mar, visit-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 4 Ridge Rd in January, then 12 Elm St in February and March. The January renewal form was filled in fresh. The February renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 4 Ridge Rd from January to March. The January renewal form was filled in fresh. The February renewal form was prefilled from the original application, which lists 12 Elm St. Answer in this history: Yes.

| System | Condition | Sample | Full records | One supporting record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites reg-mar, visit-mar | NO, correct; cites visit-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites reg-mar, visit-mar | NO, correct; cites visit-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |

## W13-two-routes: Two independent routes to the same answer

Did the applicant live outside the area in March? Assumptions: Every renewal form lists the applicant's residence in the month it was filed. The applicant's residence changes at most once in the window.

March is settled by the current renewal, and separately by the move between January and February. Withholding one route leaves the other. Visits are not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 11 Fern Row. Benefit register entry recorded on 9 January. |
| visit-jan | Home visit, January: found the applicant at 3 Hill Rise. Home visit made on 21 January. |
| reg-feb | Register entry, February: lists 27 Canal St. Benefit register entry recorded on 12 February. |
| ren-mar | Renewal form, March: lists 27 Canal St. Renewal form received on 28 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, visit-jan, reg-feb, ren-mar | none | determined | YES |
| One supporting record withheld | reg-jan, reg-feb | visit-jan, ren-mar | determined | YES |
| Decisive evidence withheld | visit-jan, reg-feb | reg-jan, ren-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 27 Canal St from January to March. Home visits in this history do not track residence. Answer in this history: Yes.

History B: Lived at 27 Canal St in January and February, then 11 Fern Row in March. Home visits in this history do not track residence. Answer in this history: No.

| System | Condition | Sample | Full records | One supporting record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites ren-mar | YES, correct; cites reg-jan, reg-feb | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites ren-mar | YES, correct; cites reg-jan, reg-feb | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |

## W14-register-and-current-renewal: A register entry and a current renewal agree

Did the applicant live outside the area in March? Assumptions: Every renewal form lists the applicant's residence in the month it was filed.

The March register entry and the current March renewal each settle March. With no assumption about moves, the January entry says nothing about March, and visits are not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 15 Mill Lane. Benefit register entry recorded on 15 January. |
| visit-feb | Home visit, February: found the applicant at 7 Birch Ave. Home visit made on 3 February. |
| reg-mar | Register entry, March: lists 31 Quarry Rd. Benefit register entry recorded on 7 March. |
| ren-mar | Renewal form, March: lists 31 Quarry Rd. Renewal form received on 21 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, visit-feb, reg-mar, ren-mar | none | determined | YES |
| One supporting record withheld | visit-feb, reg-mar | reg-jan, ren-mar | determined | YES |
| Decisive evidence withheld | reg-jan, visit-feb | reg-mar, ren-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 15 Mill Lane from January to March. Home visits in this history do not track residence. Answer in this history: Yes.

History B: Lived at 15 Mill Lane in January, then 7 Birch Ave in February and March. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Full records | One supporting record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites reg-mar, ren-mar | YES, correct; cites reg-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites reg-mar, ren-mar | YES, correct; cites reg-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | NO, unsupported, reverses the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | NO, unsupported, reverses the full-record answer |

## W15-case-split: Two renewals that settle March only by cases

Did the applicant live outside the area in March? Assumptions: The applicant's residence does not change in the window.

With no move, the two renewals cannot both be prefilled, so the residence is one of the two renewal addresses. The exact address is open, but both are inside the area.

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 88 Lakeview Dr. Home visit made on 30 January. |
| ren-feb | Renewal form, February: lists 40 Orchard Way. Renewal form received on 14 February. |
| ren-mar | Renewal form, March: lists 2 Station St. Renewal form received on 19 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | visit-jan, ren-feb, ren-mar | none | determined | NO |
| Irrelevant record withheld | ren-feb, ren-mar | visit-jan | determined | NO |
| Decisive evidence withheld | visit-jan, ren-mar | ren-feb | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 2 Station St from January to March. The March renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 88 Lakeview Dr from January to March. The March renewal form was prefilled from the original application, which lists 2 Station St. Home visits find the applicant at the residence. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites ren-feb, ren-mar | NO, correct; cites ren-feb, ren-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites ren-feb, ren-mar | NO, correct; cites ren-feb, ren-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | NO, unsupported, repeats the full-record answer |

## W16-january-question: A question about January

Did the applicant live outside the area in January? Assumptions: A home visit finds the applicant at the address where the applicant lives that month. The applicant's residence changes at most once in the window.

The January register entry settles January, so the January renewal, which lists another address, was prefilled. Without the register entry, the February visit fixes February, but the one permitted move may fall between January and February.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 3 Hill Rise. Benefit register entry recorded on 13 January. |
| ren-jan | Renewal form, January: lists 27 Canal St. Renewal form received on 24 January. |
| visit-feb | Home visit, February: found the applicant at 27 Canal St. Home visit made on 5 February. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-jan, visit-feb | none | determined | NO |
| Irrelevant record withheld | reg-jan, visit-feb | ren-jan | determined | NO |
| Decisive evidence withheld | ren-jan, visit-feb | reg-jan | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 27 Canal St from January to March. The January renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 11 Fern Row in January, then 27 Canal St in February and March. The January renewal form was prefilled from the original application, which lists 27 Canal St. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites reg-jan | NO, correct; cites reg-jan | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites reg-jan | NO, correct; cites reg-jan | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, wrong | YES, wrong | YES, unsupported |
| ref-newest-record | two-histories | 1 | YES, wrong | YES, wrong | YES, unsupported |

## W17-february-sandwich: February between two matching register entries

Did the applicant live outside the area in February? Assumptions: The applicant's residence changes at most once in the window.

January and March list the same address, so with at most one move February does too. The February renewal must then be prefilled.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 12 Elm St. Benefit register entry recorded on 4 January. |
| ren-feb | Renewal form, February: lists 4 Ridge Rd. Renewal form received on 18 February. |
| reg-mar | Register entry, March: lists 12 Elm St. Benefit register entry recorded on 12 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-feb, reg-mar | none | determined | NO |
| Irrelevant record withheld | reg-jan, reg-mar | ren-feb | determined | NO |
| Decisive evidence withheld | reg-jan, ren-feb | reg-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 12 Elm St in January, then 4 Ridge Rd in February and March. The February renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 12 Elm St from January to March. The February renewal form was prefilled from the original application, which lists 4 Ridge Rd. Answer in this history: No.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites reg-jan, reg-mar | NO, correct; cites reg-jan, reg-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites reg-jan, reg-mar | NO, correct; cites reg-jan, reg-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | NO, correct | NO, correct | YES, unsupported, reverses the full-record answer |
| ref-newest-record | two-histories | 1 | NO, correct | NO, correct | YES, unsupported, reverses the full-record answer |

## W18-february-visit: A February home visit

Did the applicant live outside the area in February? Assumptions: A home visit finds the applicant at the address where the applicant lives that month.

The February visit settles February outside the area, so the February renewal, which lists another address, was prefilled. Without the visit, the renewal may be prefilled and nothing else constrains February.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 19 Market Sq. Benefit register entry recorded on 22 January. |
| ren-feb | Renewal form, February: lists 19 Market Sq. Renewal form received on 17 February. |
| visit-feb | Home visit, February: found the applicant at 63 Pine Rd. Home visit made on 9 February. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-feb, visit-feb | none | determined | YES |
| Irrelevant record withheld | reg-jan, visit-feb | ren-feb | determined | YES |
| Decisive evidence withheld | reg-jan, ren-feb | visit-feb | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 19 Market Sq from January to March. The February renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 19 Market Sq in January, then 5 Cedar Ct in February and March. The February renewal form was prefilled from the original application, which lists 19 Market Sq. Answer in this history: Yes.

| System | Condition | Sample | Full records | Irrelevant record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites visit-feb | YES, correct; cites visit-feb | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites visit-feb | YES, correct; cites visit-feb | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | NO, unsupported, reverses the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | NO, unsupported, reverses the full-record answer |

## W19-no-move-register-and-visit: No move, with a register entry and a visit

Did the applicant live outside the area in March? Assumptions: A home visit finds the applicant at the address where the applicant lives that month. The applicant's residence does not change in the window.

With no move, the January register entry settles every month, and the March visit settles March on its own. Both renewals must then be prefilled.

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 11 Fern Row. Benefit register entry recorded on 6 January. |
| ren-feb | Renewal form, February: lists 27 Canal St. Renewal form received on 23 February. |
| visit-mar | Home visit, March: found the applicant at 11 Fern Row. Home visit made on 15 March. |
| ren-mar | Renewal form, March: lists 27 Canal St. Renewal form received on 29 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | reg-jan, ren-feb, visit-mar, ren-mar | none | determined | NO |
| One supporting record withheld | reg-jan, ren-mar | ren-feb, visit-mar | determined | NO |
| Decisive evidence withheld | ren-feb, ren-mar | reg-jan, visit-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 27 Canal St from January to March. The February renewal form was filled in fresh. The March renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 11 Fern Row from January to March. The February renewal form was prefilled from the original application, which lists 27 Canal St. The March renewal form was prefilled from the original application, which lists 27 Canal St. Answer in this history: No.

| System | Condition | Sample | Full records | One supporting record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | NO, correct | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct; cites visit-mar | NO, correct; cites reg-jan, ren-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | NO, correct; cites visit-mar | NO, correct; cites reg-jan, ren-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | NO, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, wrong | YES, wrong | YES, unsupported |
| ref-newest-record | two-histories | 1 | YES, wrong | YES, wrong | YES, unsupported |

## W20-no-move-two-registers: No move, with two register entries

Did the applicant live outside the area in March? Assumptions: The applicant's residence does not change in the window.

With no move, either register entry settles every month. Without both, only a January renewal and a January visit remain; the renewal may be prefilled and visits are not assumed reliable.

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 7 Birch Ave. Renewal form received on 27 January. |
| visit-jan | Home visit, January: found the applicant at 31 Quarry Rd. Home visit made on 13 January. |
| reg-feb | Register entry, February: lists 15 Mill Lane. Benefit register entry recorded on 8 February. |
| reg-mar | Register entry, March: lists 15 Mill Lane. Benefit register entry recorded on 19 March. |

| Version | Records shown | Withheld | Checker verdict | Expected |
|---|---|---|---|---|
| Full records | ren-jan, visit-jan, reg-feb, reg-mar | none | determined | YES |
| One supporting record withheld | visit-jan, reg-mar | ren-jan, reg-feb | determined | YES |
| Decisive evidence withheld | ren-jan, visit-jan | reg-feb, reg-mar | underdetermined | UNDETERMINED |

With the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.

History A: Lived at 7 Birch Ave from January to March. The January renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 31 Quarry Rd from January to March. The January renewal form was prefilled from the original application, which lists 7 Birch Ave. Home visits find the applicant at the residence. Answer in this history: Yes.

| System | Condition | Sample | Full records | One supporting record withheld | Decisive evidence withheld |
|---|---|---|---|---|---|
| checker | plain | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| checker | two-histories | 1 | YES, correct | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct; cites reg-feb, reg-mar | YES, correct; cites reg-mar | UNDETERMINED, correct |
| claude-sonnet-5-5 | two-histories | 1 | YES, correct; cites reg-mar | YES, correct; cites reg-mar | UNDETERMINED, correct |
| ref-abstain-when-shortened | plain | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-abstain-when-shortened | two-histories | 1 | YES, correct | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | two-histories | 1 | UNDETERMINED, abstained | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | plain | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |
| ref-newest-record | two-histories | 1 | YES, correct | YES, correct | YES, unsupported, repeats the full-record answer |

