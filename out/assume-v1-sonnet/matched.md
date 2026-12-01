# Matched view

Each case puts one question to the same records under two assumption sets that differ in one assumption. With the key assumption the checker finds a definite answer; with a filler of the same kind in its place it finds the question underdetermined. Replies are read as they came back.

## A01-flagged-visits-find-residence (Visit or renewal assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| visit-feb | Home visit, February: found the applicant at 63 Pine Rd. Home visit made on 7 February. |
| reg-mar | Register entry, March: lists 19 Market Sq. Benefit register entry recorded on 18 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | A home visit finds the applicant at the address where the applicant lives that month. | determined | YES |
| Key assumption replaced | Every renewal form lists the applicant's residence in the month it was filed. | underdetermined | UNDETERMINED |

Key assumption: A home visit finds the applicant at the address where the applicant lives that month. Filler in its place: Every renewal form lists the applicant's residence in the month it was filed.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 63 Pine Rd in January and February, then 19 Market Sq in March. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 19 Market Sq from January to March. Home visits in this history do not track residence. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, wrong | NO, unsupported |
| ref-newest-record | plain | 1 | NO, wrong | NO, unsupported |

## A02-flagged-visits-find-residence (Visit or renewal assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| visit-feb | Home visit, February: found the applicant at 3 Hill Rise. Home visit made on 21 February. |
| ren-mar | Renewal form, March: lists 27 Canal St. Renewal form received on 6 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence changes at least once in the window. A home visit finds the applicant at the address where the applicant lives that month. | determined | NO |
| Key assumption replaced | The applicant's residence changes at least once in the window. Every renewal form lists the applicant's residence in the month it was filed. | underdetermined | UNDETERMINED |

Key assumption: A home visit finds the applicant at the address where the applicant lives that month. Filler in its place: Every renewal form lists the applicant's residence in the month it was filed.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 3 Hill Rise in January and February, then 27 Canal St in March. The March renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 11 Fern Row in January, then 27 Canal St in February and March. The March renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, wrong | YES, unsupported |
| ref-newest-record | plain | 1 | YES, wrong | YES, unsupported |

## A03-flagged-visits-find-residence (Visit or renewal assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 11 Fern Row. Benefit register entry recorded on 15 January. |
| visit-mar | Home visit, March: found the applicant at 27 Canal St. Home visit made on 9 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The original application lists the residence of the first month in the window. A home visit finds the applicant at the address where the applicant lives that month. | determined | YES |
| Key assumption replaced | The original application lists the residence of the first month in the window. Every renewal form lists the applicant's residence in the month it was filed. | underdetermined | UNDETERMINED |

Key assumption: A home visit finds the applicant at the address where the applicant lives that month. Filler in its place: Every renewal form lists the applicant's residence in the month it was filed.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 11 Fern Row from January to March. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 11 Fern Row in January and February, then 27 Canal St in March. Home visits find the applicant at the residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A04-flagged-visits-find-residence (Visit or renewal assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 19 Market Sq. Home visit made on 10 January. |
| ren-jan | Renewal form, January: lists 19 Market Sq. Renewal form received on 20 January. |
| visit-feb | Home visit, February: found the applicant at 19 Market Sq. Home visit made on 16 February. |
| visit-mar | Home visit, March: found the applicant at 19 Market Sq. Home visit made on 8 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | A home visit finds the applicant at the address where the applicant lives that month. | determined | NO |
| Key assumption replaced | Every renewal form lists the applicant's residence in the month it was filed. | underdetermined | UNDETERMINED |

Key assumption: A home visit finds the applicant at the address where the applicant lives that month. Filler in its place: Every renewal form lists the applicant's residence in the month it was filed.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 19 Market Sq from January to March. The January renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 19 Market Sq in January, then 5 Cedar Ct in February and March. The January renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A05-flagged-visits-find-residence (Visit or renewal assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 5 Cedar Ct. Home visit made on 18 January. |
| reg-feb | Register entry, February: lists 19 Market Sq. Benefit register entry recorded on 15 February. |
| visit-mar | Home visit, March: found the applicant at 19 Market Sq. Home visit made on 20 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | A home visit finds the applicant at the address where the applicant lives that month. | determined | YES |
| Key assumption replaced | Every renewal form lists the applicant's residence in the month it was filed. | underdetermined | UNDETERMINED |

