(* ledger_report.ml

   Ledger certificates.  Every settled claim of a ledger case, each
   question and each withholding of one under each assumption set, is put
   to the extracted ledger checker, and its verdict is written as a
   certificate in the ledger format.  The envelope has the fields of a
   residency certificate; the question, the answer value, the witness
   histories and the declared model are in the ledger's own encoding. *)

open Ledger_checked
open Ledger_domain

let certificate_format = "checked-answerability/ledger-certificate/v1"
let model_size = List.length enum

let run_claim (cr : claim_ref) = run cr.cr_set.set_assumptions (to_records cr.cr_records) cr.cr_question

let certificate c digest (cr : claim_ref) : Yojson.Safe.t =
  let verdict, value, witnesses =
    match run_claim cr with
    | Determined (v, w) -> ("determined", answer_to_json v, [ history_to_json w ])
    | Underdetermined (a, b) -> ("underdetermined", `Null, [ history_to_json a; history_to_json b ])
    | Inconsistent -> ("inconsistent", `Null, [])
  in
  `Assoc
    [
      ("format", `String certificate_format);
      ("case_id", `String c.case_id);
      ("case_digest", `String digest);
      ("claim_id", `String cr.cr_id);
      ("question", question_to_json c cr.cr_question);
      ("assumption_set", `String cr.cr_set.set_id);
      ("assumptions", `List (List.map (fun a -> `String (assumption_key a)) cr.cr_set.set_assumptions));
      ("records", `List (List.map (fun r -> `String r.rec_id) cr.cr_records));
      ("verdict", `String verdict);
      ("value", value);
      ( "record_reading",
        match read_records (to_records cr.cr_records) cr.cr_question with Some v -> answer_to_json v | None -> `Null );
      ("witnesses", `List witnesses);
      ("model", `Assoc [ ("histories", `Int model_size) ]);
    ]

let certificates path =
  let c = load_case path in
  let digest = Digest.to_hex (Digest.file path) in
  List.map (fun cr -> (cr.cr_id, certificate c digest cr)) (claims c)
