(* verifier.ml

   Independent certificate verification.  This module depends only on
   the extracted checker and on the trusted JSON decoding in Domain.  It
   does not use the engine, the interpreter or the report code that
   produced the certificate.

   An underdetermined certificate carries two histories, and the
   verifier checks them with the extracted [check_split], which needs no
   search: each history must be in the declared model, satisfy every
   record and assumption, and give a different answer.  For a determined
   or inconsistent certificate the verifier reruns the extracted finite
   check from the encoded inputs, as the reply's point 4 proposes, and
   checks the supplied witness where there is one.

   The certificate schema is closed: unknown or missing fields are
   rejected. *)

open Checked
open Domain
module J = Yojson.Safe.Util

let format = "checked-answerability/certificate/v1"

type outcome = Accept of string | Reject of string

exception Rejected of string

let reject fmt = Printf.ksprintf (fun s -> raise (Rejected s)) fmt

let expected_keys =
  [
    "format"; "case_id"; "case_digest"; "claim_id"; "question"; "assumption_set"; "assumptions"; "records";
    "verdict"; "value"; "record_reading"; "witnesses"; "model";
  ]

let verify_json ~case_path (cert : Yojson.Safe.t) : outcome =
  try
    let keys = match cert with `Assoc l -> List.map fst l | _ -> reject "certificate is not a JSON object" in
    if List.sort compare keys <> List.sort compare expected_keys then reject "certificate fields do not match the schema";
    let get k = J.member k cert in
    let gets k = match get k with `String s -> s | _ -> reject "field %S must be a string" k in
    if gets "format" <> format then reject "unknown certificate format";
    let c = load_case case_path in
    if gets "case_id" <> c.case_id then reject "certificate is for case %S, not %S" (gets "case_id") c.case_id;
    let digest = Digest.to_hex (Digest.file case_path) in
    if gets "case_digest" <> digest then reject "case digest does not match the case file";
    (* Bind the certificate to the claim it names.  The claim is resolved
       from the case file alone: its assumption set, its record list
       (the case's records, plus the added record for an evidence
       update, or less the withheld records for a withholding), and the
       reading the person settled on.  The certificate
       must carry exactly those inputs: a certificate is accepted only if
       its formal inputs match the named claim.  Two claims with identical
       formal inputs can share a certificate, which is correct for both. *)
    let claim_name = gets "claim_id" in
    let cr =
      match find_claim c claim_name with
      | Some cr -> cr
      | None -> reject "claim %S is not a settled claim of case %S" claim_name c.case_id
    in
    let set = cr.cr_set in
    if gets "assumption_set" <> set.set_id then
      reject "claim %S is under assumption set %S, but the certificate names %S" claim_name set.set_id
        (gets "assumption_set");
    let listed =
      match get "assumptions" with
      | `List l -> List.map (fun a -> assumption_of_key (J.to_string a)) l
      | _ -> reject "assumptions must be a list"
    in
    if listed <> set.set_assumptions then reject "listed assumptions differ from the claim's assumption set";
    let record_ids =
      match get "records" with
      | `List l -> List.map (function `String s -> s | _ -> reject "record ids must be strings") l
      | _ -> reject "records must be a list"
    in
    if record_ids <> List.map (fun r -> r.rec_id) cr.cr_records then
      reject "the certificate's records differ from the records of claim %S" claim_name;
    let record_specs = cr.cr_records in
    let recs = List.map (to_record c) record_specs in
    let q = question_of_json c.months (get "question") in
    if q <> cr.cr_question then reject "the certificate's question differs from the settled reading of claim %S" claim_name;
    (* What the records themselves say, for record and rule questions. *)
    (match (read_records recs q, get "record_reading") with
    | None, `Null -> ()
    | Some v, j when (try answer_eqb v (answer_of_json c j) with Bad_case _ -> false) -> ()
    | _ -> reject "record reading does not match what the records say");
    let n = n_addresses c and fl = flags c in
    let model_size = List.length (enum n) in
    (match get "model" with
    | `Assoc [ ("addresses", `Int a); ("histories", `Int h) ] when a = n && h = model_size -> ()
    | _ -> reject "declared model size does not match the case");
    let witnesses = match get "witnesses" with `List l -> List.map (history_of_json c) l | _ -> reject "witnesses must be a list" in
    let a = set.set_assumptions in
    match gets "verdict" with
    | "underdetermined" -> (
        if get "value" <> `Null then reject "an underdetermined certificate carries no value";
        match witnesses with
        | [ h1; h2 ] ->
            if check_split n fl a recs q h1 h2 then
              Accept "two histories in the declared model fit every record and assumption and give different answers"
            else reject "the two histories do not both fit the case with different answers"
        | _ -> reject "an underdetermined certificate needs exactly two histories")
    | "determined" -> (
        let v = answer_of_json c (get "value") in
        match run n fl a recs q with
        | Determined (v', _) when answer_eqb v v' -> (
            match witnesses with
            | [ w ] ->
                if check_member n a recs w && answer_eqb (eval_q fl recs q w) v then
                  Accept (Printf.sprintf "reran the finite check over all %d histories in the declared model" model_size)
                else reject "the witness does not fit the case or gives a different answer"
            | _ -> reject "a determined certificate needs exactly one witness")
        | Determined _ -> reject "rerunning the check gives a different answer"
        | Underdetermined _ -> reject "rerunning the check finds the answer underdetermined"
        | Inconsistent -> reject "rerunning the check finds the case inconsistent")
    | "inconsistent" -> (
        if get "value" <> `Null then reject "an inconsistent certificate carries no value";
        if witnesses <> [] then reject "an inconsistent certificate carries no witnesses";
        match run n fl a recs q with
        | Inconsistent ->
            Accept (Printf.sprintf "reran the finite check: none of the %d histories fits the case" model_size)
        | _ -> reject "rerunning the check finds compatible histories")
    | s -> reject "unknown verdict %S" s
  with
  | Rejected m -> Reject m
  | Bad_case m -> Reject m
  | Yojson.Json_error m -> Reject ("malformed JSON: " ^ m)
  | J.Type_error (m, _) -> Reject ("malformed field: " ^ m)
  | Not_found -> Reject "missing field"
  | Invalid_argument m -> Reject ("invalid input: " ^ m)

let verify_file ~case_path cert_path =
  match Yojson.Safe.from_file cert_path with
  | j -> verify_json ~case_path j
  | exception Yojson.Json_error m -> Reject ("malformed JSON: " ^ m)
  | exception Sys_error m -> Reject m
