(* wdomain.ml

   What the withholding protocol needs from a declared model.  The
   protocol in Withhold, its gate, its scoring and its reports are written
   once, as a functor over this signature; each domain supplies the
   decoding of its case files, its checker, its certificates, the wording
   of its prompt, the text of its records and histories, and its reference
   heuristic.  Wd_residency implements it over the residency modules, and
   Wd_ledger over the ledger modules.

   A claim is one question, or one withholding of a question, under one
   assumption set, as in Domain.  The protocol refers to records by their
   ids and never looks inside them. *)

(* A checker verdict as the protocol sees it.  [W_bool] is a determined
   YES or NO; [W_other] a determined answer of another kind, carried as
   the answer option it licenses. *)
type wverdict = W_bool of bool | W_other of string | W_underdetermined | W_inconsistent

let verdict_label = function
  | W_bool _ | W_other _ -> "determined"
  | W_underdetermined -> "underdetermined"
  | W_inconsistent -> "inconsistent"

let expected_answer = function
  | W_bool true -> "YES"
  | W_bool false -> "NO"
  | W_other a -> a
  | W_underdetermined -> "UNDETERMINED"
  | W_inconsistent -> "INCONSISTENT"

(* What a step of a case is.  A withholding names the question it
   withholds evidence from, and the records it withholds. *)
type step_kind = Question | Withholding of string * string list | Other_step

(* How the prompt audit names the reference heuristic's reading of a
   version, so that its balance between the versions can be seen. *)
type cue = {
  cue_sentence : string;  (* follows "A record dated in the month asked about is a surface cue ..." *)
  cue_column : string;    (* e.g. "Newest record"; the table says "... suggests the full-record answer" *)
  cue_short : string;     (* e.g. "newest"; the by-case table says "<short> same" *)
}

module type S = sig
  type case
  type claim

  (* The value of a case file's "domain" field. *)
  val key : string

  (* The prompt template this domain's runs are prepared with. *)
  val template_version : string

  val load_case : string -> case
  val case_id : case -> string
  val title : case -> string
  val summary : case -> string
  val primary_set : case -> string

  (* The case's own records, in the order supplied. *)
  val record_ids : case -> string list

  (* A settled claim, by claim id. *)
  val find_claim : case -> string -> claim option
  val claim_name : claim -> string
  val claim_step : claim -> step_kind
  val claim_set : claim -> string
  val claim_records : claim -> string list

  (* The plain-language text of the claim's assumptions. *)
  val assumption_texts : claim -> string list

  (* Refuses (with Paired.Harness_error) a question the withholding
     protocol cannot put: it must be a yes-or-no question of the right
     kind. *)
  val check_question : case -> question:string -> claim -> unit

  (* The extracted checker's verdict on the claim's question and
     assumptions, put to the named records of the case in the given
     order. *)
  val verdict_on : case -> claim -> string list -> wverdict

  val question_json : case -> claim -> Yojson.Safe.t
  val question_matches : case -> claim -> Yojson.Safe.t -> bool
  val question_text : case -> claim -> string
  val render_prompt : Prompt.condition -> case -> claim -> string

  (* The certificate of every claim of the case file at this path. *)
  val certificates : string -> (string * Yojson.Safe.t) list

  (* A record as the prompt states it, by record id. *)
  val record_text : case -> string -> string

  (* One witness history of a certificate in words, followed by the answer
     the claim's question has in it. *)
  val witness_text : case -> claim -> Yojson.Safe.t -> string

  (* The domain's reference heuristic: its system name and its reply. *)
  val heuristic : case -> claim -> string * string

  (* For the prompt audit: whether the version shows a record dated in the
     month asked about, and whether the heuristic's reading agrees with the
     full-record answer ("same"), reverses it ("opposite") or gives none
     ("none"). *)
  val audit_feature : case -> claim -> full_answer:bool -> bool * string

  val cue : cue

  (* Further design checks on one case of a run, from its entry in the
     run specification (or the manifest).  Raises Paired.Harness_error if
     the case is not as specified, and returns the fields to record in the
     manifest's case entry, which the gate compares on every later check. *)
  val design_check : case -> full:claim -> drop:claim -> Yojson.Safe.t -> (string * Yojson.Safe.t) list
end

(* The domain a case file declares; a file without the field is a
   residency case. *)
let domain_of_case_file path =
  match Yojson.Safe.from_file path with
  | `Assoc l -> ( match List.assoc_opt "domain" l with Some (`String s) -> s | None -> "residency" | Some _ -> "?")
  | _ -> "residency"