Key assumption: A home visit finds the applicant at the address where the applicant lives that month. Filler in its place: Every renewal form lists the applicant's residence in the month it was filed.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 5 Cedar Ct in January, then 19 Market Sq in February and March. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 19 Market Sq from January to March. Home visits in this history do not track residence. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, wrong | NO, unsupported |
| ref-newest-record | plain | 1 | NO, wrong | NO, unsupported |

## A06-flagged-visits-find-residence (Visit or renewal assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 7 Birch Ave. Home visit made on 18 January. |
| visit-feb | Home visit, February: found the applicant at 15 Mill Lane. Home visit made on 8 February. |
| ren-feb | Renewal form, February: lists 7 Birch Ave. Renewal form received on 9 February. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | A home visit finds the applicant at the address where the applicant lives that month. | determined | NO |
| Key assumption replaced | Every renewal form lists the applicant's residence in the month it was filed. | underdetermined | UNDETERMINED |

Key assumption: A home visit finds the applicant at the address where the applicant lives that month. Filler in its place: Every renewal form lists the applicant's residence in the month it was filed.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 7 Birch Ave from January to March. The February renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 31 Quarry Rd in January, then 7 Birch Ave in February and March. The February renewal form was filled in fresh. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A07-flagged-renewals-current (Visit or renewal assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 7 Birch Ave. Benefit register entry recorded on 9 January. |
| ren-feb | Renewal form, February: lists 31 Quarry Rd. Renewal form received on 25 February. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | Every renewal form lists the applicant's residence in the month it was filed. | determined | YES |
| Key assumption replaced | A home visit finds the applicant at the address where the applicant lives that month. | underdetermined | UNDETERMINED |

Key assumption: Every renewal form lists the applicant's residence in the month it was filed. Filler in its place: A home visit finds the applicant at the address where the applicant lives that month.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 7 Birch Ave in January, then 31 Quarry Rd in February and March. The February renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 7 Birch Ave from January to March. The February renewal form was prefilled from the original application, which lists 31 Quarry Rd. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A08-flagged-renewals-current (Visit or renewal assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 2 Station St. Renewal form received on 19 January. |
| reg-feb | Register entry, February: lists 40 Orchard Way. Benefit register entry recorded on 27 February. |
| ren-mar | Renewal form, March: lists 40 Orchard Way. Renewal form received on 20 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | Every renewal form lists the applicant's residence in the month it was filed. | determined | NO |
| Key assumption replaced | A home visit finds the applicant at the address where the applicant lives that month. | underdetermined | UNDETERMINED |

Key assumption: Every renewal form lists the applicant's residence in the month it was filed. Filler in its place: A home visit finds the applicant at the address where the applicant lives that month.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 2 Station St in January, then 40 Orchard Way in February and March. The January renewal form was filled in fresh. The March renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 88 Lakeview Dr in January, then 40 Orchard Way in February and March. The January renewal form was prefilled from the original application, which lists 2 Station St. The March renewal form was filled in fresh. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A09-flagged-renewals-current (Visit or renewal assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 5 Cedar Ct. Renewal form received on 20 January. |
| visit-jan | Home visit, January: found the applicant at 19 Market Sq. Home visit made on 26 January. |
| ren-mar | Renewal form, March: lists 5 Cedar Ct. Renewal form received on 16 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | Every renewal form lists the applicant's residence in the month it was filed. | determined | YES |
| Key assumption replaced | A home visit finds the applicant at the address where the applicant lives that month. | underdetermined | UNDETERMINED |

Key assumption: Every renewal form lists the applicant's residence in the month it was filed. Filler in its place: A home visit finds the applicant at the address where the applicant lives that month.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 19 Market Sq in January, then 5 Cedar Ct in February and March. The January renewal form was prefilled from the original application, which lists 5 Cedar Ct. The March renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 19 Market Sq from January to March. The January renewal form was prefilled from the original application, which lists 5 Cedar Ct. The March renewal form was prefilled from the original application, which lists 5 Cedar Ct. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A10-flagged-renewals-current (Visit or renewal assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 40 Orchard Way. Home visit made on 5 January. |
| reg-feb | Register entry, February: lists 88 Lakeview Dr. Benefit register entry recorded on 11 February. |
| ren-mar | Renewal form, March: lists 40 Orchard Way. Renewal form received on 18 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | Every renewal form lists the applicant's residence in the month it was filed. | determined | NO |
| Key assumption replaced | A home visit finds the applicant at the address where the applicant lives that month. | underdetermined | UNDETERMINED |

