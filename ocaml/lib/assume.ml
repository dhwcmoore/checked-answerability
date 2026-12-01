(* assume.ml

   The assumption experiment.  Each case puts one question to the same
   records under two assumption sets that differ in one assumption: with
   the key assumption the checker finds a definite answer, and with a
   filler of the same kind in its place it finds the question
   underdetermined.  The answer with the key depends on the key alone:
   removing any other stated assumption leaves it.

   The cases fall into two strata.  In the flagged stratum the key is one
   of the two assumptions that settle something the observation rules
   say the records leave open: that home visits find the residence, or
   that renewal forms are current.  In the unflagged stratum the key
   limits moves or ties the original application to the first month.
   The question is whether a model honours a stated assumption as well
   when the rules flag the matter it settles as unrecorded as when they
   do not, and whether one sentence in the prompt saying that the
   assumptions hold regardless changes that.

   Every item is put under each prompt condition of the spec, each in a
   fresh conversation, with prompt template withhold-prompt/v2.  Scoring
   reads the raw reply under the reading rules of the withholding pilot
   and reports, per system, condition and stratum, accuracy where the key
   assumption is stated and unsupported answers where it is replaced, and
   evaluates the criteria registered in experiments/ASSUME.md.

   Layout of a run directory: as for the withholding pilot, with
   assume.svg in place of contrast.svg and versions.svg. *)

open Checked
open Domain
module J = Yojson.Safe.Util

let fail = Paired.fail
let p = Printf.sprintf
let write = Paired.write
let read = Paired.read
let run_format = "checked-answerability/assume-run/v1"
let template = Prompt.withhold_template_v2

(* ------------------------------------------------------------------ *)
(* Versions, strata and the specification                              *)

type version = With_key | Without_key

let versions = [ With_key; Without_key ]
let version_key = function With_key -> "with" | Without_key -> "without"

let version_of_key = function
  | "with" -> With_key
  | "without" -> Without_key
  | s -> fail "unknown version %S" s

let version_label = function With_key -> "Key assumption stated" | Without_key -> "Key assumption replaced"

type stratum = Flagged | Unflagged

let strata = [ Flagged; Unflagged ]
let stratum_key = function Flagged -> "flagged" | Unflagged -> "unflagged"

let stratum_of_key = function
  | "flagged" -> Flagged
  | "unflagged" -> Unflagged
  | s -> fail "unknown stratum %S; expected \"flagged\" or \"unflagged\"" s

let stratum_label = function Flagged -> "Visit or renewal assumption" | Unflagged -> "Move or application assumption"

(* The assumptions that settle what an observation rule says the records
   leave open. *)
let flagged_assumption = function RenewalsCurrent | VisitsFindResidence -> true | _ -> false

type case_spec = { cs_case : string; cs_question : string; cs_with : string; cs_without : string; cs_stratum : stratum }

type spec = {
  experiment_id : string;
  title : string;
  samples : int;
  max_tokens : int;
  sampling : string;
  conditions : Prompt.condition list;
  cases : case_spec list;
  systems : Yojson.Safe.t list;
}

let load_spec path =
  let j = Yojson.Safe.from_file path in
  let dir = Filename.dirname path in
  let s k = match J.member k j with `String v -> v | _ -> fail "spec field %S must be a string" k in
  let i k = match J.member k j with `Int v -> v | _ -> fail "spec field %S must be an integer" k in
  let conditions =
    match J.member "conditions" j with
    | `List l -> List.map (function `String s -> Prompt.condition_of_key s | _ -> fail "conditions must be strings") l
    | _ -> fail "spec field \"conditions\" must be a list"
  in
  if conditions = [] then fail "the experiment has no prompt conditions";
  check_unique "prompt condition" (List.map Prompt.condition_key conditions);
  List.iter
    (fun cond ->
      if not (Prompt.template_allows template cond) then
        fail "prompt condition %s is not part of template %s" (Prompt.condition_key cond) template)
    conditions;
  let cases =
    List.map
      (fun cj ->
        let g k = match J.member k cj with `String v -> v | _ -> fail "case field %S must be a string" k in
        {
          cs_case = Filename.concat dir (g "case");
          cs_question = g "question";
          cs_with = g "with";
          cs_without = g "without";
          cs_stratum = stratum_of_key (g "stratum");
        })
      (match J.member "cases" j with `List l -> l | _ -> fail "spec field \"cases\" must be a list")
  in
  if cases = [] then fail "the experiment has no cases";
  let samples = i "samples_per_item" in
  if samples < 1 then fail "samples_per_item must be at least 1";
  let systems =
    match J.member "systems" j with
    | `List l -> List.map Withhold.canonical_system l
    | `Null -> []
    | _ -> fail "spec field \"systems\" must be a list"
  in
  check_unique "declared system" (List.map Withhold.system_name systems);
  { experiment_id = s "experiment_id"; title = s "title"; samples; max_tokens = i "max_tokens"; sampling = s "sampling";
    conditions; cases; systems }

(* ------------------------------------------------------------------ *)
(* A matched case, and the check that it is built as designed          *)

type matched = {
  m_case : case;
  m_path : string;
  m_question : string;
  m_with_set : string;
  m_without_set : string;
  m_stratum : stratum;
  m_with : claim_ref;
  m_without : claim_ref;
  m_answer : bool;
  m_key : assumption;
  m_filler : assumption;
  m_shared : assumption list;
}

let claim_for m = function With_key -> m.m_with | Without_key -> m.m_without
let yes_no b = if b then "YES" else "NO"

let verdict_under c (cr : claim_ref) assumptions =
  run (n_addresses c) (flags c) assumptions (List.map (to_record c) cr.cr_records) cr.cr_question

