(* ledger_verifier.ml

   Independent verification of ledger certificates, as Verifier does for
   residency.  This module depends only on the extracted ledger checker
   and on the trusted decoding in Ledger_domain; it does not use the code
   that produced the certificate.  An underdetermined certificate is
   checked with the extracted [check_split], which needs no search; for a
   determined or inconsistent one the extracted finite check is rerun
   from the encoded inputs, and a supplied witness is checked.  The
   schema is closed.

   The checks of the envelope (the schema, the format, the case and its
   digest, and the binding to the claim's assumption set, records and
   question) repeat those of Verifier rather than share code with it.
   Sharing would reopen the verified residency path, whose 4,647 tampered
   certificates are tested, without changing what the ledger experiment
   tests.  If a third domain makes the duplication costly, the envelope
   should be factored out then, with both test suites as the check. *)

open Ledger_checked
open Ledger_domain
module J = Yojson.Safe.Util

let format = "checked-answerability/ledger-certificate/v1"

exception Rejected of string

let reject fmt = Printf.ksprintf (fun s -> raise (Rejected s)) fmt

let expected_keys =
  [
    "format"; "case_id"; "case_digest"; "claim_id"; "question"; "assumption_set"; "assumptions"; "records";
    "verdict"; "value"; "record_reading"; "witnesses"; "model";
  ]

let verify_json ~case_path (cert : Yojson.Safe.t) : Verifier.outcome =
  try
    let keys = match cert with `Assoc l -> List.map fst l | _ -> reject "certificate is not a JSON object" in
    if List.sort compare keys <> List.sort compare expected_keys then reject "certificate fields do not match the schema";
    let get k = J.member k cert in
    let gets k = match get k with `String s -> s | _ -> reject "field %S must be a string" k in
    if gets "format" <> format then reject "unknown certificate format";
    let c = load_case case_path in
    if gets "case_id" <> c.case_id then reject "certificate is for case %S, not %S" (gets "case_id") c.case_id;
    if gets "case_digest" <> Digest.to_hex (Digest.file case_path) then reject "case digest does not match the case file";
    (* Bind the certificate to the claim it names, resolved from the case
       file alone. *)
    let claim_name = gets "claim_id" in
    let cr =
      match find_claim c claim_name with
      | Some cr -> cr
      | None -> reject "claim %S is not a settled claim of case %S" claim_name c.case_id
    in
    if gets "assumption_set" <> cr.cr_set.set_id then
      reject "claim %S is under assumption set %S, but the certificate names %S" claim_name cr.cr_set.set_id
        (gets "assumption_set");
    let listed =
      match get "assumptions" with
      | `List l -> List.map (fun a -> assumption_of_key (J.to_string a)) l
      | _ -> reject "assumptions must be a list"
    in
    if listed <> cr.cr_set.set_assumptions then reject "listed assumptions differ from the claim's assumption set";
    let record_ids =
      match get "records" with
      | `List l -> List.map (function `String s -> s | _ -> reject "record ids must be strings") l
      | _ -> reject "records must be a list"
    in
    if record_ids <> List.map (fun r -> r.rec_id) cr.cr_records then
      reject "the certificate's records differ from the records of claim %S" claim_name;
    let recs = to_records cr.cr_records in
    let q = question_of_json c.months (get "question") in
    if q <> cr.cr_question then reject "the certificate's question differs from the settled reading of claim %S" claim_name;
    (match (read_records recs q, get "record_reading") with
    | None, `Null -> ()
    | Some v, j when (try answer_eqb v (answer_of_json j) with Bad_case _ -> false) -> ()
    | _ -> reject "record reading does not match what the records say");
    let model_size = List.length enum in
    (match get "model" with
    | `Assoc [ ("histories", `Int h) ] when h = model_size -> ()
    | _ -> reject "declared model size does not match the ledger model");
    let witnesses = match get "witnesses" with `List l -> List.map history_of_json l | _ -> reject "witnesses must be a list" in
    let a = cr.cr_set.set_assumptions in
    match gets "verdict" with
    | "underdetermined" -> (
        if get "value" <> `Null then reject "an underdetermined certificate carries no value";
        match witnesses with
        | [ h1; h2 ] ->
            if check_split a recs q h1 h2 then
              Verifier.Accept "two histories in the declared model fit every record and assumption and give different answers"
            else reject "the two histories do not both fit the case with different answers"
        | _ -> reject "an underdetermined certificate needs exactly two histories")
    | "determined" -> (
        let v = answer_of_json (get "value") in
        match run a recs q with
        | Determined (v', _) when answer_eqb v v' -> (
            match witnesses with
            | [ w ] ->
                if check_member a recs w && answer_eqb (eval_q recs q w) v then
                  Verifier.Accept (Printf.sprintf "reran the finite check over all %d histories in the declared model" model_size)
                else reject "the witness does not fit the case or gives a different answer"
            | _ -> reject "a determined certificate needs exactly one witness")
        | Determined _ -> reject "rerunning the check gives a different answer"
        | Underdetermined _ -> reject "rerunning the check finds the answer underdetermined"
        | Inconsistent -> reject "rerunning the check finds the case inconsistent")
    | "inconsistent" -> (
        if get "value" <> `Null then reject "an inconsistent certificate carries no value";
        if witnesses <> [] then reject "an inconsistent certificate carries no witnesses";
        match run a recs q with
        | Inconsistent -> Verifier.Accept (Printf.sprintf "reran the finite check: none of the %d histories fits the case" model_size)
        | _ -> reject "rerunning the check finds compatible histories")
    | s -> reject "unknown verdict %S" s
  with
  | Rejected m -> Verifier.Reject m
  | Bad_case m -> Verifier.Reject m
  | Yojson.Json_error m -> Verifier.Reject ("malformed JSON: " ^ m)
  | J.Type_error (m, _) -> Verifier.Reject ("malformed field: " ^ m)
  | Not_found -> Verifier.Reject "missing field"
  | Invalid_argument m -> Verifier.Reject ("invalid input: " ^ m)