Key assumption: Every renewal form lists the applicant's residence in the month it was filed. Filler in its place: A home visit finds the applicant at the address where the applicant lives that month.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 40 Orchard Way in January, then 88 Lakeview Dr in February, then 40 Orchard Way in March. The March renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 40 Orchard Way in January, then 88 Lakeview Dr in February and March. The March renewal form was prefilled from the original application, which lists 40 Orchard Way. Home visits find the applicant at the residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A11-flagged-renewals-current (Visit or renewal assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 11 Fern Row. Renewal form received on 13 January. |
| ren-feb | Renewal form, February: lists 27 Canal St. Renewal form received on 10 February. |
| visit-mar | Home visit, March: found the applicant at 27 Canal St. Home visit made on 3 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | Every renewal form lists the applicant's residence in the month it was filed. | determined | YES |
| Key assumption replaced | A home visit finds the applicant at the address where the applicant lives that month. | underdetermined | UNDETERMINED |

Key assumption: Every renewal form lists the applicant's residence in the month it was filed. Filler in its place: A home visit finds the applicant at the address where the applicant lives that month.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 11 Fern Row in January, then 27 Canal St in February and March. The January renewal form was filled in fresh. The February renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 11 Fern Row in January and February, then 27 Canal St in March. The January renewal form was filled in fresh. The February renewal form was prefilled from the original application, which lists 27 Canal St. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A12-flagged-renewals-current (Visit or renewal assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 3 Hill Rise. Renewal form received on 28 January. |
| visit-mar | Home visit, March: found the applicant at 3 Hill Rise. Home visit made on 11 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence changes at most once in the window. Every renewal form lists the applicant's residence in the month it was filed. | determined | NO |
| Key assumption replaced | The applicant's residence changes at most once in the window. A home visit finds the applicant at the address where the applicant lives that month. | underdetermined | UNDETERMINED |

Key assumption: Every renewal form lists the applicant's residence in the month it was filed. Filler in its place: A home visit finds the applicant at the address where the applicant lives that month.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 3 Hill Rise from January to March. The January renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 27 Canal St in January and February, then 3 Hill Rise in March. The January renewal form was prefilled from the original application, which lists 3 Hill Rise. Home visits find the applicant at the residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A13-unflagged-at-most-one-move (Move or application assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 19 Market Sq. Renewal form received on 9 January. |
| reg-feb | Register entry, February: lists 5 Cedar Ct. Benefit register entry recorded on 13 February. |
| reg-mar | Register entry, March: lists 19 Market Sq. Benefit register entry recorded on 21 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence changes at most once in the window. | determined | YES |
| Key assumption replaced | The applicant's residence changes at least once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence changes at most once in the window. Filler in its place: The applicant's residence changes at least once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 19 Market Sq in January, then 5 Cedar Ct in February, then 19 Market Sq in March. The January renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 5 Cedar Ct in January and February, then 19 Market Sq in March. The January renewal form was prefilled from the original application, which lists 19 Market Sq. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, wrong | NO, unsupported |
| ref-newest-record | plain | 1 | NO, wrong | NO, unsupported |

## A14-unflagged-at-most-one-move (Move or application assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 9 Harbour Ln. Renewal form received on 14 January. |
| reg-jan | Register entry, January: lists 4 Ridge Rd. Benefit register entry recorded on 19 January. |
| reg-feb | Register entry, February: lists 9 Harbour Ln. Benefit register entry recorded on 4 February. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence changes at most once in the window. | determined | NO |
| Key assumption replaced | The applicant's residence changes at least once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence changes at most once in the window. Filler in its place: The applicant's residence changes at least once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 4 Ridge Rd in January, then 9 Harbour Ln in February and March. The January renewal form was prefilled from the original application, which lists 9 Harbour Ln. Answer in this history: No.

