(* Extract.v

   Extraction of the residency checker to OCaml.

   The proofs apply to the Gallina definitions on typed inputs.  The
   extraction step, the mapping of nat to OCaml int (ExtrOcamlNatInt),
   and the OCaml JSON layer that builds the typed inputs are part of the
   trusted base, as recorded in the README. *)

From Coq Require Import Extraction ExtrOcamlBasic ExtrOcamlNatInt.
Require Import CheckedAnswerability.Answerability CheckedAnswerability.Residency.

(* Confirm that the main theorems rest on no axioms. *)
Print Assumptions enum_complete.
Print Assumptions run_determined_sound.
Print Assumptions run_underdetermined_sound.
Print Assumptions run_inconsistent_sound.
Print Assumptions evidence_update_sound.
Print Assumptions run_family_robust_sound.
Print Assumptions run_exclusions_sound.
Print Assumptions check_split_sound.
Print Assumptions read_records_constant.
Print Assumptions read_records_agrees.

Extraction Language OCaml.

Extraction "checked.ml"
  run run_family run_exclusions contrary_before
  check_split check_member
  enum in_model answer_eqb record_ok assumption_holds
  case_conditions eval_q is_world moves inside res_at fresh_at
  first_violation compat read_records.