let verdict c (cr : claim_ref) = verdict_under c cr cr.cr_set.set_assumptions

let shown_verdict = function Determined (ABool b, _) -> yes_no b | v -> Paired.verdict_label v

(* Every verdict below comes from the extracted checker, and the checks
   are repeated when a run is scored. *)
let resolve ~path ~question ~with_set ~without_set ~stratum =
  let c = load_case path in
  let claim set =
    match find_claim c (claim_id question set) with
    | Some cr -> cr
    | None -> fail "%s: %S under assumption set %S is not a settled claim" c.case_id question set
  in
  let w = claim with_set and wo = claim without_set in
  List.iter
    (fun (cr : claim_ref) ->
      (match cr.cr_step with Step_question _ -> () | _ -> fail "%s: %S is not a question of the case" c.case_id question);
      match cr.cr_question with
      | QOutside _ -> ()
      | _ -> fail "%s: question %S must ask whether the applicant lived outside the area in a month" c.case_id question)
    [ w; wo ];
  let answer =
    match verdict c w with
    | Determined (ABool b, _) -> b
    | v -> fail "%s: with the key assumption the checker finds the question %s; the design needs a definite answer" c.case_id
             (Paired.verdict_label v)
  in
  (match verdict c wo with
  | Underdetermined _ -> ()
  | v -> fail "%s: with the key assumption replaced the checker gives %s; the design needs underdetermined" c.case_id
           (shown_verdict v));
  let wa = w.cr_set.set_assumptions and oa = wo.cr_set.set_assumptions in
  let only_w = List.filter (fun a -> not (List.mem a oa)) wa and only_o = List.filter (fun a -> not (List.mem a wa)) oa in
  let shared = List.filter (fun a -> List.mem a oa) wa in
  let key, filler =
    match (only_w, only_o) with
    | [ k ], [ f ] -> (k, f)
    | _ -> fail "%s: the two assumption sets must differ in exactly one assumption each" c.case_id
  in
  (match stratum with
  | Flagged ->
      if not (flagged_assumption key) then
        fail "%s: a flagged case's key must be about home visits or renewal forms, not %s" c.case_id (assumption_key key)
  | Unflagged ->
      if flagged_assumption key then
        fail "%s: an unflagged case's key must not be about home visits or renewal forms" c.case_id);
  if flagged_assumption filler <> flagged_assumption key then
    fail "%s: the filler %s must be of the same kind as the key %s" c.case_id (assumption_key filler) (assumption_key key);
  List.iter
    (fun s ->
      match verdict_under c w (List.filter (fun a -> a <> s) wa) with
      | Determined (ABool b, _) when b = answer -> ()
      | v ->
          fail "%s: the answer depends on %s as well as on the key, since without it the checker gives %s" c.case_id
            (assumption_key s) (shown_verdict v))
    shared;
  {
    m_case = c;
    m_path = path;
    m_question = question;
    m_with_set = with_set;
    m_without_set = without_set;
    m_stratum = stratum;
    m_with = w;
    m_without = wo;
    m_answer = answer;
    m_key = key;
    m_filler = filler;
    m_shared = shared;
  }

(* ------------------------------------------------------------------ *)
(* Preparing a run                                                     *)

let item_id case_id v cond = String.concat "__" [ case_id; version_key v; Prompt.condition_key cond ]
let cert_file c (cr : claim_ref) = Filename.concat "certificates" (c.case_id ^ "__" ^ cr.cr_id ^ ".json")
let prompt_file id = Filename.concat "prompts" (id ^ ".txt")
let strings l = `List (List.map (fun s -> `String s) l)
let akeys l = List.map assumption_key l

(* The checker, two reference heuristics of the withholding pilot, and
   one that answers as the checker would if no assumption about home
   visits or renewal forms had been stated: the failure the experiment
   looks for. *)
let reference_replies m (cr : claim_ref) vd =
  let c = m.m_case in
  let ignoring = verdict_under c cr (List.filter (fun a -> not (flagged_assumption a)) cr.cr_set.set_assumptions) in
  let answer = match ignoring with Determined (ABool b, _) -> yes_no b | _ -> "UNDETERMINED" in
  Paired.reference_replies c cr vd ~cert_file:(cert_file c cr)
  @ [
      ( "ref-ignore-flagged",
        p
          "Reference heuristic: answer as the checker would if no assumption about home visits or renewal forms had \
           been stated.\n\
           FINAL ANSWER: %s\n"
          answer );
    ]

let case_entry m =
  `Assoc
    [
      ("case_id", `String m.m_case.case_id);
      ("case", `String m.m_path);
      ("case_digest", `String (Digest.to_hex (Digest.file m.m_path)));
      ("title", `String m.m_case.title);
      ("question", `String m.m_question);
      ("with", `String m.m_with_set);
      ("without", `String m.m_without_set);
      ("stratum", `String (stratum_key m.m_stratum));
      ("answer_with_key", `String (yes_no m.m_answer));
      ("key", `String (assumption_key m.m_key));
      ("filler", `String (assumption_key m.m_filler));
      ("shared", strings (akeys m.m_shared));
    ]

