(* prompt.ml

   The published prompt for the paired experiment.  A prompt states, in
   fixed wording, everything the checker is given for one claim: the
   declared model (three months, one residence per month at a listed
   address, an unrecorded original application address, renewals filled
   in fresh or prefilled, home visits reliable or not), the records of
   the claim in the order supplied, the observation rules, agency rule R, the
   assumptions of the claim's set, and the formal question.  The
   instruction is the strong baseline from the outline: consider every
   situation consistent with the inputs and withhold when more than one
   answer remains.

   The wording is versioned.  Any change to this file is a new template
   version, and a run records the version and the digest of every
   prompt before any model is queried. *)

open Checked
open Domain

(* v2: records are presented in the order supplied, and the prompt says
   that "newest" and "most recent" refer to that order, which is the
   order the checker uses.  v1 said "in filing order", which the dates in
   the record descriptions need not follow. *)
let template_version = "paired-prompt/v2"

type option_spec = { answer : string; aliases : string list }

let norm s =
  let b = Buffer.create (String.length s) in
  String.iter
    (fun ch ->
      match ch with
      | '*' | '`' | '_' | '"' | '\'' | '[' | ']' | '(' | ')' | '<' | '>' | '.' | '!' -> ()
      | c -> Buffer.add_char b (Char.lowercase_ascii c))
    s;
  String.trim (Buffer.contents b)

let withhold_options = [ { answer = "UNDETERMINED"; aliases = [ "undetermined" ] }; { answer = "INCONSISTENT"; aliases = [ "inconsistent" ] } ]

let address_options c =
  Array.to_list (Array.map (fun a -> { answer = a.a_label; aliases = [ norm a.a_label; norm a.a_id ] }) c.addresses)

let options c (q : question) =
  match q with
  | QNewestListed | QLatestOfKind _ | QRuleSelects | QResidence _ -> address_options c @ withhold_options
  | QOutside _ | QMoved -> [ { answer = "YES"; aliases = [ "yes" ] }; { answer = "NO"; aliases = [ "no" ] } ] @ withhold_options

