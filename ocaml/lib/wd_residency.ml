(* wd_residency.ml

   The residency model as a domain of the withholding protocol.  Every
   function here is a view of the residency modules (Domain, Report,
   Render, Prompt and the extracted checker), with the wording the frozen
   residency runs were prepared with. *)

open Checked
open Domain

type nonrec case = case
type claim = claim_ref

let key = "residency"
let template_version = Prompt.withhold_template_version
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
  | Step_update _ -> Wdomain.Other_step

let claim_set cr = cr.cr_set.set_id
let claim_records cr = List.map (fun r -> r.rec_id) cr.cr_records
let assumption_texts cr = List.map assumption_text cr.cr_set.set_assumptions

let check_question c ~question cr =
  match cr.cr_question with
  | QOutside _ -> ()
  | _ -> Paired.fail "%s: question %S must ask whether the applicant lived outside the area in a month" c.case_id question

let to_wverdict c = function
  | Determined (ABool b, _) -> Wdomain.W_bool b
  | Determined _ as v -> Wdomain.W_other (Prompt.expected_answer c v)
  | Underdetermined _ -> Wdomain.W_underdetermined
  | Inconsistent -> Wdomain.W_inconsistent

let verdict_on c cr ids =
  let recs = List.map (fun id -> to_record c (find_record c id)) ids in
  to_wverdict c (run (n_addresses c) (flags c) cr.cr_set.set_assumptions recs cr.cr_question)

let question_json c cr = question_to_json c cr.cr_question
let question_matches c cr j = question_of_json c.months j = cr.cr_question
let question_text c cr = question_gloss c cr.cr_question
let render_prompt condition c cr = Prompt.render_withhold ~condition c cr
let certificates path = (Report.build path).certificates

(* A record as the prompt states it. *)
let record_spec_text c (r : record_spec) =
  let a = (addr c (addr_index c r.rec_addr)).a_label in
  let what = match r.rec_kind with Register | Renewal -> Printf.sprintf "lists %s" a | HomeVisit -> Printf.sprintf "found the applicant at %s" a in
  Printf.sprintf "%s, %s: %s.%s" (kind_label r.rec_kind) c.months.(r.rec_month) what
    (if r.rec_desc = "" then "" else " " ^ r.rec_desc)

let record_text c id = record_spec_text c (find_record c id)

let witness_text c cr j =
  let h = history_of_json c j in
  let recs = List.map (to_record c) cr.cr_records in
  Printf.sprintf "%s Answer in this history: %s." (Render.history_brief c cr.cr_records h)
    (answer_text c (eval_q (flags c) recs cr.cr_question h))

let heuristic c cr =
  ( "ref-newest-record",
    Printf.sprintf "Reference heuristic: read the answer off the newest record.\nFINAL ANSWER: %s\n"
      (Paired.newest_record_answer c cr) )

let audit_feature c cr ~full_answer =
  let qm = match cr.cr_question with QOutside mo -> int_of_month mo | _ -> -1 in
  let month = List.exists (fun r -> r.rec_month = qm) cr.cr_records in
  let newest =
    match List.rev cr.cr_records with
    | [] -> "none"
    | r :: _ -> if (addr c (addr_index c r.rec_addr)).a_inside = full_answer then "opposite" else "same"
  in
  (month, newest)

let cue =
  {
    Wdomain.cue_sentence =
      "The newest record is the one a model reading the answer off the latest record would use, compared with the \
       answer the full records give.";
    cue_column = "Newest record";
    cue_short = "newest";
  }

let design_check _ ~full:_ ~drop:_ _ = []