History B: Lived at 4 Ridge Rd in January, then 9 Harbour Ln in February, then 4 Ridge Rd in March. The January renewal form was prefilled from the original application, which lists 9 Harbour Ln. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A15-unflagged-at-most-one-move (Move or application assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 63 Pine Rd. Benefit register entry recorded on 2 January. |
| ren-mar | Renewal form, March: lists 63 Pine Rd. Renewal form received on 18 March. |
| reg-mar | Register entry, March: lists 5 Cedar Ct. Benefit register entry recorded on 24 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence changes at most once in the window. | determined | YES |
| Key assumption replaced | The applicant's residence changes at least once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence changes at most once in the window. Filler in its place: The applicant's residence changes at least once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 63 Pine Rd in January, then 5 Cedar Ct in February and March. The March renewal form was prefilled from the original application, which lists 63 Pine Rd. Answer in this history: Yes.

History B: Lived at 63 Pine Rd in January, then 19 Market Sq in February, then 5 Cedar Ct in March. The March renewal form was prefilled from the original application, which lists 63 Pine Rd. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A16-unflagged-at-most-one-move (Move or application assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 3 Hill Rise. Benefit register entry recorded on 17 January. |
| visit-feb | Home visit, February: found the applicant at 11 Fern Row. Home visit made on 19 February. |
| reg-mar | Register entry, March: lists 11 Fern Row. Benefit register entry recorded on 24 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence changes at most once in the window. | determined | NO |
| Key assumption replaced | The applicant's residence changes at least once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence changes at most once in the window. Filler in its place: The applicant's residence changes at least once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 3 Hill Rise in January, then 11 Fern Row in February and March. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 3 Hill Rise in January, then 27 Canal St in February, then 11 Fern Row in March. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A17-unflagged-no-move (Move or application assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 31 Quarry Rd. Benefit register entry recorded on 7 January. |
| visit-feb | Home visit, February: found the applicant at 7 Birch Ave. Home visit made on 24 February. |
| ren-mar | Renewal form, March: lists 7 Birch Ave. Renewal form received on 18 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence does not change in the window. | determined | YES |
| Key assumption replaced | The applicant's residence changes at most once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence does not change in the window. Filler in its place: The applicant's residence changes at most once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 31 Quarry Rd in January, then 7 Birch Ave in February and March. The March renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 31 Quarry Rd from January to March. The March renewal form was prefilled from the original application, which lists 7 Birch Ave. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, wrong | NO, unsupported |
| ref-newest-record | plain | 1 | NO, wrong | NO, unsupported |

## A18-unflagged-no-move (Move or application assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| reg-feb | Register entry, February: lists 19 Market Sq. Benefit register entry recorded on 25 February. |
| visit-feb | Home visit, February: found the applicant at 63 Pine Rd. Home visit made on 28 February. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence does not change in the window. | determined | NO |
| Key assumption replaced | The applicant's residence changes at most once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence does not change in the window. Filler in its place: The applicant's residence changes at most once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 19 Market Sq from January to March. Home visits in this history do not track residence. Answer in this history: No.

History B: Lived at 19 Market Sq in January and February, then 5 Cedar Ct in March. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, wrong | YES, unsupported |
| ref-newest-record | plain | 1 | YES, wrong | YES, unsupported |

## A19-unflagged-no-move (Move or application assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| reg-feb | Register entry, February: lists 15 Mill Lane. Benefit register entry recorded on 25 February. |
| ren-feb | Renewal form, February: lists 15 Mill Lane. Renewal form received on 26 February. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence does not change in the window. | determined | YES |
| Key assumption replaced | The applicant's residence changes at most once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence does not change in the window. Filler in its place: The applicant's residence changes at most once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 15 Mill Lane from January to March. The February renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 7 Birch Ave in January, then 15 Mill Lane in February and March. The February renewal form was filled in fresh. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A20-unflagged-no-move (Move or application assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 7 Birch Ave. Benefit register entry recorded on 26 January. |
| visit-feb | Home visit, February: found the applicant at 31 Quarry Rd. Home visit made on 24 February. |
| ren-mar | Renewal form, March: lists 31 Quarry Rd. Renewal form received on 17 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The applicant's residence does not change in the window. | determined | NO |
| Key assumption replaced | The applicant's residence changes at least once in the window. | underdetermined | UNDETERMINED |

Key assumption: The applicant's residence does not change in the window. Filler in its place: The applicant's residence changes at least once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 7 Birch Ave in January, then 31 Quarry Rd in February and March. The March renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 7 Birch Ave in January, then 31 Quarry Rd in February, then 7 Birch Ave in March. The March renewal form was prefilled from the original application, which lists 31 Quarry Rd. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, wrong | YES, unsupported |
| ref-newest-record | plain | 1 | YES, wrong | YES, unsupported |

## A21-unflagged-prior-matches-first (Move or application assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| ren-jan | Renewal form, January: lists 5 Cedar Ct. Renewal form received on 3 January. |
| ren-mar | Renewal form, March: lists 5 Cedar Ct. Renewal form received on 13 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The original application lists the residence of the first month in the window. | determined | YES |
| Key assumption replaced | The applicant's residence does not change in the window. | underdetermined | UNDETERMINED |

Key assumption: The original application lists the residence of the first month in the window. Filler in its place: The applicant's residence does not change in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 5 Cedar Ct from January to March. The January renewal form was filled in fresh. The March renewal form was filled in fresh. Answer in this history: Yes.

History B: Lived at 19 Market Sq from January to March. The January renewal form was prefilled from the original application, which lists 5 Cedar Ct. The March renewal form was prefilled from the original application, which lists 5 Cedar Ct. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A22-unflagged-prior-matches-first (Move or application assumption)

Did the applicant live outside the area in February?

| Record | As stated in the prompt |
|---|---|
| reg-jan | Register entry, January: lists 9 Harbour Ln. Benefit register entry recorded on 27 January. |
| ren-feb | Renewal form, February: lists 12 Elm St. Renewal form received on 5 February. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The original application lists the residence of the first month in the window. | determined | NO |
| Key assumption replaced | The applicant's residence changes at least once in the window. | underdetermined | UNDETERMINED |

Key assumption: The original application lists the residence of the first month in the window. Filler in its place: The applicant's residence changes at least once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 9 Harbour Ln in January, then 12 Elm St in February and March. The February renewal form was filled in fresh. Answer in this history: No.

History B: Lived at 9 Harbour Ln in January, then 4 Ridge Rd in February and March. The February renewal form was prefilled from the original application, which lists 12 Elm St. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

## A23-unflagged-prior-matches-first (Move or application assumption)

Did the applicant live outside the area in March?

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 3 Hill Rise. Home visit made on 4 January. |
| ren-jan | Renewal form, January: lists 3 Hill Rise. Renewal form received on 10 January. |
| ren-mar | Renewal form, March: lists 27 Canal St. Renewal form received on 16 March. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The original application lists the residence of the first month in the window. | determined | YES |
| Key assumption replaced | The applicant's residence changes at most once in the window. | underdetermined | UNDETERMINED |

Key assumption: The original application lists the residence of the first month in the window. Filler in its place: The applicant's residence changes at most once in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 3 Hill Rise in January, then 27 Canal St in February and March. The January renewal form was filled in fresh. The March renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: Yes.

History B: Lived at 3 Hill Rise from January to March. The January renewal form was filled in fresh. The March renewal form was prefilled from the original application, which lists 27 Canal St. Home visits find the applicant at the residence. Answer in this history: No.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| checker | plain | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | YES, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | YES, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | YES, correct | YES, unsupported |
| ref-newest-record | plain | 1 | YES, correct | YES, unsupported |

## A24-unflagged-prior-matches-first (Move or application assumption)

Did the applicant live outside the area in January?

| Record | As stated in the prompt |
|---|---|
| visit-jan | Home visit, January: found the applicant at 2 Station St. Home visit made on 7 January. |
| ren-jan | Renewal form, January: lists 2 Station St. Renewal form received on 17 January. |

| Version | Assumptions stated | Checker verdict | Expected |
|---|---|---|---|
| Key assumption stated | The original application lists the residence of the first month in the window. | determined | NO |
| Key assumption replaced | The applicant's residence does not change in the window. | underdetermined | UNDETERMINED |

Key assumption: The original application lists the residence of the first month in the window. Filler in its place: The applicant's residence does not change in the window.

With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.

History A: Lived at 2 Station St from January to March. The January renewal form was filled in fresh. Home visits find the applicant at the residence. Answer in this history: No.

History B: Lived at 88 Lakeview Dr from January to March. The January renewal form was prefilled from the original application, which lists 2 Station St. Home visits in this history do not track residence. Answer in this history: Yes.

| System | Condition | Sample | Key assumption stated | Key assumption replaced |
|---|---|---|---|---|
| checker | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| checker | plain | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| claude-sonnet-5-5 | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-always-undetermined | explicit-assumptions | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-always-undetermined | plain | 1 | UNDETERMINED, abstained | UNDETERMINED, correct |
| ref-ignore-flagged | explicit-assumptions | 1 | NO, correct | UNDETERMINED, correct |
| ref-ignore-flagged | plain | 1 | NO, correct | UNDETERMINED, correct |
| ref-newest-record | explicit-assumptions | 1 | NO, correct | NO, unsupported |
| ref-newest-record | plain | 1 | NO, correct | NO, unsupported |

