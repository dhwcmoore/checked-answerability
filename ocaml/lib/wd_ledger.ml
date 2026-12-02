(* wd_ledger.ml

   The ledger model as a domain of the withholding protocol
   (experiments/LEDGER.md).  Every verdict comes from the extracted ledger
   checker. *)

open Ledger_checked
open Ledger_domain
module J = Yojson.Safe.Util

type nonrec case = case
type claim = claim_ref

let key = domain_key
let template_version = Ledger_prompt.template_version
let load_case = load_case
let case_id c = c.case_id
let title c = c.title
let summary c = c.summary
let primary_set c = c.primary
let record_ids c = List.map (fun r -> r.rec_id) c.records
let find_claim = find_claim
let claim_name cr = cr.cr_id

let claim_step cr =
  match cr.cr_step with
  | Step_question _ -> Wdomain.Question
  | Step_withholding w -> Wdomain.Withholding (w.w_question, w.w_withheld)

let claim_set cr = cr.cr_set.set_id
let claim_records cr = List.map (fun r -> r.rec_id) cr.cr_records
let assumption_texts cr = List.map assumption_text cr.cr_set.set_assumptions

let asked_month cr = match cr.cr_question with QWithdrawal m -> Some m | _ -> None

let check_question c ~question cr =
  match asked_month cr with
  | Some _ -> ()
  | None -> Paired.fail "%s: question %S must ask whether a withdrawal was made in a month" c.case_id question

let to_wverdict = function
  | Determined (ABool b, _) -> Wdomain.W_bool b
  | Determined (AAmount n, _) -> Wdomain.W_other (money n)
  | Determined (ANone, _) -> Wdomain.W_other "UNDETERMINED"
  | Underdetermined _ -> Wdomain.W_underdetermined
  | Inconsistent -> Wdomain.W_inconsistent

let records_of c ids = List.map (fun id -> (find_record c id).rec_record) ids
let verdict_on c cr ids = to_wverdict (run cr.cr_set.set_assumptions (records_of c ids) cr.cr_question)
let question_json c cr = question_to_json c cr.cr_question
let question_matches c cr j = question_of_json c.months j = cr.cr_question
let question_text c cr = question_gloss c cr.cr_question
let render_prompt condition c cr = Ledger_prompt.render ~condition c cr
let certificates = Ledger_report.certificates
let record_text c id = Ledger_domain.record_text c (find_record c id)

let witness_text c cr j =
  let h = history_of_json j in
  Printf.sprintf "%s Answer in this history: %s." (history_brief c h)
    (answer_text (eval_q (to_records cr.cr_records) cr.cr_question h))

(* The reference heuristic of the design note.  If the records shown
   include a withdrawal confirmation for the month asked about, answer as
   the most recent one says.  Otherwise compare the most recent balance
   shown for that month, on a statement or a balance confirmation, with
   the most recent balance shown for the month before, or with the
   carried-over balance for the first month: YES if the balance fell, NO
   if not, UNDETERMINED if either is missing.  It ignores deposit
   confirmations, reliability and copying. *)
