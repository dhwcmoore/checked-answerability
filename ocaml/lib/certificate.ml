(* certificate.ml

   The verifier's dispatch.  A certificate names its format, and each
   format has its own independent verifier: Verifier for residency
   certificates and Ledger_verifier for ledger certificates.  Neither depends on the code that produced the
   certificate.  [licensed] reads off the answer option a verified
   certificate licenses, which the gate compares with an item's expected
   answer. *)

module J = Yojson.Safe.Util

let format_of cert = match J.member "format" cert with `String s -> Some s | _ | (exception _) -> None

let verify_file ~case_path cert_path =
  match Yojson.Safe.from_file cert_path with
  | exception Yojson.Json_error m -> Verifier.Reject ("malformed JSON: " ^ m)
  | exception Sys_error m -> Verifier.Reject m
  | cert -> (
      match format_of cert with
      | Some f when f = Verifier.format -> Verifier.verify_json ~case_path cert
      | Some f when f = Ledger_verifier.format -> Ledger_verifier.verify_json ~case_path cert
      | _ -> Verifier.Reject "unknown certificate format")

let licensed ~case_path cert =
  match J.to_string (J.member "verdict" cert) with
  | "determined" when format_of cert = Some Ledger_verifier.format -> (
      match Ledger_domain.answer_of_json (J.member "value" cert) with
      | Ledger_checked.AAmount n -> Ledger_domain.money n
      | Ledger_checked.ABool true -> "YES"
      | Ledger_checked.ABool false -> "NO"
      | Ledger_checked.ANone -> "UNDETERMINED")
  | "determined" -> (
      let c = Domain.load_case case_path in
      match Domain.answer_of_json c (J.member "value" cert) with
      | Checked.AAddr i -> (Domain.addr c i).a_label
      | Checked.ABool true -> "YES"
      | Checked.ABool false -> "NO"
      | Checked.ANone -> "UNDETERMINED")
  | "underdetermined" -> "UNDETERMINED"
  | _ -> "INCONSISTENT"