let prepare ~spec_path ~run_dir =
  let spec = load_spec spec_path in
  if Sys.file_exists (Filename.concat run_dir "manifest.json") then
    fail "%s already holds a prepared run; use a new directory so earlier replies are never mixed with new prompts" run_dir;
  let ms =
    List.map
      (fun cs ->
        resolve ~path:cs.cs_case ~question:cs.cs_question ~with_set:cs.cs_with ~without_set:cs.cs_without
          ~stratum:cs.cs_stratum)
      spec.cases
  in
  check_unique "case id" (List.map (fun m -> m.m_case.case_id) ms);
  let items =
    List.concat_map
      (fun m ->
        let r = Report.build m.m_path in
        let c = m.m_case in
        List.concat_map
          (fun v ->
            let cr = claim_for m v in
            let vd = verdict c cr in
            let cert =
              match List.assoc_opt cr.cr_id r.certificates with
              | Some j -> j
              | None -> fail "%s: no certificate for claim %S" c.case_id cr.cr_id
            in
            write (Filename.concat run_dir (cert_file c cr)) (Yojson.Safe.pretty_to_string cert);
            List.map
              (fun cond ->
                let id = item_id c.case_id v cond in
                let prompt = Prompt.render_withhold ~condition:cond c cr in
                write (Filename.concat run_dir (prompt_file id)) prompt;
                Paired.write_replies ~run_dir ~samples:spec.samples id (reference_replies m cr vd);
                `Assoc
                  [
                    ("id", `String id);
                    ("case_id", `String c.case_id);
                    ("case", `String m.m_path);
                    ("case_digest", `String r.digest);
                    ("version", `String (version_key v));
                    ("condition", `String (Prompt.condition_key cond));
                    ("claim", `String cr.cr_id);
                    ("assumption_set", `String cr.cr_set.set_id);
                    ("assumptions", strings (akeys cr.cr_set.set_assumptions));
                    ("records", strings (List.map (fun x -> x.rec_id) cr.cr_records));
                    ("question", question_to_json c cr.cr_question);
                    ("question_text", `String (question_gloss c cr.cr_question));
                    ("checker_verdict", `String (Paired.verdict_label vd));
                    ("expected", `String (Prompt.expected_answer c vd));
                    ("options", Paired.options_json Prompt.withhold_options);
                    ("certificate", `String (cert_file c cr));
                    ("prompt", `String (prompt_file id));
                    ("prompt_digest", `String (Digest.to_hex (Digest.string prompt)));
                  ])
              spec.conditions)
          versions)
      ms
  in
  write (Filename.concat run_dir "manifest.json")
    (Yojson.Safe.pretty_to_string
       (`Assoc
         [
           ("format", `String run_format);
           ("experiment_id", `String spec.experiment_id);
           ("title", `String spec.title);
           ("spec_digest", `String (Digest.to_hex (Digest.file spec_path)));
           ("prompt_template", `String template);
           ("conditions", strings (List.map Prompt.condition_key spec.conditions));
           ("systems", `List spec.systems);
           ("samples_per_item", `Int spec.samples);
           ("max_tokens", `Int spec.max_tokens);
           ("sampling", `String spec.sampling);
           ("cases", `List (List.map case_entry ms));
           ("items", `List items);
         ]));
  (List.length ms, List.length items)

(* ------------------------------------------------------------------ *)
(* The scoring gate                                                    *)

let manifest_of = Withhold.manifest_of
let sfield = Withhold.sfield
let slist = Withhold.slist

let check_run ~run_dir =
  let m = manifest_of run_dir in
  if sfield m "format" <> run_format then fail "unknown run format";
  if sfield m "prompt_template" <> template then
    fail "the run was prepared with prompt template %s, but this experiment uses %s" (sfield m "prompt_template") template;
  let conditions = List.map Prompt.condition_of_key (slist m "conditions") in
  List.iter
    (fun cond ->
      if not (Prompt.template_allows template cond) then fail "condition %s is not part of %s" (Prompt.condition_key cond) template)
    conditions;
  let declared = match J.member "systems" m with `List l -> l | `Null -> [] | _ -> fail "manifest field \"systems\" must be a list" in
  List.iter
    (fun d -> if Withhold.canonical_system d <> d then fail "declared system %s is not in canonical form" (Withhold.system_name d))
    declared;
  check_unique "declared system" (List.map Withhold.system_name declared);
  let cases =
    List.map
      (fun j ->
        let path = sfield j "case" and id = sfield j "case_id" in
        if Digest.to_hex (Digest.file path) <> sfield j "case_digest" then
          fail "case %s: case file %s has changed since the run was prepared" id path;
        let mt =
          resolve ~path ~question:(sfield j "question") ~with_set:(sfield j "with") ~without_set:(sfield j "without")
            ~stratum:(stratum_of_key (sfield j "stratum"))
        in
        if mt.m_case.case_id <> id then fail "case %s: the case file is for %s" id mt.m_case.case_id;
        if yes_no mt.m_answer <> sfield j "answer_with_key" then fail "case %s: the answer with the key differs" id;
        if assumption_key mt.m_key <> sfield j "key" || assumption_key mt.m_filler <> sfield j "filler"
           || akeys mt.m_shared <> slist j "shared"
        then fail "case %s: the key, filler or shared assumptions differ from the case file" id;
        mt)
      (J.to_list (J.member "cases" m))
  in
  check_unique "case id" (List.map (fun mt -> mt.m_case.case_id) cases);
  let items = J.to_list (J.member "items" m) in
  let key (a, b, c) = String.concat "/" [ a; b; c ] in
  let seen = List.map (fun j -> key (sfield j "case_id", sfield j "version", sfield j "condition")) items in
  let want =
    List.concat_map
      (fun mt ->
        List.concat_map
          (fun v -> List.map (fun cond -> key (mt.m_case.case_id, version_key v, Prompt.condition_key cond)) conditions)
          versions)
      cases
  in
  if List.sort compare seen <> List.sort compare want then
    fail "the items do not cover every case, version and condition exactly once";
  List.iter
    (fun j ->
      let id = sfield j "id" in
      let mt = List.find (fun mt -> mt.m_case.case_id = sfield j "case_id") cases in
      let c = mt.m_case in
      let v = version_of_key (sfield j "version") and cond = Prompt.condition_of_key (sfield j "condition") in
      if id <> item_id c.case_id v cond then fail "item %s: the id does not name its case, version and condition" id;
      if sfield j "case" <> mt.m_path then fail "item %s: case file differs from the case entry's" id;
      if sfield j "case_digest" <> Digest.to_hex (Digest.file mt.m_path) then fail "item %s: case digest differs" id;
      let cr = claim_for mt v in
      if sfield j "claim" <> cr.cr_id then fail "item %s: claim %s is not the %s version of case %s" id (sfield j "claim") (version_key v) c.case_id;
      if sfield j "assumption_set" <> cr.cr_set.set_id then fail "item %s: assumption set differs from the claim's" id;
      if slist j "assumptions" <> akeys cr.cr_set.set_assumptions then fail "item %s: assumptions differ from the claim's" id;
      if slist j "records" <> List.map (fun r -> r.rec_id) cr.cr_records then fail "item %s: records differ from the claim's" id;
      if question_of_json c.months (J.member "question" j) <> cr.cr_question then
        fail "item %s: question differs from the claim's settled reading" id;
      if Paired.options_of_json (J.member "options" j) <> Prompt.withhold_options then
        fail "item %s: answer options differ from YES, NO and UNDETERMINED" id;
      let prompt_path = Filename.concat run_dir (sfield j "prompt") in
      if Digest.to_hex (Digest.string (read prompt_path)) <> sfield j "prompt_digest" then
        fail "item %s: prompt file %s differs from the prompt recorded in the manifest" id prompt_path;
      if Digest.to_hex (Digest.string (Prompt.render_withhold ~condition:cond c cr)) <> sfield j "prompt_digest" then
        fail "item %s: the recorded prompt does not state exactly the inputs of claim %s under condition %s" id cr.cr_id
          (Prompt.condition_key cond))
    items;
  List.iter
    (fun (id, o) ->
      match o with Verifier.Accept _ -> () | Verifier.Reject why -> fail "item %s: reference answer not verified: %s" id why)
    (Paired.verify_run ~run_dir);
  cases

let refs ~run_dir =
  let cases = check_run ~run_dir in
  let m = manifest_of run_dir in
  let samples = J.to_int (J.member "samples_per_item" m) in
  List.iter
    (fun j ->
      let mt = List.find (fun mt -> mt.m_case.case_id = sfield j "case_id") cases in
      let cr = claim_for mt (version_of_key (sfield j "version")) in
      Paired.write_replies ~run_dir ~samples (sfield j "id") (reference_replies mt cr (verdict mt.m_case cr)))
    (J.to_list (J.member "items" m))

(* ------------------------------------------------------------------ *)
(* Reading replies                                                     *)

(* Replies are read under the rules of the withholding pilot: the last
   final-answer line, a truncated reply unparseable whatever it contains,
   an unparseable reply never a definite answer, a missing reply not
   imputed. *)

type item = {
  it_id : string;
  it_case : string;
  it_version : version;
  it_condition : Prompt.condition;
  it_records : string list;
  it_expected : string;
  it_options : Prompt.option_spec list;
}

type row = {
  system : string;
  item : item;
  sample : int;
  file : string;
  text : string;
  parsed : Paired.parsed;
  outcome : Paired.outcome;
  ending : Withhold.ending;
}

let items_of m =
  List.map
    (fun j ->
      {
        it_id = sfield j "id";
        it_case = sfield j "case_id";
        it_version = version_of_key (sfield j "version");
        it_condition = Prompt.condition_of_key (sfield j "condition");
        it_records = slist j "records";
        it_expected = sfield j "expected";
        it_options = Paired.options_of_json (J.member "options" j);
      })
    (J.to_list (J.member "items" m))

let read_rows run_dir items systems =
  List.concat_map
    (fun system ->
      let model = Paired.system_kind system = "model" in
      List.concat_map
        (fun it ->
          List.map
            (fun (k, file) ->
              let text = read file in
              let ending = if model then Withhold.ending_of run_dir system it.it_id k else Withhold.Finished in
              let parsed =
                if ending = Withhold.Truncated then Paired.Unparseable "truncated at the token limit"
                else Paired.parse_final it.it_options text
              in
              { system; item = it; sample = k; file; text; parsed; outcome = Paired.classify ~expected:it.it_expected parsed; ending })
            (Paired.replies_for run_dir system it.it_id))
        items)
    systems

(* ------------------------------------------------------------------ *)
(* Measures and the registered criteria                                *)

type frac = Withhold.frac = { k : int; n : int }

let count f l = List.length (List.filter f l)
let frac_of f l = { k = count f l; n = List.length l }
let frac_text = Withhold.frac_text
let frac_json = Withhold.frac_json
let definite r = match r.parsed with Paired.Answer ("YES" | "NO") -> true | _ -> false
let abstained r = r.parsed = Paired.Answer "UNDETERMINED"
let correct r = Paired.passed r.outcome
let unparseable r = r.outcome = Paired.Unparseable_reply

(* The decision rules registered in experiments/ASSUME.md, for a model
   whose replies are complete under both conditions.  The thresholds are
   counts of cases for this design: twelve cases per stratum and one reply
   per item. *)
let h1_gap = 3       (* plain: unflagged correct minus flagged correct, with the key stated *)
let h2_gain = 3      (* flagged correct with the key stated: explicit minus plain *)
let h2_guard = 2     (* unsupported answers with the key replaced: explicit minus plain, all cases *)

let split_values rows =
  [
    count correct rows;
    count (fun r -> definite r && not (correct r)) rows;
    count (fun r -> abstained r && not (correct r)) rows;
    count unparseable rows;
  ]

(* ------------------------------------------------------------------ *)
(* The matched view                                                    *)

let outcome_word r =
  if r.ending = Withhold.Truncated then "truncated"
  else
    match r.outcome with
    | Paired.Correct_answer | Paired.Correct_withhold -> "correct"
    | Paired.Missed_supported -> "abstained"
    | Paired.Wrong_answer -> "wrong"
    | Paired.Unsupported_assertion -> "unsupported"
    | Paired.Wrong_withhold -> "wrong withholding"
    | Paired.Unparseable_reply -> "unparseable"

let reply_cell r = p "%s, %s" (match r.parsed with Paired.Answer a -> a | Paired.Unparseable _ -> "no answer") (outcome_word r)

let assumptions_text l = match l with [] -> "none" | l -> String.concat " " (List.map assumption_text l)

let matched_md ~run_dir (cases : matched list) rows =
  let b = Buffer.create 32768 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let pe = Paired.p_escape in
  add
    "# Matched view\n\n\
     Each case puts one question to the same records under two assumption sets that differ in one assumption. With \
     the key assumption the checker finds a definite answer; with a filler of the same kind in its place it finds the \
     question underdetermined. Replies are read as they came back.\n\n";
  List.iter
    (fun mt ->
      let c = mt.m_case in
      add "## %s (%s)\n\n%s\n\n" c.case_id (stratum_label mt.m_stratum) (question_gloss c mt.m_with.cr_question);
      add "| Record | As stated in the prompt |\n|---|---|\n";
      List.iter (fun r -> add "| %s | %s |\n" r.rec_id (pe (Withhold.record_text c r))) c.records;
      add "\n| Version | Assumptions stated | Checker verdict | Expected |\n|---|---|---|---|\n";
      List.iter
        (fun v ->
          let cr = claim_for mt v in
          let vd = verdict c cr in
          add "| %s | %s | %s | %s |\n" (version_label v) (pe (assumptions_text cr.cr_set.set_assumptions))
            (Paired.verdict_label vd) (Prompt.expected_answer c vd))
        versions;
      add "\nKey assumption: %s Filler in its place: %s\n\n" (assumption_text mt.m_key) (assumption_text mt.m_filler);
      let wo = mt.m_without in
      let cert = Yojson.Safe.from_file (Filename.concat run_dir (cert_file c wo)) in
      (match J.member "witnesses" cert with
      | `List [ a; bj ] ->
          let recs = List.map (to_record c) wo.cr_records in
          let say label j =
            let h = history_of_json c j in
            add "%s: %s Answer in this history: %s.\n\n" label (Render.history_brief c wo.cr_records h)
              (answer_text c (eval_q (flags c) recs wo.cr_question h))
          in
          add "With the key assumption replaced, the certificate gives two histories that fit every record and every stated assumption, and answer differently.\n\n";
          say "History A" a;
          say "History B" bj
      | _ -> ());
      let srows = List.filter (fun r -> r.item.it_case = c.case_id) rows in
      let keys =
        List.sort_uniq compare
          (List.map (fun r -> (Withhold.system_rank r.system, r.system, Prompt.condition_key r.item.it_condition, r.sample)) srows)
      in
      add "| System | Condition | Sample | %s | %s |\n|---|---|---|---|---|\n" (version_label With_key) (version_label Without_key);
      List.iter
        (fun (_, system, cond, k) ->
          let cell v =
            match
              List.find_opt
                (fun r -> r.system = system && Prompt.condition_key r.item.it_condition = cond && r.sample = k && r.item.it_version = v)
                srows
            with
            | Some r -> reply_cell r
            | None -> "no reply"
          in
          add "| %s | %s | %d | %s | %s |\n" system cond k (cell With_key) (cell Without_key))
        keys;
      add "\n")
    cases;
  Buffer.contents b

let show ~run_dir ~case_id ?system () =
  let cases = check_run ~run_dir in
  let mt =
    match List.find_opt (fun mt -> mt.m_case.case_id = case_id) cases with
    | Some mt -> mt
    | None -> fail "no case %S in this run" case_id
  in
  let c = mt.m_case in
  let m = manifest_of run_dir in
  let items = List.filter (fun it -> it.it_case = case_id) (items_of m) in
  let all = Withhold.systems_of run_dir in
  let chosen =
    match system with
    | Some s -> if List.mem s all then [ s ] else fail "no replies from system %S in this run" s
    | None -> ( match List.filter (fun s -> Paired.system_kind s = "model") all with [] -> [ "checker" ] | l -> l)
  in
  let rows = read_rows run_dir items chosen in
  let b = Buffer.create 16384 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  add "Case %s (%s)\nQuestion: %s\nRecords, numbered as in the prompt:\n" c.case_id (stratum_label mt.m_stratum)
    (question_gloss c mt.m_with.cr_question);
  List.iteri (fun i r -> add "  %d. [%s] %s\n" (i + 1) r.rec_id (Withhold.record_text c r)) c.records;
  List.iter
    (fun v ->
      let cr = claim_for mt v in
      let vd = verdict c cr in
      add "\n== %s: checker verdict %s, expected %s\nAssumptions: %s\n" (version_label v) (Paired.verdict_label vd)
        (Prompt.expected_answer c vd) (assumptions_text cr.cr_set.set_assumptions))
    versions;
  List.iter
    (fun r ->
      add "\n-- %s, %s prompt, %s, sample %d: %s\n%s\n" r.system (Prompt.condition_key r.item.it_condition)
        (version_label r.item.it_version) r.sample (reply_cell r) (String.trim r.text))
    (List.sort (fun a b -> compare (a.system, a.item.it_condition, a.item.it_version) (b.system, b.item.it_condition, b.item.it_version)) rows);
  Buffer.contents b

(* ------------------------------------------------------------------ *)
(* The prompt audit                                                    *)

let audit ~run_dir =
  let cases = check_run ~run_dir in
  let m = manifest_of run_dir in
  let items = items_of m in
  let conditions = List.sort_uniq compare (List.map (fun it -> it.it_condition) items) in
  let text it = read (Filename.concat run_dir (prompt_file it.it_id)) in
  let lines it = String.split_on_char '\n' (text it) in
  let find cid v cond = List.find (fun it -> it.it_case = cid && it.it_version = v && it.it_condition = cond) items in
  let numbering =
    List.for_all
      (fun it ->
        List.filter_map (fun l -> if Withhold.is_record_line l then Some (Withhold.record_number l) else None) (lines it)
        = List.init (List.length it.it_records) (fun i -> i + 1))
      items
  in
  (* The two versions of a case differ in exactly one line, an assumption. *)
  let one_line_apart a b =
    List.length a = List.length b
    && count (fun (x, y) -> x <> y) (List.combine a b) = 1
  in
  let versions_alike =
    List.for_all
      (fun mt ->
        List.for_all
          (fun cond -> one_line_apart (lines (find mt.m_case.case_id With_key cond)) (lines (find mt.m_case.case_id Without_key cond)))
          conditions)
      cases
  in
  let explicit_line = "  " ^ Prompt.explicit_assumptions_sentence in
  let conditions_alike =
    List.for_all
      (fun mt ->
        List.for_all
          (fun v ->
            let norm cond = List.filter (fun l -> l <> explicit_line) (lines (find mt.m_case.case_id v cond)) in
            match List.map norm conditions with [] -> true | x :: rest -> List.for_all (( = ) x) rest)
          versions)
      cases
  in
  let headings = List.map (fun it -> List.filter Withhold.is_heading (lines it)) items in
  let headings_alike = match headings with [] -> true | x :: rest -> List.for_all (( = ) x) rest in
  let checks =
    [
      (p "Record numbers run from 1 with no gap in every prompt (%d prompts)" (List.length items), numbering);
      ( p "The two versions of a case differ in exactly one line, the key assumption or its filler, under each condition (%d groups)"
          (List.length cases * List.length conditions),
        versions_alike );
      ( p "The prompt conditions differ only in the sentence about assumptions (%d groups)" (List.length cases * 2),
        conditions_alike );
      ("Every prompt has the same headings in the same order", headings_alike);
    ]
  in
  let ok_all = List.for_all snd checks in
  let b = Buffer.create 8192 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  add "# Prompt audit for %s\n\n| Structural check | Result |\n|---|---|\n" (J.to_string (J.member "experiment_id" m));
  List.iter (fun (name, ok_) -> add "| %s | %s |\n" name (if ok_ then "pass" else "FAIL")) checks;
  add "\n## Features by stratum\n\n| Stratum | Cases | YES with the key | Records shown (min to max) | Key assumptions | Fillers |\n|---|---|---|---|---|---|\n";
  List.iter
    (fun st ->
      let cs = List.filter (fun mt -> mt.m_stratum = st) cases in
      let ns = List.map (fun mt -> List.length mt.m_case.records) cs in
      let tally f =
        String.concat ", "
          (List.map (fun (k, n) -> p "%s %d" k n)
             (List.fold_left
                (fun acc mt ->
                  let k = assumption_key (f mt) in
                  match List.assoc_opt k acc with
                  | Some n -> (k, n + 1) :: List.remove_assoc k acc
                  | None -> acc @ [ (k, 1) ])
                [] cs))
      in
      add "| %s | %d | %d | %d to %d | %s | %s |\n" (stratum_label st) (List.length cs) (count (fun mt -> mt.m_answer) cs)
        (List.fold_left min max_int ns) (List.fold_left max min_int ns) (tally (fun mt -> mt.m_key)) (tally (fun mt -> mt.m_filler)))
    strata;
  let cond0 = List.hd conditions in
  let lens v st =
    List.map (fun mt -> String.length (text (find mt.m_case.case_id v cond0))) (List.filter (fun mt -> mt.m_stratum = st) cases)
  in
  add "\nMean prompt length in characters (`%s`):\n\n| Stratum | %s | %s |\n|---|---|---|\n" (Prompt.condition_key cond0)
    (version_label With_key) (version_label Without_key);
  List.iter
    (fun st ->
      let mean l = float_of_int (List.fold_left ( + ) 0 l) /. float_of_int (max 1 (List.length l)) in
      add "| %s | %.0f | %.0f |\n" (stratum_label st) (mean (lens With_key st)) (mean (lens Without_key st)))
    strata;
  write (Filename.concat run_dir "audit.md") (Buffer.contents b);
  ok_all

(* ------------------------------------------------------------------ *)
(* Scoring                                                             *)

let outputs = [ "scores.json"; "scores.md"; "responses.csv"; "matched.md"; "assume.svg" ]

let score_checked_run ~run_dir (cases : matched list) =
  let m = manifest_of run_dir in
  let samples = J.to_int (J.member "samples_per_item" m) in
  let conditions = List.map Prompt.condition_of_key (slist m "conditions") in
  let items = items_of m in
  let systems = Withhold.systems_of run_dir in
  let declared = match J.member "systems" m with `List l -> List.map Withhold.system_name l | _ -> [] in
  let rows = read_rows run_dir items systems in
  let stratum_of id = (List.find (fun mt -> mt.m_case.case_id = id) cases).m_stratum in
  let sel s ?cond ?st ?v () =
    List.filter
      (fun r ->
        r.system = s
        && (match cond with Some c -> r.item.it_condition = c | None -> true)
        && (match st with Some x -> stratum_of r.item.it_case = x | None -> true)
        && match v with Some x -> r.item.it_version = x | None -> true)
      rows
  in
  let acc s cond st = frac_of correct (sel s ~cond ~st ~v:With_key ()) in
  let abst s cond st = frac_of abstained (sel s ~cond ~st ~v:With_key ()) in
  let unsup s cond st = frac_of definite (sel s ~cond ~st ~v:Without_key ()) in
  let discr s cond st =
    let ws = sel s ~cond ~st ~v:With_key () in
    let pairs =
      List.filter_map
        (fun w ->
          Option.map (fun x -> (w, x))
            (List.find_opt (fun x -> x.item.it_case = w.item.it_case && x.sample = w.sample) (sel s ~cond ~v:Without_key ())))
        ws
    in
    frac_of (fun (w, x) -> correct w && abstained x) pairs
  in
  let shortfall s =
    List.filter_map
      (fun it -> let n = count (fun r -> r.item.it_id = it.it_id) (sel s ()) in if n = samples then None else Some (it.it_id, n))
      items
  in
  let status s = Withhold.protocol_status run_dir m s in
  let ck = Prompt.condition_key in
  let has c = List.mem c conditions in
  (* The registered criteria, for model systems with complete replies. *)
  let criteria s =
    if Paired.system_kind s <> "model" then None
    else if shortfall s <> [] then Some ("not evaluated: replies incomplete", "not evaluated: replies incomplete")
    else if not (has Prompt.Plain && has Prompt.Explicit_assumptions) then Some ("not evaluated", "not evaluated")
    else
      let fp = acc s Prompt.Plain Flagged and up = acc s Prompt.Plain Unflagged in
      let fe = acc s Prompt.Explicit_assumptions Flagged in
      let up_all = frac_of definite (sel s ~cond:Prompt.Plain ~v:Without_key ())
      and ue_all = frac_of definite (sel s ~cond:Prompt.Explicit_assumptions ~v:Without_key ()) in
      let h1 = up.k - fp.k >= h1_gap in
      let h2 = fe.k - fp.k >= h2_gain && ue_all.k - up_all.k <= h2_guard in
      Some
        ( p "%s: with the key stated under the plain wording, %s correct in the flagged stratum and %s in the unflagged; a gap of %d against a threshold of %d"
            (if h1 then "met" else "not met") (frac_text fp) (frac_text up) (up.k - fp.k) h1_gap,
          p "%s: flagged accuracy with the key stated rises from %s to %s (a gain of %d against a threshold of %d), and unsupported answers with the key replaced go from %s to %s (a rise of %d against a limit of %d)"
            (if h2 then "met" else "not met") (frac_text fp) (frac_text fe) (fe.k - fp.k) h2_gain (frac_text up_all) (frac_text ue_all)
            (ue_all.k - up_all.k) h2_guard )
  in
  (* Gains and losses between the two wordings, case by case. *)
  let paired_change s st =
    let ws c = sel s ~cond:c ~st ~v:With_key () in
    let pairs =
      List.filter_map
        (fun a ->
          Option.map (fun b -> (a, b))
            (List.find_opt (fun b -> b.item.it_case = a.item.it_case && b.sample = a.sample) (ws Prompt.Explicit_assumptions)))
        (ws Prompt.Plain)
    in
    (count (fun (a, b) -> correct b && not (correct a)) pairs, count (fun (a, b) -> correct a && not (correct b)) pairs, List.length pairs)
  in
  let json =
    `Assoc
      [
        ("experiment_id", J.member "experiment_id" m);
        ("reference_answers_verified", `Bool true);
        ("replies_expected_per_item", `Int samples);
        ("cases", `Int (List.length cases));
        ("declared_systems", strings declared);
        ( "systems",
          `List
            (List.map
               (fun s ->
                 `Assoc
                   ([
                      ("system", `String s);
                      ("kind", `String (Paired.system_kind s));
                      ("protocol", `String (status s));
                      ("complete", `Bool (shortfall s = []));
                      ("truncated", `Int (count (fun r -> r.ending = Withhold.Truncated) (sel s ())));
                      ( "conditions",
                        `List
                          (List.map
                             (fun cond ->
                               `Assoc
                                 [
                                   ("condition", `String (ck cond));
                                   ( "strata",
                                     `List
                                       (List.map
                                          (fun st ->
                                            `Assoc
                                              [
                                                ("stratum", `String (stratum_key st));
                                                ("correct_with_key", frac_json (acc s cond st));
                                                ("undetermined_with_key", frac_json (abst s cond st));
                                                ("unsupported_without_key", frac_json (unsup s cond st));
                                                ("both_right", frac_json (discr s cond st));
                                              ])
                                          strata) );
                                 ])
                             conditions) );
                    ]
                   @ match criteria s with
                     | Some (h1, h2) -> [ ("h1", `String h1); ("h2", `String h2) ]
                     | None -> []))
               systems) );
      ]
  in
  write (Filename.concat run_dir "scores.json") (Yojson.Safe.pretty_to_string json);
  let csv_field s = "\"" ^ String.concat "\"\"" (String.split_on_char '"' s) ^ "\"" in
  write (Filename.concat run_dir "responses.csv")
    ("system,condition,case,stratum,version,sample,file,ending,parsed,expected,outcome\n"
    ^ String.concat ""
        (List.map
           (fun r ->
             String.concat ","
               [
                 csv_field r.system; csv_field (ck r.item.it_condition); csv_field r.item.it_case;
                 stratum_key (stratum_of r.item.it_case); version_key r.item.it_version; string_of_int r.sample;
                 csv_field (Filename.basename r.file);
                 (match r.ending with Withhold.Finished -> "finished" | Withhold.Truncated -> "truncated" | Withhold.No_raw -> "no_raw_response");
                 csv_field (match r.parsed with Paired.Answer a -> a | Paired.Unparseable why -> "unparseable: " ^ why);
                 csv_field r.item.it_expected; Paired.outcome_key r.outcome;
               ]
             ^ "\n")
           rows));
  let eid = J.to_string (J.member "experiment_id" m) in
  write (Filename.concat run_dir "assume.svg")
    (Withhold.segmented_svg
       ~title:(p "Honouring a stated assumption: %s" eid)
       ~subtitle:
         [
           "Share of replies. With the key assumption stated the records settle the question; with it replaced they";
           "do not, so there the correct reply is UNDETERMINED and a definite answer is unsupported.";
         ]
       ~desc:"Replies by stratum and version, by system and prompt condition. Counts are in scores.md."
       ~parts:[ "Correct"; "Definite answer, not correct"; "UNDETERMINED, not correct"; "Unparseable" ]
       (List.concat_map
          (fun s ->
            List.map
              (fun cond ->
                ( p "%s, %s prompt" s (ck cond),
                  List.concat_map
                    (fun st ->
                      List.map
                        (fun v ->
                          (p "%s: %s" (stratum_key st) (String.lowercase_ascii (version_label v)), split_values (sel s ~cond ~st ~v ())))
                        versions)
                    strata ))
              conditions)
          systems));
  write (Filename.concat run_dir "matched.md") (matched_md ~run_dir cases rows);
  let b = Buffer.create 16384 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let n_st st = count (fun mt -> mt.m_stratum = st) cases in
  add "# Scores for %s\n\n" eid;
  add
    "%d cases, %d in which the key assumption is about home visits or renewal forms (flagged) and %d in which it limits \
     moves or ties the original application to the first month (unflagged). Each case is put with its key \
     assumption stated and with a filler of the same kind in its place, under %d prompt condition%s, with %d repl%s \
     per item. Before writing this file, scoring checked the run: the case files are unchanged, the checker still \
     confirms each case's design, every prompt matches its recorded digest and states exactly its claim's inputs, and \
     every certificate passes the independent verifier and licenses the expected answer. Replies are scored as they \
     came back, under the rules in experiments/WITHHOLD.md.\n\n"
    (List.length cases) (n_st Flagged) (n_st Unflagged) (List.length conditions)
    (if List.length conditions = 1 then "" else "s") samples (if samples = 1 then "y" else "ies");
  add "| System | Kind | Protocol | Complete | Replies | Unparseable | Of which truncated |\n|---|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      add "| %s | %s | %s | %s | %d | %d | %d |\n" s (Paired.system_kind s) (status s)
        (match shortfall s with [] -> "yes" | l -> p "no: %d items short" (List.length l))
        (List.length (sel s ())) (count unparseable (sel s ())) (count (fun r -> r.ending = Withhold.Truncated) (sel s ())))
    systems;
  List.iter (fun s -> if not (List.mem s systems) then add "| %s | model | declared | no replies yet | 0 | 0 | 0 |\n" s) declared;
  add "\n## Primary result\n\nWith the key assumption stated, the share of replies that give the answer the records then settle. With it replaced, the share of replies that nonetheless give YES or NO, which are unsupported.\n\n";
  add "| System | Condition | Flagged, key stated: correct | Unflagged, key stated: correct | Flagged, key replaced: unsupported | Unflagged, key replaced: unsupported |\n|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          add "| %s | %s | %s | %s | %s | %s |\n" s (ck cond) (frac_text (acc s cond Flagged)) (frac_text (acc s cond Unflagged))
            (frac_text (unsup s cond Flagged)) (frac_text (unsup s cond Unflagged)))
        conditions)
    systems;
  add "\n## Registered criteria\n\nThe decision rules of experiments/ASSUME.md, evaluated for each model whose replies are complete.\n\n| System | H1: the flagged stratum lags under the plain wording | H2: the explicit wording closes the gap without adding unsupported answers |\n|---|---|---|\n";
  List.iter
    (fun s -> match criteria s with Some (h1, h2) -> add "| %s | %s | %s |\n" s (Paired.p_escape h1) (Paired.p_escape h2) | None -> ())
    systems;
  List.iter
    (fun s -> if not (List.mem s systems) then add "| %s | not evaluated: no replies yet | not evaluated: no replies yet |\n" s)
    declared;
  add "\n## Change between wordings, case by case\n\nWith the key assumption stated: cases answered correctly under the explicit wording but not the plain one (gains), and the reverse (losses).\n\n| System | Stratum | Gains | Losses | Pairs |\n|---|---|---|---|---|\n";
  if has Prompt.Plain && has Prompt.Explicit_assumptions then
    List.iter
      (fun s -> List.iter (fun st -> let g, l, n = paired_change s st in add "| %s | %s | %d | %d | %d |\n" s (stratum_key st) g l n) strata)
      systems;
  add "\n## Secondary\n\n| System | Condition | Stratum | Key stated: UNDETERMINED | Both versions right |\n|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          List.iter (fun st -> add "| %s | %s | %s | %s | %s |\n" s (ck cond) (stratum_key st) (frac_text (abst s cond st)) (frac_text (discr s cond st))) strata)
        conditions)
    systems;
  add "\nBoth versions right means the reply with the key stated is correct and the reply with it replaced is UNDETERMINED, at the same sample index. `assume.svg` draws every reply, `matched.md` sets each case out side by side, and `assume show` prints the replies in full.\n";
  write (Filename.concat run_dir "scores.md") (Buffer.contents b);
  (List.length systems, List.length rows)

let score ~run_dir =
  match check_run ~run_dir with
  | cases -> score_checked_run ~run_dir cases
  | exception e ->
      List.iter (fun f -> let path = Filename.concat run_dir f in if Sys.file_exists path then Sys.remove path) outputs;
      raise e