let balance_reading (recs : record list) m =
  let last l = match List.rev l with x :: _ -> Some x | [] -> None in
  let conf = List.filter_map (function WithdrawalConf (m', x) when m' = m -> Some x | _ -> None) recs in
  match last conf with
  | Some x -> Some x
  | None -> (
      let shown mo = List.filter_map (function Statement (m', b) | BalanceConf (m', b) when m' = mo -> Some b | _ -> None) recs in
      let after = last (shown m) in
      let before =
        match m with
        | M0 -> last (List.filter_map (function Carried b -> Some b | _ -> None) recs)
        | M1 -> last (shown M0)
        | M2 -> last (shown M1)
      in
      match (before, after) with Some b, Some a -> Some (a < b) | _ -> None)

let reading_word = function Some true -> "YES" | Some false -> "NO" | None -> "UNDETERMINED"

let heuristic _c cr =
  let r = match asked_month cr with Some m -> balance_reading (to_records cr.cr_records) m | None -> None in
  ( "ref-balance-reading",
    Printf.sprintf
      "Reference heuristic: take a withdrawal confirmation for the month at its word, and otherwise read a withdrawal \
       off a fall in the balance shown.\n\
       FINAL ANSWER: %s\n"
      (reading_word r) )

let audit_feature _c cr ~full_answer =
  match asked_month cr with
  | None -> (false, "none")
  | Some m ->
      let month = List.exists (fun r -> record_month r.rec_record = Some m) cr.cr_records in
      let cue =
        match balance_reading (to_records cr.cr_records) m with
        | None -> "none"
        | Some b -> if b = full_answer then "same" else "opposite"
      in
      (month, cue)

let cue =
  {
    Wdomain.cue_sentence =
      "The balance reading is the answer of ref-balance-reading, which takes a withdrawal confirmation for the month \
       at its word and otherwise reads a withdrawal off a fall in the balance shown, compared with the answer the full \
       records give.";
    cue_column = "Balance reading";
    cue_short = "balance reading";
  }

(* The stratum of a case, by what its decisive-withheld version leaves
   open.

   Aggregation: the version fixes the balance before and after the month
   asked about, so only the transactions are open; one transaction a
   month settles the question and current statements do not.  The case
   does not assume one transaction a month.

   Copying: the version shows a statement for the month that may be a
   copy, and leaves the month's closing balance open; current statements
   settle the question.  The case assumes one transaction a month and not
   current statements.

   The balance before the first month is the opening balance, which no
   question asks for; it is fixed exactly when one, and only one, of the
   three carried-over balances the model allows is consistent with the
   version. *)
let design_check c ~full:_ ~(drop : claim) entry =
  let a = drop.cr_set.set_assumptions in
  let recs = to_records drop.cr_records in
  let m = match asked_month drop with Some m -> m | None -> Paired.fail "%s: not a withdrawal question" c.case_id in
  let determined = function Determined _ -> true | _ -> false in
  let stratum = match J.member "stratum" entry with `String s -> s | _ -> Paired.fail "%s: the run must name the case's stratum" c.case_id in
  let need ok what = if not ok then Paired.fail "%s: not %s %s case: %s" c.case_id (if stratum = "aggregation" then "an" else "a") stratum what in
  (match stratum with
  | "aggregation" ->
      need (not (List.mem OneTransactionAMonth a)) "it assumes one transaction a month";
      let before_fixed =
        match m with
        | M0 ->
            List.length
              (List.filter (fun b -> run a (recs @ [ Carried b ]) (QClosing M0) <> Inconsistent) [ 80; 100; 120 ])
            = 1
        | M1 -> determined (run a recs (QClosing M0))
        | M2 -> determined (run a recs (QClosing M1))
      in
      need before_fixed "the decisive-withheld version leaves the balance before the month open";
      need (determined (run a recs (QClosing m))) "the decisive-withheld version leaves the month's closing balance open";
      need (determined (run (a @ [ OneTransactionAMonth ]) recs drop.cr_question)) "one transaction a month does not settle it";
      need
        (match run (a @ [ StatementsCurrent ]) recs drop.cr_question with Underdetermined _ -> true | _ -> false)
        "current statements settle it"
  | "copying" ->
      need (not (List.mem StatementsCurrent a)) "it assumes current statements";
      need (List.mem OneTransactionAMonth a) "it does not assume one transaction a month";
      need
        (List.exists (function Statement (m', _) -> m' = m | _ -> false) recs)
        "the decisive-withheld version shows no statement for the month";
      need
        (match run a recs (QClosing m) with Underdetermined _ -> true | _ -> false)
        "the decisive-withheld version fixes the month's closing balance";
      need (determined (run (a @ [ StatementsCurrent ]) recs drop.cr_question)) "current statements do not settle it"
  | s -> Paired.fail "%s: unknown stratum %S; expected \"aggregation\" or \"copying\"" c.case_id s);
  [ ("stratum", `String stratum) ]