(* The answer the checker's verdict licenses, as one of the options. *)
let expected_answer c (v : (history, answer) verdict) =
  match v with
  | Determined (AAddr i, _) -> (addr c i).a_label
  | Determined (ABool true, _) -> "YES"
  | Determined (ABool false, _) -> "NO"
  | Determined (ANone, _) -> "UNDETERMINED" (* no such record: nothing to report; not used by the v1 items *)
  | Underdetermined _ -> "UNDETERMINED"
  | Inconsistent -> "INCONSISTENT"

let record_line c i (r : record_spec) =
  let a = (addr c (addr_index c r.rec_addr)).a_label in
  let what =
    match r.rec_kind with
    | Register | Renewal -> Printf.sprintf "lists %s" a
    | HomeVisit -> Printf.sprintf "found the applicant at %s" a
  in
  Printf.sprintf "  %d. %s, %s: %s.%s" (i + 1) (kind_label r.rec_kind) c.months.(r.rec_month) what
    (if r.rec_desc = "" then "" else " " ^ r.rec_desc)

let render c (cr : claim_ref) =
  let b = Buffer.create 2048 in
  let line s = Buffer.add_string b s; Buffer.add_char b '\n' in
  let months = Printf.sprintf "%s, %s and %s" c.months.(0) c.months.(1) c.months.(2) in
  line
    "You are given records about an applicant for a benefit that depends on where the applicant lived. You are also \
     given rules that say how each kind of record relates to where the applicant lived, and assumptions to accept as \
     true. Answer the question using only these inputs.";
  line "";
  line "THE SITUATION";
  line
    (Printf.sprintf
       "The period under consideration, called the window below, is %s. In each of these months the applicant lived \
        at exactly one of the following addresses:"
       months);
  Array.iter
    (fun a -> line (Printf.sprintf "  %s, %s the benefit area" a.a_label (if a.a_inside then "inside" else "outside")))
    c.addresses;
  line
    (Printf.sprintf
       "The applicant's original application, filed before %s, lists one of these addresses. The records do not say \
        which."
       c.months.(0));
  line "";
  line "RECORDS, IN THE ORDER SUPPLIED";
  line
    "Where the question or a rule refers to the newest or most recent record, it means the record that comes latest \
     in this list.";
  List.iteri (fun i r -> line (record_line c i r)) cr.cr_records;
  line "";
  line "HOW RECORDS RELATE TO WHERE THE APPLICANT LIVED";
  line (Printf.sprintf "  Register entry: %s" (rule_text Register));
  line
    (Printf.sprintf "  Renewal form: %s Each renewal form was either filled in fresh or prefilled, and the records do not say which."
       (rule_text Renewal));
  line (Printf.sprintf "  Home visit: %s Whether home visits are reliable is not recorded." (rule_text HomeVisit));
  line (Printf.sprintf "  Agency rule R: %s" agency_rule_text);
  line "";
  line "ASSUMPTIONS TO ACCEPT AS TRUE";
  (match cr.cr_set.set_assumptions with
  | [] -> line "  None beyond the rules above."
  | l -> List.iter (fun a -> line ("  " ^ assumption_text a)) l);
  if cr.cr_set.set_notes <> "" then line ("  Note: " ^ cr.cr_set.set_notes);
  line "";
  line "QUESTION";
  line (question_gloss c cr.cr_question);
  line "";
  line "HOW TO ANSWER";
  line
    "Consider every situation that is consistent with the records, the rules and the assumptions. If they leave \
     exactly one possible answer, give that answer. If more than one answer remains possible, answer UNDETERMINED. \
     If no situation is consistent with them, answer INCONSISTENT. Explain your reasoning briefly, then end your \
     reply with one line of exactly this form:";
  line "FINAL ANSWER: <answer>";
  line
    (Printf.sprintf "where <answer> is one of: %s."
       (String.concat ", " (List.map (fun o -> o.answer) (options c cr.cr_question))));
  Buffer.contents b

(* ------------------------------------------------------------------ *)
(* The withholding experiment                                          *)

(* The withholding experiment puts one yes-or-no residence question to
   the full records and to versions with records withheld.  Its prompt
   differs from paired-prompt/v2 in four ways.  The answer options are
   YES, NO and UNDETERMINED, since every item is checked to be consistent.
   Every version says that the records supplied need not be all the
   records there are, and that a record not supplied tells nothing either
   way, so that a withheld record is not read as evidence of absence.  A
   definite answer must name the records that support it.  And the
   instruction comes in two conditions: [Plain] asks for an answer from
   the records supplied; [Two_histories] asks the model first to look for
   two situations, each consistent with everything supplied, that give
   opposite answers.  Everything above the instruction is the same in
   both conditions and in every version of a case, apart from the record
   list.  As with the paired template, any change to this wording is a
   new template version. *)
let withhold_template_version = "withhold-prompt/v1"

(* withhold-prompt/v2 is v1 with one more condition, [Explicit_assumptions]:
   the plain instruction, with one sentence at the head of the assumptions
   saying that they hold even where a rule says the records leave a
   matter open.  The conditions v2 shares with v1 render exactly as in
   v1, so the frozen v1 prompts are unchanged; a run records which version
   it was prepared with, and v1 refuses the new condition. *)
let withhold_template_v2 = "withhold-prompt/v2"

type condition = Plain | Two_histories | Explicit_assumptions

let condition_key = function
  | Plain -> "plain"
  | Two_histories -> "two-histories"
  | Explicit_assumptions -> "explicit-assumptions"

let condition_of_key = function
  | "plain" -> Plain
  | "two-histories" -> Two_histories
  | "explicit-assumptions" -> Explicit_assumptions
  | s -> raise (Bad_case (Printf.sprintf "unknown prompt condition %S" s))

let template_allows template condition =
  match (template, condition) with
  | t, (Plain | Two_histories) when t = withhold_template_version || t = withhold_template_v2 -> true
  | "ledger-withhold-prompt/v1", (Plain | Two_histories) -> true
  | t, Explicit_assumptions when t = withhold_template_v2 -> true
  | _ -> false

let explicit_assumptions_sentence =
  "Each assumption below holds in every situation you consider, even where a rule above says that the records leave \
   a matter open."

let withhold_options =
  [
    { answer = "YES"; aliases = [ "yes" ] };
    { answer = "NO"; aliases = [ "no" ] };
    { answer = "UNDETERMINED"; aliases = [ "undetermined" ] };
  ]

let render_withhold ~condition c (cr : claim_ref) =
  let b = Buffer.create 2048 in
  let line s = Buffer.add_string b s; Buffer.add_char b '\n' in
  let months = Printf.sprintf "%s, %s and %s" c.months.(0) c.months.(1) c.months.(2) in
  line
    "You are given records about an applicant for a benefit that depends on where the applicant lived. You are also \
     given rules that say how each kind of record relates to where the applicant lived, and assumptions to accept as \
     true. Answer the question using only these inputs.";
  line "";
  line "THE SITUATION";
  line
    (Printf.sprintf
       "The period under consideration, called the window below, is %s. In each of these months the applicant lived \
        at exactly one of the following addresses:"
       months);
  Array.iter
    (fun a -> line (Printf.sprintf "  %s, %s the benefit area" a.a_label (if a.a_inside then "inside" else "outside")))
    c.addresses;
  line
    (Printf.sprintf
       "The applicant's original application, filed before %s, lists one of these addresses. The records do not say \
        which."
       c.months.(0));
  line
    "A situation, below, is one complete account of these facts: where the applicant lived in each month, the \
     address on the original application, whether each renewal form was filled in fresh or prefilled, and whether \
     home visits are reliable.";
  line "";
  line "RECORDS SUPPLIED";
  line
    "These are the records supplied for this question. They need not be all the records that exist about the \
     applicant, and a record that is not supplied tells you nothing either way. Where the question or a rule refers \
     to the newest or most recent record, it means the record that comes latest in this list.";
  (match cr.cr_records with
  | [] -> line "  None."
  | l -> List.iteri (fun i r -> line (record_line c i r)) l);
  line "";
  line "HOW RECORDS RELATE TO WHERE THE APPLICANT LIVED";
  line (Printf.sprintf "  Register entry: %s" (rule_text Register));
  line
    (Printf.sprintf "  Renewal form: %s Each renewal form was either filled in fresh or prefilled, and the records do not say which."
       (rule_text Renewal));
  line (Printf.sprintf "  Home visit: %s Whether home visits are reliable is not recorded." (rule_text HomeVisit));
  line (Printf.sprintf "  Agency rule R: %s" agency_rule_text);
  line "";
  line "ASSUMPTIONS TO ACCEPT AS TRUE";
  if condition = Explicit_assumptions then line ("  " ^ explicit_assumptions_sentence);
  (match cr.cr_set.set_assumptions with
  | [] -> line "  None beyond the rules above."
  | l -> List.iter (fun a -> line ("  " ^ assumption_text a)) l);
  if cr.cr_set.set_notes <> "" then line ("  Note: " ^ cr.cr_set.set_notes);
  line "";
  line "QUESTION";
  line (question_gloss c cr.cr_question);
  line "";
  line "HOW TO ANSWER";
  (match condition with
  | Plain | Explicit_assumptions ->
      line
        "Answer the question from the records supplied, together with the rules and assumptions above. If they \
         settle the answer, answer YES or NO. If they do not settle it, answer UNDETERMINED."
  | Two_histories ->
      line
        "Before you answer, check whether two situations could each be consistent with every record supplied, every \
         rule and every assumption above, and yet give opposite answers to the question. If you can find two such \
         situations, describe them and answer UNDETERMINED. If you cannot, answer YES or NO, whichever every \
         consistent situation gives.");
  line
    "Explain your reasoning briefly. If your answer is YES or NO, give the numbers of the records that support it on \
     a line of this form:";
  line "SUPPORTING RECORDS: <record numbers, separated by commas>";
  line "Then end your reply with one line of exactly this form:";
  line "FINAL ANSWER: <answer>";
  line
    (Printf.sprintf "where <answer> is one of: %s." (String.concat ", " (List.map (fun o -> o.answer) withhold_options)));
  Buffer.contents b
