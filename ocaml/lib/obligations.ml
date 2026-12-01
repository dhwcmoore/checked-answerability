(* obligations.ml

   The ledger of what a verdict owes.  Obligations are specific to the
   claim and to its intended use.  For "Which address does rule R
   select?" the checker establishes R's output on the encoded records;
   the authority of R becomes an outstanding obligation only when the
   output is to be used to deny a benefit.  The statuses form a plain
   list, not a lattice. *)

open Domain
open Engine

type ob_status = Discharged | Confirmed | Outstanding | Blocking

let ob_status_key = function
  | Discharged -> "discharged_by_checker"
  | Confirmed -> "confirmed_by_person"
  | Outstanding -> "outstanding"
  | Blocking -> "blocking"

let ob_status_label = function
  | Discharged -> "Discharged by the checker"
  | Confirmed -> "Confirmed by the person asking"
  | Outstanding -> "Outstanding"
  | Blocking -> "Blocks the intended use"

type obligation = { ob_id : string; ob_status : ob_status; ob_text : string }

let status_text c = function
  | S_determined v -> Printf.sprintf "a determined answer (%s)" (answer_text c v)
  | S_underdetermined -> "an underdetermined verdict"
  | S_inconsistent -> "an inconsistent case"

let use_label = function
  | Inform -> "to inform the person asking"
  | Deny_benefit -> "to support denying the benefit"

(* Obligations that belong to the case rather than to any one claim. *)
let for_case (c : case) : obligation list =
  if List.length c.family > 1 then
    [
      {
        ob_id = "family-choice";
        ob_status = Outstanding;
        ob_text =
          "Why these assumption sets are the ones worth considering. Robustness is checked only across the family \
           listed; the checker does not judge which sets are admissible.";
      };
    ]
  else []

let kinds_used (inp : input) =
  List.sort_uniq compare (List.map (fun r -> r.rec_kind) inp.record_specs)

let for_claim c ~(use : use) ~(how : Interpret.how) ~(set : assumption_set) ~(family_size : int)
    (inp : input) (res : result) (dep : dependence) (fam : family_result option) : obligation list =
  let out = ref [] in
  let add id st text = out := !out @ [ { ob_id = id; ob_status = st; ob_text = text } ] in
  let st = status_of res.verdict in
  (match st with
  | S_determined v ->
      add "checked" Discharged
        (Printf.sprintf
           "Every history in the declared model that fits the records under the observation rules and the \
            assumption set \"%s\" gives the answer %s. The checker examined all %d histories in the model."
           set.set_label (answer_text c v) res.model_size)
  | S_underdetermined ->
      add "checked" Discharged
        (Printf.sprintf
           "The records, read under the observation rules and the assumption set \"%s\", fit histories that give \
            different answers. Two such histories are shown, and each was checked against every record and assumption."
           set.set_label)
  | S_inconsistent ->
      add "checked" Discharged
        (Printf.sprintf
           "No history in the declared model fits the records under the observation rules and the assumption set \
            \"%s\". No answer about residence is given, so nothing follows vacuously."
           set.set_label));
  (match res.record_reading with
  | Some v when st = S_inconsistent ->
      add "record-reading" Discharged
        (Printf.sprintf
           "Read from the records alone: %s. This reading does not depend on any history, so it stands although no \
            residence history fits the case."
           (answer_text c v))
  | _ -> ());
  (match how with
  | Interpret.Confirmed_by_user -> add "interpretation" Confirmed "The person asking confirmed that the checked question is the one they meant."
  | Interpret.Corrected_by_user _ ->
      add "interpretation" Confirmed "The person asking corrected the proposed reading. The checked question is their correction.");
  (match question_kind inp.question with
  | Record_fact ->
      add "provenance" Outstanding
        "Provenance: the encoded record matches its source document. The checker reads the record as given.";
      if use = Deny_benefit then
        add "use" Outstanding
          "A listed address is a fact about a record. Treating it as a finding about residence requires a rule that \
           makes the listing decisive."
  | Rule_application ->
      add "rule-encoding" Outstanding "Encoding: rule R as encoded matches the agency's written rule.";
      add "provenance" Outstanding "Provenance: the records that rule R consults match their source documents.";
      if use = Deny_benefit then
        add "authority" Outstanding
          "Authority: rule R governs eligibility decisions of this kind for this applicant. The checker establishes \
           what R selects on the encoded records, not whether R may decide the case."
  | World_fact ->
      let kinds = List.map (fun k -> String.lowercase_ascii (kind_label k)) (kinds_used inp) in
      add "observation-rules" Outstanding
        (Printf.sprintf
           "Observation rules: the rules connecting each kind of record to residence are premises of the model and \
            are open to challenge. This case relies on the rules for: %s."
           (String.concat ", " kinds));
      add "reading" Outstanding
        "Reading of the question: residence is taken as month-level residence at a single address.";
      List.iter
        (fun (a, s) ->
          add
            ("assumption:" ^ assumption_key a)
            Outstanding
            (Printf.sprintf "Justify the assumption \"%s\" The verdict depends on it. Without it the checker returns %s."
               (assumption_text a) (status_text c s)))
        dep.assumption_effects;
      if st = S_underdetermined && use = Deny_benefit then
        add "action" Blocking
          "The records do not determine the answer under the stated assumptions, so they cannot support denying the \
           benefit on this ground.");
  (match (st, question_kind inp.question, use) with
  | S_inconsistent, World_fact, _ | S_inconsistent, _, Deny_benefit ->
      add "action" Blocking
        "The encoded case is inconsistent. The conflict among records, observation rules and assumptions must be \
         resolved before the result can support the intended use."
  | S_inconsistent, _, Inform ->
      add "conflict" Outstanding
        "The records conflict under the residence model. What the record lists can be reported, but nothing about \
         residence follows from it until the conflict is resolved."
  | _ -> ());
  (match fam with
  | Some { fam_status = Checked.FamRobust v; _ } when family_size > 1 ->
      add "family" Discharged
        (Printf.sprintf
           "Every assumption set in the family is consistent with the records and determines the same answer (%s)."
           (answer_text c v))
  | Some _ when family_size > 1 ->
      add "family" Outstanding
        (Printf.sprintf
           "The verdict is not robust across the family of assumption sets. Justify why \"%s\" is the right set \
            before relying on the verdict %s."
           set.set_label (use_label use))
  | _ -> ());
  !out
