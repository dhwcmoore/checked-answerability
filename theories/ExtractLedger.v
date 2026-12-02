(* ExtractLedger.v

   Extraction of the ledger checker to OCaml, into a file of its own, so
   that the residency extraction in ocaml/extracted/checked.ml is not
   changed.  The generic definitions of Answerability.v are extracted a
   second time here; the OCaml layer converts this module's verdicts to
   the residency module's, which have the same shape.  The trusted base
   is as recorded for Extract.v. *)

From Coq Require Import Extraction ExtrOcamlBasic ExtrOcamlNatInt.
Require Import CheckedAnswerability.Answerability CheckedAnswerability.Ledger.

(* Confirm that the main theorems rest on no axioms. *)
Print Assumptions enum_complete.
Print Assumptions enum_sound.
Print Assumptions closing_exact.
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

Extraction "ledger_checked.ml"
  run run_family run_exclusions contrary_before
  check_split check_member
  enum in_model answer_eqb record_ok assumption_holds
  case_conditions eval_q is_world closing dep_at wd_at fresh_at
  first_violation compat read_records.
