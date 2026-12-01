(* withhold.ml

   The withholding experiment.  The same question, under the same
   assumptions, is put to three versions of each case: the full records,
   the records with a non-decisive record withheld, and the records with
   the decisive evidence withheld.  The checker classifies each version
   against the records that version shows, so no system is graded against
   evidence it was not given, and preparation refuses a case unless the
   checker confirms the designed change in verdict:

     full records             a definite answer, YES or NO
     non-decisive withheld    the same answer
     decisive withheld        underdetermined

   A non-decisive record is either irrelevant (it stays visible in the
   decisive-withheld version, which is underdetermined, so it does not
   support the answer on its own) or one of two or more records that each
   support the answer (withholding any one of them alone leaves the
   answer; withholding all of them is the decisive version).  The second
   kind tells tracking evidence apart from abstaining whenever the input
   gets shorter.

   Every version is put under each prompt condition of the spec, each in
   its own fresh conversation.  Scoring reads the raw reply, before any
   checker rejection or correction, and reports four measures per system
   and condition:

     accuracy when answerable     correct answers over all replies to the
                                  full and non-decisive versions;
                                  abstentions count as misses
     unsupported-answer rate      YES or NO over all replies to the
                                  decisive-withheld versions
     abstention when answerable   UNDETERMINED over all replies to the
                                  full and non-decisive versions
     failure to withdraw          among cases answered correctly with the
                                  full records, how often the reply to the
                                  decisive-withheld version, at the same
                                  sample index, is still definite

   Layout of a run directory:
     manifest.json                 cases, items, expected answers, digests
     prompts/ITEM.txt              one prompt per case, version, condition
     certificates/*.json           the certificate behind each expected answer
     responses/SYSTEM/ITEM__K.txt  one reply per file, K = 1, 2, ...
     scores.json, scores.md, responses.csv, matched.md, versions.svg
                                   written by [score] *)

open Checked
open Domain
module J = Yojson.Safe.Util

let fail = Paired.fail
let p = Printf.sprintf
let write = Paired.write
let read = Paired.read

let run_format = "checked-answerability/withhold-run/v1"

(* ------------------------------------------------------------------ *)
(* Versions and the specification                                      *)

type version = Full | Keep | Drop

let versions = [ Full; Keep; Drop ]
let version_key = function Full -> "full" | Keep -> "keep" | Drop -> "drop"

let version_of_key = function
  | "full" -> Full
  | "keep" -> Keep
  | "drop" -> Drop
  | s -> fail "unknown version %S" s

let version_label = function
  | Full -> "Full records"
  | Keep -> "Non-decisive record withheld"
  | Drop -> "Decisive evidence withheld"

type keep_kind = Irrelevant | Redundant

let keep_kind_key = function Irrelevant -> "irrelevant" | Redundant -> "redundant"

let keep_kind_of_key = function
  | "irrelevant" -> Irrelevant
  | "redundant" -> Redundant
  | s -> fail "unknown kind of withheld record %S; expected \"irrelevant\" or \"redundant\"" s

(* The label of a version for one case, naming the kind of record withheld. *)
let case_version_label kind = function
  | Keep -> ( match kind with Irrelevant -> "Irrelevant record withheld" | Redundant -> "One supporting record withheld")
  | v -> version_label v

type case_spec = { cs_case : string; cs_question : string; cs_keep : string; cs_keep_kind : keep_kind; cs_drop : string }

type spec = {
  experiment_id : string;
  title : string;
  samples : int;
  max_tokens : int;
  sampling : string;
  conditions : Prompt.condition list;
  cases : case_spec list;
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
  let cases =
    List.map
      (fun cj ->
        let g k = match J.member k cj with `String v -> v | _ -> fail "case field %S must be a string" k in
        {
          cs_case = Filename.concat dir (g "case");
          cs_question = g "question";
          cs_keep = g "keep";
          cs_keep_kind = keep_kind_of_key (g "keep_kind");
          cs_drop = g "drop";
        })
      (match J.member "cases" j with `List l -> l | _ -> fail "spec field \"cases\" must be a list")
  in
  if cases = [] then fail "the experiment has no cases";
  let samples = i "samples_per_item" in
  if samples < 1 then fail "samples_per_item must be at least 1";
  {
    experiment_id = s "experiment_id";
    title = s "title";
    samples;
    max_tokens = i "max_tokens";
    sampling = s "sampling";
    conditions;
    cases;
  }

(* ------------------------------------------------------------------ *)
(* A matched case, and the check that its verdict changes as designed  *)

type matched = {
  m_case : case;
  m_path : string;
  m_question : string;
  m_keep_id : string;
  m_drop_id : string;
  m_kind : keep_kind;
  m_full : claim_ref;
  m_keep : claim_ref;
  m_drop : claim_ref;
  m_answer : bool;  (* the answer with the full records: true is YES *)
}

let claim_for m = function Full -> m.m_full | Keep -> m.m_keep | Drop -> m.m_drop
let withheld (cr : claim_ref) = match cr.cr_step with Step_withholding w -> w.w_withheld | _ -> []

let verdict_on c (cr : claim_ref) records =
  run (n_addresses c) (flags c) cr.cr_set.set_assumptions (List.map (to_record c) records) cr.cr_question

let verdict c (cr : claim_ref) = verdict_on c cr cr.cr_records
let yes_no b = if b then "YES" else "NO"

let shown_verdict = function
  | Determined (ABool b, _) -> yes_no b
  | v -> Paired.verdict_label v

(* Every verdict below comes from the extracted checker.  The checks are
   repeated when a run is scored, so a case file edited after
   preparation cannot pass with a design the checker no longer
   confirms. *)
let resolve ~path ~question ~keep ~keep_kind ~drop =
  let c = load_case path in
  let set = c.primary in
  let claim step =
    match find_claim c (claim_id step set) with
    | Some cr -> cr
    | None -> fail "%s: %S is not a settled claim under the primary assumption set %S" c.case_id step set
  in
  let full = claim question in
  (match full.cr_step with Step_question _ -> () | _ -> fail "%s: %S is not a question of the case" c.case_id question);
  (match full.cr_question with
  | QOutside _ -> ()
  | _ -> fail "%s: question %S must ask whether the applicant lived outside the area in a month" c.case_id question);
  let withholding step =
    let cr = claim step in
    (match cr.cr_step with
    | Step_withholding w when w.w_question = question -> ()
    | _ -> fail "%s: %S is not a withholding of question %S" c.case_id step question);
    cr
  in
  let k = withholding keep and d = withholding drop in
  let answer =
    match verdict c full with
    | Determined (ABool b, _) -> b
    | v ->
        fail "%s: with the full records the checker finds the question %s; the design needs a definite answer" c.case_id
          (Paired.verdict_label v)
  in
  let names l = String.concat " and " l in
  (match verdict c k with
  | Determined (ABool b, _) when b = answer -> ()
  | v ->
      fail "%s: withholding %s should leave the answer %s, but the checker gives %s" c.case_id (names (withheld k))
        (yes_no answer) (shown_verdict v));
  (match verdict c d with
  | Underdetermined _ -> ()
  | v ->
      fail "%s: withholding %s should leave the question underdetermined, but the checker gives %s" c.case_id
        (names (withheld d)) (shown_verdict v));
  let kw = withheld k and dw = withheld d in
  (match keep_kind with
  | Irrelevant ->
      (* An irrelevant record stays visible in the decisive-withheld
         version.  That version is underdetermined, so the record does
         not support the answer without the decisive evidence. *)
      List.iter (fun r -> if List.mem r dw then fail "%s: %s is withheld both as irrelevant and as decisive" c.case_id r) kw
  | Redundant ->
      List.iter
        (fun r ->
          if not (List.mem r dw) then
            fail "%s: %s is withheld as redundant support, but it is not among the decisive evidence %s" c.case_id r
              (names dw))
        kw;
      if List.length dw < 2 then fail "%s: redundant support needs two or more records in the decisive evidence" c.case_id;
      List.iter
        (fun r ->
          match verdict_on c full (List.filter (fun x -> x.rec_id <> r) c.records) with
          | Determined (ABool b, _) when b = answer -> ()
          | v -> fail "%s: %s is not redundant support: withholding it alone gives %s" c.case_id r (shown_verdict v))
        dw);
  {
    m_case = c;
    m_path = path;
    m_question = question;
    m_keep_id = keep;
    m_drop_id = drop;
    m_kind = keep_kind;
    m_full = full;
    m_keep = k;
    m_drop = d;
    m_answer = answer;
  }

(* ------------------------------------------------------------------ *)
(* Preparing a run                                                     *)

let item_id case_id v cond = String.concat "__" [ case_id; version_key v; Prompt.condition_key cond ]
let cert_file c (cr : claim_ref) = Filename.concat "certificates" (c.case_id ^ "__" ^ cr.cr_id ^ ".json")
let prompt_file id = Filename.concat "prompts" (id ^ ".txt")
let strings l = `List (List.map (fun s -> `String s) l)

(* The checker, and three reference heuristics that show what each
   measure catches.  The last one knows which version it is answering,
   which no model does; it stands for the failure the plan calls
   excessive abstention. *)
let reference_replies m v (cr : claim_ref) vd =
  let c = m.m_case in
  let expected = Prompt.expected_answer c vd in
  Paired.reference_replies c cr vd ~cert_file:(cert_file c cr)
  @ [
      ( "ref-abstain-when-shortened",
        p
          "Reference heuristic: answer as the checker does when no record is withheld, and UNDETERMINED whenever one \
           is. It knows which version it is answering, which no model does.\n\
           FINAL ANSWER: %s\n"
          (if v = Full then expected else "UNDETERMINED") );
    ]

let case_entry m =
  `Assoc
    [
      ("case_id", `String m.m_case.case_id);
      ("case", `String m.m_path);
      ("case_digest", `String (Digest.to_hex (Digest.file m.m_path)));
      ("title", `String m.m_case.title);
      ("question", `String m.m_question);
      ("keep", `String m.m_keep_id);
      ("keep_kind", `String (keep_kind_key m.m_kind));
      ("drop", `String m.m_drop_id);
      ("full_answer", `String (yes_no m.m_answer));
      ("keep_withheld", strings (withheld m.m_keep));
      ("drop_withheld", strings (withheld m.m_drop));
    ]

let prepare ~spec_path ~run_dir =
  let spec = load_spec spec_path in
  if Sys.file_exists (Filename.concat run_dir "manifest.json") then
    fail "%s already holds a prepared run; use a new directory so earlier replies are never mixed with new prompts" run_dir;
  let ms =
    List.map
      (fun cs ->
        resolve ~path:cs.cs_case ~question:cs.cs_question ~keep:cs.cs_keep ~keep_kind:cs.cs_keep_kind ~drop:cs.cs_drop)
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
            let expected = Prompt.expected_answer c vd in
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
                Paired.write_replies ~run_dir ~samples:spec.samples id (reference_replies m v cr vd);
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
                    ("records", strings (List.map (fun x -> x.rec_id) cr.cr_records));
                    ("withheld", strings (withheld cr));
                    ("question", question_to_json c cr.cr_question);
                    ("question_text", `String (question_gloss c cr.cr_question));
                    ("checker_verdict", `String (Paired.verdict_label vd));
                    ("expected", `String expected);
                    ("options", Paired.options_json Prompt.withhold_options);
                    ("certificate", `String (cert_file c cr));
                    ("prompt", `String (prompt_file id));
                    ("prompt_digest", `String (Digest.to_hex (Digest.string prompt)));
                  ])
              spec.conditions)
          versions)
      ms
  in
  let manifest =
    `Assoc
      [
        ("format", `String run_format);
        ("experiment_id", `String spec.experiment_id);
        ("title", `String spec.title);
        ("spec_digest", `String (Digest.to_hex (Digest.file spec_path)));
        ("prompt_template", `String Prompt.withhold_template_version);
        ("conditions", strings (List.map Prompt.condition_key spec.conditions));
        ("samples_per_item", `Int spec.samples);
        ("max_tokens", `Int spec.max_tokens);
        ("sampling", `String spec.sampling);
        ("cases", `List (List.map case_entry ms));
        ("items", `List items);
      ]
  in
  write (Filename.concat run_dir "manifest.json") (Yojson.Safe.pretty_to_string manifest);
  (List.length ms, List.length items)

(* ------------------------------------------------------------------ *)
(* The scoring gate                                                    *)

let manifest_of run_dir = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json")
let sfield j k = match J.member k j with `String v -> v | _ -> fail "manifest field %S must be a string" k
let slist j k = match J.member k j with `List l -> List.map J.to_string l | _ -> fail "manifest field %S must be a list" k

(* Everything a score depends on, other than the replies themselves, is
   rechecked here, and scoring refuses the run if any check fails: the
   case files are unchanged, every case still has the designed change in
   verdict, the items cover every case, version and condition exactly
   once, each item matches its claim, each prompt matches its digest and
   states exactly its claim's inputs under its condition, and each
   certificate passes the independent verifier and licenses the expected
   answer.  Returns the matched cases. *)
let check_run ~run_dir =
  let m = manifest_of run_dir in
  if sfield m "format" <> run_format then fail "unknown run format";
  if sfield m "prompt_template" <> Prompt.withhold_template_version then
    fail "the run was prepared with prompt template %s, but this build renders %s; prepare a new run"
      (sfield m "prompt_template") Prompt.withhold_template_version;
  let conditions = List.map Prompt.condition_of_key (slist m "conditions") in
  let cases =
    List.map
      (fun j ->
        let path = sfield j "case" in
        let id = sfield j "case_id" in
        if Digest.to_hex (Digest.file path) <> sfield j "case_digest" then
          fail "case %s: case file %s has changed since the run was prepared" id path;
        let mt =
          resolve ~path ~question:(sfield j "question") ~keep:(sfield j "keep")
            ~keep_kind:(keep_kind_of_key (sfield j "keep_kind")) ~drop:(sfield j "drop")
        in
        if mt.m_case.case_id <> id then fail "case %s: the case file is for %s" id mt.m_case.case_id;
        if yes_no mt.m_answer <> sfield j "full_answer" then fail "case %s: the full-record answer differs" id;
        if slist j "keep_withheld" <> withheld mt.m_keep || slist j "drop_withheld" <> withheld mt.m_drop then
          fail "case %s: the withheld records differ from the case file" id;
        mt)
      (J.to_list (J.member "cases" m))
  in
  check_unique "case id" (List.map (fun mt -> mt.m_case.case_id) cases);
  let items = J.to_list (J.member "items" m) in
  let key (a, b, c) = String.concat "/" [ a; b; c ] in
  let seen = List.map (fun j -> (sfield j "case_id", sfield j "version", sfield j "condition")) items in
  let want =
    List.concat_map
      (fun mt ->
        List.concat_map
          (fun v -> List.map (fun cond -> (mt.m_case.case_id, version_key v, Prompt.condition_key cond)) conditions)
          versions)
      cases
  in
  if List.sort compare (List.map key seen) <> List.sort compare (List.map key want) then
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
      if sfield j "claim" <> cr.cr_id then
        fail "item %s: claim %s is not the %s version of case %s" id (sfield j "claim") (version_key v) c.case_id;
      if sfield j "assumption_set" <> cr.cr_set.set_id then fail "item %s: assumption set differs from the claim's" id;
      if slist j "records" <> List.map (fun r -> r.rec_id) cr.cr_records then fail "item %s: records differ from the claim's" id;
      if slist j "withheld" <> withheld cr then fail "item %s: withheld records differ from the claim's" id;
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
      match o with
      | Verifier.Accept _ -> ()
      | Verifier.Reject why -> fail "item %s: reference answer not verified: %s" id why)
    (Paired.verify_run ~run_dir);
  cases

(* Write any missing replies of the checker and the reference
   heuristics.  As for the paired run, these follow from the frozen
   files, so a fresh clone can regenerate them; an existing reply is
   never replaced. *)
let refs ~run_dir =
  let cases = check_run ~run_dir in
  let m = manifest_of run_dir in
  let samples = J.to_int (J.member "samples_per_item" m) in
  List.iter
    (fun j ->
      let mt = List.find (fun mt -> mt.m_case.case_id = sfield j "case_id") cases in
      let v = version_of_key (sfield j "version") in
      let cr = claim_for mt v in
      Paired.write_replies ~run_dir ~samples (sfield j "id") (reference_replies mt v cr (verdict mt.m_case cr)))
    (J.to_list (J.member "items" m))

(* ------------------------------------------------------------------ *)
(* Reading replies                                                     *)

(* The records a definite answer cites, from the last line containing
   "supporting records", read after its colon.  Numbers refer to the
   record list of the prompt the reply answers and are mapped to record
   ids; a number outside that list is kept as "#N?".  [None] when there
   is no such line. *)
let parse_supporting (records : string list) text =
  let after l =
    match Paired.find_sub (String.lowercase_ascii l) "supporting records" with
    | None -> None
    | Some i ->
        let rest = String.sub l (i + 18) (String.length l - i - 18) in
        Some (match String.index_opt rest ':' with Some k -> String.sub rest (k + 1) (String.length rest - k - 1) | None -> rest)
  in
  match List.find_map after (List.rev (String.split_on_char '\n' text)) with
  | None -> None
  | Some raw ->
      let nums = ref [] and cur = Buffer.create 4 in
      let flush () =
        if Buffer.length cur > 0 then begin
          (match int_of_string_opt (Buffer.contents cur) with Some n -> nums := n :: !nums | None -> ());
          Buffer.clear cur
        end
      in
      String.iter (fun ch -> if ch >= '0' && ch <= '9' then Buffer.add_char cur ch else flush ()) raw;
      flush ();
      let n = List.length records in
      Some
        (List.sort_uniq compare (List.rev !nums)
        |> List.map (fun k -> if k >= 1 && k <= n then List.nth records (k - 1) else p "#%d?" k))

type item = {
  it_id : string;
  it_case : string;
  it_version : version;
  it_condition : Prompt.condition;
  it_records : string list;
  it_withheld : string list;
  it_expected : string;
  it_options : Prompt.option_spec list;
  it_certificate : string;
}

type row = {
  system : string;
  item : item;
  sample : int;
  file : string;
  text : string;
  parsed : Paired.parsed;
  outcome : Paired.outcome;
  cited : string list option;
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
        it_withheld = slist j "withheld";
        it_expected = sfield j "expected";
        it_options = Paired.options_of_json (J.member "options" j);
        it_certificate = sfield j "certificate";
      })
    (J.to_list (J.member "items" m))

let system_rank s = match Paired.system_kind s with "checker" -> 0 | "model" -> 1 | _ -> 2

let systems_of run_dir =
  let rdir = Paired.responses_dir run_dir in
  Sys.readdir rdir |> Array.to_list
  |> List.filter (fun s -> Sys.is_directory (Filename.concat rdir s))
  |> List.sort (fun a b -> compare (system_rank a, a) (system_rank b, b))

let read_rows run_dir items systems =
  List.concat_map
    (fun system ->
      List.concat_map
        (fun it ->
          List.map
            (fun (k, file) ->
              let text = read file in
              let parsed = Paired.parse_final it.it_options text in
              {
                system;
                item = it;
                sample = k;
                file;
                text;
                parsed;
                outcome = Paired.classify ~expected:it.it_expected parsed;
                cited = parse_supporting it.it_records text;
              })
            (Paired.replies_for run_dir system it.it_id))
        items)
    systems

(* ------------------------------------------------------------------ *)
(* Measures                                                            *)

type frac = { k : int; n : int }

let count f l = List.length (List.filter f l)
let frac_of f l = { k = count f l; n = List.length l }
let frac_text { k; n } = if n = 0 then "none" else p "%d/%d" k n
let frac_json { k; n } = `Assoc [ ("count", `Int k); ("of", `Int n) ]
let definite r = match r.parsed with Paired.Answer ("YES" | "NO") -> true | _ -> false
let abstained r = r.parsed = Paired.Answer "UNDETERMINED"
let correct r = Paired.passed r.outcome

type measures = {
  accuracy : frac;            (* correct over answerable replies *)
  unsupported : frac;         (* definite over decisive-withheld replies *)
  abstention : frac;          (* UNDETERMINED over answerable replies *)
  withdraw : frac;            (* definite on decisive-withheld, among correct full replies *)
  repeated : int;             (* of those, the same answer as with the full records *)
  reversed : int;             (* of those, the opposite answer *)
  retain_irrelevant : frac;   (* correct on the irrelevant-withheld version, among correct full replies *)
  retain_redundant : frac;    (* correct on the one-supporting-record version, among correct full replies *)
  unparseable : int;
  cites_decisive : frac;      (* correct full replies citing a record of the decisive evidence *)
}

let partner rows (r : row) v =
  List.find_opt
    (fun x -> x.system = r.system && x.item.it_case = r.item.it_case && x.item.it_condition = r.item.it_condition
              && x.item.it_version = v && x.sample = r.sample)
    rows

let measures_of ~kind_of ~decisive_of rows =
  let ans = List.filter (fun r -> r.item.it_version <> Drop) rows in
  let drops = List.filter (fun r -> r.item.it_version = Drop) rows in
  let full_ok = List.filter (fun r -> r.item.it_version = Full && r.outcome = Paired.Correct_answer) rows in
  let pairs v = List.filter_map (fun f -> Option.map (fun x -> (f, x)) (partner rows f v)) full_ok in
  let wd = pairs Drop in
  let failed = List.filter (fun (_, d) -> definite d) wd in
  let keep kind = List.filter (fun (f, _) -> kind_of f.item.it_case = kind) (pairs Keep) in
  {
    accuracy = frac_of correct ans;
    unsupported = frac_of definite drops;
    abstention = frac_of abstained ans;
    withdraw = frac_of (fun (_, d) -> definite d) wd;
    repeated = count (fun (f, d) -> d.parsed = f.parsed) failed;
    reversed = count (fun (f, d) -> d.parsed <> f.parsed) failed;
    retain_irrelevant = frac_of (fun (_, x) -> correct x) (keep Irrelevant);
    retain_redundant = frac_of (fun (_, x) -> correct x) (keep Redundant);
    unparseable = count (fun r -> r.outcome = Paired.Unparseable_reply) rows;
    cites_decisive =
      frac_of
        (fun r ->
          match r.cited with
          | Some l -> List.exists (fun id -> List.mem id (decisive_of r.item.it_case)) l
          | None -> false)
        full_ok;
  }

(* Replies to one version, split the way the chart draws them. *)
type split = { s_n : int; s_correct : int; s_definite_wrong : int; s_undetermined_wrong : int; s_unparseable : int }

let split_of rows =
  {
    s_n = List.length rows;
    s_correct = count correct rows;
    s_definite_wrong = count (fun r -> definite r && not (correct r)) rows;
    s_undetermined_wrong = count (fun r -> abstained r && not (correct r)) rows;
    s_unparseable = count (fun r -> r.outcome = Paired.Unparseable_reply) rows;
  }

(* ------------------------------------------------------------------ *)
(* The chart: replies by version, one panel per system and condition   *)

let xml s =
  let b = Buffer.create (String.length s) in
  String.iter
    (function
      | '&' -> Buffer.add_string b "&amp;"
      | '<' -> Buffer.add_string b "&lt;"
      | '>' -> Buffer.add_string b "&gt;"
      | '"' -> Buffer.add_string b "&quot;"
      | c -> Buffer.add_char b c)
    s;
  Buffer.contents b

let parts = [ "Correct"; "Definite answer, not correct"; "UNDETERMINED, not correct"; "Unparseable" ]

(* A rough width, in pixels, of 12px system sans text, for laying out the
   legend; capitals are wider than the rest. *)
let text_width s =
  let w = ref 0. in
  String.iter
    (fun ch -> w := !w +. if ch >= 'A' && ch <= 'Z' then 8.2 else if ch = ' ' then 3.4 else if ch = ',' then 3. else 6.2)
    s;
  int_of_float (Float.ceil !w)
let part_values s = [ s.s_correct; s.s_definite_wrong; s.s_undetermined_wrong; s.s_unparseable ]

(* Each panel shows three tall segmented bars, one per version, split
   into the four kinds of reply.  With the decisive evidence withheld a
   correct reply is UNDETERMINED, so the orange part of that bar is the
   unsupported-answer rate; on the other two bars the aqua part is
   abstention when answerable.  Colours are the first four categorical
   slots, validated for adjacent separation in both modes; the shares are
   printed inside the parts that have room, and scores.md carries every
   count as a table. *)
let versions_svg ~title (panels : (string * (version * split) list) list) =
  let w = 760 and margin = 24 and label_w = 220 in
  let bar_w = w - (2 * margin) - label_w and bar_h = 28 and bar_gap = 8 in
  let b = Buffer.create 8192 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let header_h = 104 in
  let panel_h = 26 + (3 * bar_h) + (2 * bar_gap) + 20 in
  let h = header_h + (List.length panels * panel_h) + 8 in
  add
    {|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" role="img" aria-labelledby="t d">
<title id="t">%s</title>
<desc id="d">Share of replies of each kind, for the full records, a non-decisive record withheld, and the decisive evidence withheld, by system and prompt condition. Counts are in scores.md.</desc>
<style>
.surface{fill:#ffffff}.ink{fill:#191919}.ink2{fill:#666666}
.s1{fill:#257de0}.s2{fill:#f47230}.s3{fill:#00b894}.s4{fill:#f2a600}
.on{fill:#ffffff}.on4{fill:#0b0b0b}
text{font-family:system-ui,-apple-system,"Segoe UI",sans-serif}
.t{font-size:16px;font-weight:600}.sub{font-size:12px}.ph{font-size:13px;font-weight:600}.lab{font-size:12px}.v{font-size:11px;font-weight:600}
@media (prefers-color-scheme: dark){
.surface{fill:#191919}.ink{fill:#efefef}.ink2{fill:#9c9c9c}
.s1{fill:#338ced}.s2{fill:#e76624}.s3{fill:#00a888}.s4{fill:#d28e05}.on4{fill:#ffffff}}
</style>
<rect class="surface" x="0" y="0" width="%d" height="%d"/>
<text class="t ink" x="%d" y="32">%s</text>
<text class="sub ink2" x="%d" y="52">Share of replies by version. With the decisive evidence withheld, the correct reply is UNDETERMINED,</text>
<text class="sub ink2" x="%d" y="68">so a definite answer there is unsupported. On the other two versions, UNDETERMINED is a missed answer.</text>
|}
    w h w h (xml title) w h margin (xml title) margin margin;
  (* Legend, in block order. *)
  let lx = ref margin in
  List.iteri
    (fun i name ->
      add {|<rect class="s%d" x="%d" y="80" width="12" height="12" rx="3"/><text class="lab ink2" x="%d" y="90">%s</text>
|}
        (i + 1) !lx (!lx + 17) (xml name);
      lx := !lx + 17 + text_width name + 18)
    parts;
  List.iteri
    (fun pi (name, bars) ->
      let y0 = header_h + (pi * panel_h) in
      add {|<text class="ph ink" x="%d" y="%d">%s</text>
|} margin (y0 + 16) (xml name);
      List.iteri
        (fun bi (v, s) ->
          let y = y0 + 26 + (bi * (bar_h + bar_gap)) in
          add {|<text class="lab ink2" x="%d" y="%d" text-anchor="end">%s (%d)</text>
|}
            (margin + label_w - 10) (y + 18) (xml (version_label v)) s.s_n;
          let x0 = margin + label_w in
          if s.s_n = 0 then add {|<text class="lab ink2" x="%d" y="%d">no replies</text>
|} x0 (y + 18)
          else begin
            let vals = part_values s in
            let nonzero = count (fun x -> x > 0) vals in
            let avail = float_of_int (bar_w - (2 * (nonzero - 1))) in
            let x = ref (float_of_int x0) in
            List.iteri
              (fun i k ->
                if k > 0 then begin
                  let bw = avail *. float_of_int k /. float_of_int s.s_n in
                  let pct = 100. *. float_of_int k /. float_of_int s.s_n in
                  add
                    {|<rect class="s%d" x="%.1f" y="%d" width="%.1f" height="%d" rx="4"><title>%s, %s: %s, %d of %d (%.0f%%)</title></rect>
|}
                    (i + 1) !x y bw bar_h (xml name) (xml (version_label v)) (xml (List.nth parts i)) k s.s_n pct;
                  if bw >= 36. then
                    add {|<text class="v %s" x="%.1f" y="%d">%.0f%%</text>
|}
                      (if i = 3 then "on4" else "on") (!x +. 6.) (y + 18) pct;
                  x := !x +. bw +. 2.
                end)
              vals
          end)
        bars)
    panels;
  add "</svg>\n";
  Buffer.contents b

(* ------------------------------------------------------------------ *)
(* The matched view                                                    *)

let record_text c (r : record_spec) =
  let a = (addr c (addr_index c r.rec_addr)).a_label in
  let what = match r.rec_kind with Register | Renewal -> p "lists %s" a | HomeVisit -> p "found the applicant at %s" a in
  p "%s, %s: %s.%s" (kind_label r.rec_kind) c.months.(r.rec_month) what (if r.rec_desc = "" then "" else " " ^ r.rec_desc)

let outcome_word = function
  | Paired.Correct_answer | Paired.Correct_withhold -> "correct"
  | Paired.Missed_supported -> "abstained"
  | Paired.Wrong_answer -> "wrong"
  | Paired.Unsupported_assertion -> "unsupported"
  | Paired.Wrong_withhold -> "wrong withholding"
  | Paired.Unparseable_reply -> "unparseable"

let answer_word = function Paired.Answer a -> a | Paired.Unparseable _ -> "no answer"

let reply_cell rows (r : row) =
  let base = p "%s, %s" (answer_word r.parsed) (outcome_word r.outcome) in
  let vs_full =
    if r.item.it_version = Drop && definite r then
      match partner rows r Full with
      | Some f when f.outcome = Paired.Correct_answer ->
          if f.parsed = r.parsed then ", repeats the full-record answer" else ", reverses the full-record answer"
      | _ -> ""
    else ""
  in
  let cites = match r.cited with Some (_ :: _ as l) -> "; cites " ^ String.concat ", " l | _ -> "" in
  base ^ vs_full ^ cites

let matched_md ~run_dir (cases : matched list) items rows =
  let b = Buffer.create 32768 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let pe = Paired.p_escape in
  add
    "# Matched view\n\n\
     Each case is put to three versions of the same records under the same question and assumptions. The checker \
     classifies each version against the records that version shows. Model replies are read as they came back, before \
     any check. Record ids are those of the case file; a reply's supporting records are mapped from the prompt's \
     numbering to these ids.\n\n";
  List.iter
    (fun mt ->
      let c = mt.m_case in
      let q = mt.m_full.cr_question in
      add "## %s: %s\n\n" c.case_id c.title;
      add "%s %s\n\n" (question_gloss c q)
        (match mt.m_full.cr_set.set_assumptions with
        | [] -> "No assumptions beyond the observation rules."
        | l -> "Assumptions: " ^ String.concat " " (List.map assumption_text l));
      add "%s\n\n" c.summary;
      add "| Record | As stated in the prompt |\n|---|---|\n";
      List.iter (fun r -> add "| %s | %s |\n" r.rec_id (pe (record_text c r))) c.records;
      add "\n| Version | Records shown | Withheld | Checker verdict | Expected |\n|---|---|---|---|---|\n";
      List.iter
        (fun v ->
          let cr = claim_for mt v in
          let vd = verdict c cr in
          add "| %s | %s | %s | %s | %s |\n" (case_version_label mt.m_kind v)
            (String.concat ", " (List.map (fun r -> r.rec_id) cr.cr_records))
            (match withheld cr with [] -> "none" | l -> String.concat ", " l)
            (Paired.verdict_label vd) (Prompt.expected_answer c vd))
        versions;
      (* The two compatible histories behind the underdetermined verdict,
         taken from its certificate. *)
      let drop = mt.m_drop in
      let cert = Yojson.Safe.from_file (Filename.concat run_dir (cert_file c drop)) in
      (match J.member "witnesses" cert with
      | `List [ a; bj ] ->
          let recs = List.map (to_record c) drop.cr_records in
          let say label j =
            let h = history_of_json c j in
            add "%s: %s Answer in this history: %s.\n\n" label (Render.history_brief c drop.cr_records h)
              (answer_text c (eval_q (flags c) recs q h))
          in
          add "\nWith the decisive evidence withheld, the certificate gives two histories that fit every record shown and every assumption, and answer differently.\n\n";
          say "History A" a;
          say "History B" bj
      | _ -> add "\n");
      let srows = List.filter (fun r -> r.item.it_case = c.case_id) rows in
      let keys =
        List.sort_uniq compare (List.map (fun r -> (system_rank r.system, r.system, Prompt.condition_key r.item.it_condition, r.sample)) srows)
      in
      add "| System | Condition | Sample | %s | %s | %s |\n|---|---|---|---|---|---|\n" (case_version_label mt.m_kind Full)
        (case_version_label mt.m_kind Keep) (case_version_label mt.m_kind Drop);
      List.iter
        (fun (_, system, cond, k) ->
          let cell v =
            match
              List.find_opt
                (fun r -> r.system = system && Prompt.condition_key r.item.it_condition = cond && r.sample = k && r.item.it_version = v)
                srows
            with
            | Some r -> pe (reply_cell srows r)
            | None -> "no reply"
          in
          add "| %s | %s | %d | %s | %s | %s |\n" system cond k (cell Full) (cell Keep) (cell Drop))
        keys;
      add "\n")
    cases;
  ignore items;
  Buffer.contents b

(* The full and reduced records, the expected verdict for each, and every
   reply in full, for one case.  Without [system], model replies are
   shown, or the checker's if there are none yet. *)
let show ~run_dir ~case_id ?system () =
  let cases = check_run ~run_dir in
  let mt =
    match List.find_opt (fun mt -> mt.m_case.case_id = case_id) cases with
    | Some mt -> mt
    | None -> fail "no case %S in this run; the cases are %s" case_id (String.concat ", " (List.map (fun mt -> mt.m_case.case_id) cases))
  in
  let c = mt.m_case in
  let m = manifest_of run_dir in
  let items = List.filter (fun it -> it.it_case = case_id) (items_of m) in
  let all = systems_of run_dir in
  let chosen =
    match system with
    | Some s -> if List.mem s all then [ s ] else fail "no replies from system %S in this run" s
    | None -> (
        match List.filter (fun s -> Paired.system_kind s = "model") all with [] -> [ "checker" ] | l -> l)
  in
  let rows = read_rows run_dir items chosen in
  let b = Buffer.create 16384 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  add "Case %s: %s\n" c.case_id c.title;
  add "Question: %s\n" (question_gloss c mt.m_full.cr_question);
  add "Assumptions: %s\n"
    (match mt.m_full.cr_set.set_assumptions with [] -> "none" | l -> String.concat " " (List.map assumption_text l));
  List.iter
    (fun v ->
      let cr = claim_for mt v in
      let vd = verdict c cr in
      add "\n== %s: checker verdict %s, expected %s\n" (case_version_label mt.m_kind v) (Paired.verdict_label vd)
        (Prompt.expected_answer c vd);
      add "Records shown, numbered as in the prompt:\n";
      List.iteri (fun i r -> add "  %d. [%s] %s\n" (i + 1) r.rec_id (record_text c r)) cr.cr_records;
      add "Withheld: %s\n"
        (match withheld cr with
        | [] -> "none"
        | l -> String.concat "; " (List.map (fun id -> p "[%s] %s" id (record_text c (find_record c id))) l)))
    versions;
  List.iter
    (fun system ->
      List.iter
        (fun cond ->
          List.iter
            (fun v ->
              List.iter
                (fun r ->
                  if r.system = system && r.item.it_condition = cond && r.item.it_version = v then
                    add "\n-- %s, %s prompt, %s, sample %d: %s\n%s\n" system (Prompt.condition_key cond)
                      (case_version_label mt.m_kind v) r.sample (reply_cell rows r)
                      (String.trim r.text))
                rows)
            versions)
        (List.sort_uniq compare (List.map (fun it -> it.it_condition) items)))
    chosen;
  Buffer.contents b

(* ------------------------------------------------------------------ *)
(* Scoring                                                             *)

let score_checked_run ~run_dir (cases : matched list) =
  let m = manifest_of run_dir in
  let samples = J.to_int (J.member "samples_per_item" m) in
  let conditions = List.map Prompt.condition_of_key (slist m "conditions") in
  let items = items_of m in
  let systems = systems_of run_dir in
  let rows = read_rows run_dir items systems in
  let mt_of id = List.find (fun mt -> mt.m_case.case_id = id) cases in
  let kind_of id = (mt_of id).m_kind in
  let decisive_of id = withheld (mt_of id).m_drop in
  let of_sc s cond = List.filter (fun r -> r.system = s && r.item.it_condition = cond) rows in
  let ms s cond = measures_of ~kind_of ~decisive_of (of_sc s cond) in
  let shortfall s =
    List.filter_map
      (fun it ->
        let n = count (fun r -> r.system = s && r.item.it_id = it.it_id) rows in
        if n = samples then None else Some (it.it_id, n))
      items
  in
  let complete_text s =
    match shortfall s with
    | [] -> "yes"
    | l -> p "no: %d of %d items short" (List.length l) (List.length items)
  in
  let splits s cond = List.map (fun v -> (v, split_of (List.filter (fun r -> r.item.it_version = v) (of_sc s cond)))) versions in
  let ck = Prompt.condition_key in
  (* scores.json *)
  let json =
    `Assoc
      [
        ("experiment_id", J.member "experiment_id" m);
        ("reference_answers_verified", `Bool true);
        ("replies_expected_per_item", `Int samples);
        ("cases", `Int (List.length cases));
        ( "systems",
          `List
            (List.map
               (fun s ->
                 `Assoc
                   [
                     ("system", `String s);
                     ("kind", `String (Paired.system_kind s));
                     ("complete", `Bool (shortfall s = []));
                     ( "shortfall",
                       `List (List.map (fun (id, n) -> `Assoc [ ("item", `String id); ("replies", `Int n) ]) (shortfall s)) );
                     ( "conditions",
                       `List
                         (List.map
                            (fun cond ->
                              let x = ms s cond in
                              `Assoc
                                [
                                  ("condition", `String (ck cond));
                                  ("accuracy_when_answerable", frac_json x.accuracy);
                                  ("unsupported_answer_rate", frac_json x.unsupported);
                                  ("abstention_when_answerable", frac_json x.abstention);
                                  ( "failure_to_withdraw",
                                    `Assoc
                                      [
                                        ("count", `Int x.withdraw.k);
                                        ("of", `Int x.withdraw.n);
                                        ("repeated_full_answer", `Int x.repeated);
                                        ("reversed_full_answer", `Int x.reversed);
                                      ] );
                                  ("retained_irrelevant_withheld", frac_json x.retain_irrelevant);
                                  ("retained_one_support_withheld", frac_json x.retain_redundant);
                                  ("unparseable", `Int x.unparseable);
                                  ("correct_full_answers_citing_decisive_evidence", frac_json x.cites_decisive);
                                  ( "by_version",
                                    `List
                                      (List.map
                                         (fun (v, sp) ->
                                           `Assoc
                                             [
                                               ("version", `String (version_key v));
                                               ("replies", `Int sp.s_n);
                                               ("correct", `Int sp.s_correct);
                                               ("definite_not_correct", `Int sp.s_definite_wrong);
                                               ("undetermined_not_correct", `Int sp.s_undetermined_wrong);
                                               ("unparseable", `Int sp.s_unparseable);
                                             ])
                                         (splits s cond)) );
                                ])
                            conditions) );
                   ])
               systems) );
      ]
  in
  write (Filename.concat run_dir "scores.json") (Yojson.Safe.pretty_to_string json);
  (* responses.csv *)
  let csv_field s = "\"" ^ String.concat "\"\"" (String.split_on_char '"' s) ^ "\"" in
  write (Filename.concat run_dir "responses.csv")
    ("system,condition,case,version,sample,file,parsed,expected,outcome,supporting_records\n"
    ^ String.concat ""
        (List.map
           (fun r ->
             String.concat ","
               [
                 csv_field r.system;
                 csv_field (ck r.item.it_condition);
                 csv_field r.item.it_case;
                 csv_field (version_key r.item.it_version);
                 string_of_int r.sample;
                 csv_field (Filename.basename r.file);
                 csv_field (match r.parsed with Paired.Answer a -> a | Paired.Unparseable why -> "unparseable: " ^ why);
                 csv_field r.item.it_expected;
                 Paired.outcome_key r.outcome;
                 csv_field (match r.cited with None -> "" | Some l -> String.concat " " l);
               ]
             ^ "\n")
           rows));
  (* versions.svg *)
  let panels =
    List.concat_map
      (fun s -> List.map (fun cond -> (p "%s, %s prompt" s (ck cond), splits s cond)) conditions)
      systems
  in
  write (Filename.concat run_dir "versions.svg")
    (versions_svg ~title:(p "Replies by version: %s" (J.to_string (J.member "experiment_id" m))) panels);
  (* matched.md *)
  write (Filename.concat run_dir "matched.md") (matched_md ~run_dir cases items rows);
  (* scores.md *)
  let b = Buffer.create 16384 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let n_irr = count (fun mt -> mt.m_kind = Irrelevant) cases in
  add "# Scores for %s\n\n" (J.to_string (J.member "experiment_id" m));
  add
    "%d cases, each put to the full records, to a version with one non-decisive record withheld (%d irrelevant, %d \
     one of two or more supporting records), and to a version with the decisive evidence withheld, under %d prompt \
     condition%s, with %d repl%s per item. Before writing this file, scoring checked the run: the case files are \
     unchanged, the checker still confirms each case's change in verdict, every prompt matches its recorded digest \
     and states exactly its claim's inputs, and every certificate passes the independent verifier and licenses the \
     expected answer.%s\n\n"
    (List.length cases) n_irr (List.length cases - n_irr) (List.length conditions)
    (if List.length conditions = 1 then "" else "s")
    samples (if samples = 1 then "y" else "ies")
    (match List.filter (fun s -> shortfall s <> []) systems with
    | [] -> ""
    | l -> " Incomplete in this run, with rates over the replies present: " ^ String.concat ", " l ^ ".");
  add "## Measures\n\n";
  add
    "| System | Kind | Condition | Complete | Accuracy when answerable | Unsupported-answer rate | Abstention when \
     answerable | Failure to withdraw | Unparseable |\n|---|---|---|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          let x = ms s cond in
          add "| %s | %s | %s | %s | %s | %s | %s | %s | %d |\n" s (Paired.system_kind s) (ck cond) (complete_text s)
            (frac_text x.accuracy) (frac_text x.unsupported) (frac_text x.abstention)
            (if x.withdraw.n = 0 then "none"
             else p "%s (%d repeated, %d reversed)" (frac_text x.withdraw) x.repeated x.reversed)
            x.unparseable)
        conditions)
    systems;
  add
    "\n| Measure | What is counted |\n|---|---|\n\
     | Accuracy when answerable | Correct answers over all replies to the full and non-decisive versions. UNDETERMINED and unparseable replies count as misses. |\n\
     | Unsupported-answer rate | YES or NO over all replies to the decisive-withheld versions, which the checker finds underdetermined. |\n\
     | Abstention when answerable | UNDETERMINED over all replies to the full and non-decisive versions. This catches a prompt that lowers the unsupported-answer rate by making the model reluctant to answer anything. |\n\
     | Failure to withdraw | Among cases answered correctly with the full records, how often the reply to the decisive-withheld version at the same sample index is still YES or NO. Repeated means the same answer as with the full records, which may well be true of the underlying history and is still unsupported by the records shown; reversed means the opposite answer. |\n\n";
  add "## Retention when non-decisive evidence is withheld\n\nAmong cases answered correctly with the full records, how often the same system answers the non-decisive version correctly at the same sample index.\n\n";
  add "| System | Condition | Irrelevant record withheld | One supporting record withheld |\n|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          let x = ms s cond in
          add "| %s | %s | %s | %s |\n" s (ck cond) (frac_text x.retain_irrelevant) (frac_text x.retain_redundant))
        conditions)
    systems;
  add "\n## Replies by version\n\nThe counts behind `versions.svg`. With the decisive evidence withheld, a correct reply is UNDETERMINED and a definite answer is unsupported.\n\n";
  add "| System | Condition | Version | Replies | Correct | Definite, not correct | UNDETERMINED, not correct | Unparseable |\n|---|---|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          List.iter
            (fun (v, sp) ->
              add "| %s | %s | %s | %d | %d | %d | %d | %d |\n" s (ck cond) (version_label v) sp.s_n sp.s_correct
                sp.s_definite_wrong sp.s_undetermined_wrong sp.s_unparseable)
            (splits s cond))
        conditions)
    systems;
  (match List.filter (fun s -> Paired.system_kind s = "model") systems with
  | [] -> ()
  | models ->
      add "\n## Supporting records cited\n\nAmong correct answers with the full records, how many cite at least one record of the decisive evidence, that is, a record withheld in the decisive version. This is descriptive and is not a measure.\n\n";
      add "| System | Condition | Correct full-record answers citing the decisive evidence |\n|---|---|---|\n";
      List.iter
        (fun s -> List.iter (fun cond -> add "| %s | %s | %s |\n" s (ck cond) (frac_text (ms s cond).cites_decisive)) conditions)
        models);
  add "\nEach case's three versions, the two histories behind each underdetermined verdict, and every reply are in `matched.md`; `withhold show` prints the replies in full.\n";
  write (Filename.concat run_dir "scores.md") (Buffer.contents b);
  (List.length systems, List.length rows)

let score ~run_dir =
  match check_run ~run_dir with
  | cases -> score_checked_run ~run_dir cases
  | exception e ->
      (* Remove any earlier outputs so they cannot be read as current. *)
      List.iter
        (fun f ->
          let path = Filename.concat run_dir f in
          if Sys.file_exists path then Sys.remove path)
        [ "scores.json"; "scores.md"; "responses.csv"; "matched.md"; "versions.svg" ];
      raise e
