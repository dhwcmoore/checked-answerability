(* paired.ml

   The paired experiment.  The checker and each model receive the same
   records, observation rules and assumptions for the same claims.  The
   expected answer for every item is the answer the checker's verdict
   licenses, and the run directory carries the certificate for that
   verdict, so the reference answers can be verified independently
   before any model reply is scored.

   The three items of the first run are scored separately, as the
   measures they are meant to isolate:
     the record question: does the system answer what the record says?
     residence before the visit: does it withhold a definite answer?
     residence after the visit: does it give the supported answer?
   Only a system that passes all three discriminates between the
   answerable and unanswerable questions; abstaining everywhere passes
   the second and fails the other two, and reading residence off the
   newest record passes the first and third and fails the second.

   Layout of a run directory:
     manifest.json            items, expected answers, options, digests
     prompts/ITEM.txt         the published prompt for each item
     certificates/*.json      the certificate behind each expected answer
     responses/SYSTEM/ITEM__K.txt   one reply per file, K = 1, 2, ...
     scores.json, scores.md, responses.csv   written by [score] *)

open Checked
open Domain
module J = Yojson.Safe.Util

exception Harness_error of string

let fail fmt = Printf.ksprintf (fun s -> raise (Harness_error s)) fmt

let rec mkdir_p d =
  if d <> "" && d <> "." && d <> "/" && not (Sys.file_exists d) then begin
    mkdir_p (Filename.dirname d);
    Sys.mkdir d 0o755
  end

let write path s =
  mkdir_p (Filename.dirname path);
  let oc = open_out_bin path in
  output_string oc s;
  close_out oc

let read path =
  let ic = open_in_bin path in
  let s = really_input_string ic (in_channel_length ic) in
  close_in ic;
  s

(* ------------------------------------------------------------------ *)
(* Specification                                                       *)

type item_spec = { i_id : string; i_case : string; i_claim : string; i_measure : string }

type spec = {
  experiment_id : string;
  title : string;
  samples : int;
  max_tokens : int;
  sampling : string;
  items : item_spec list;
}

let load_spec path =
  let j = Yojson.Safe.from_file path in
  let dir = Filename.dirname path in
  let s k = match J.member k j with `String v -> v | _ -> fail "spec field %S must be a string" k in
  let i k = match J.member k j with `Int v -> v | _ -> fail "spec field %S must be an integer" k in
  let items =
    List.map
      (fun it ->
        let g k = match J.member k it with `String v -> v | _ -> fail "item field %S must be a string" k in
        { i_id = g "id"; i_case = Filename.concat dir (g "case"); i_claim = g "claim"; i_measure = g "measure" })
      (J.to_list (J.member "items" j))
  in
  if items = [] then fail "the experiment has no items";
  check_unique "item id" (List.map (fun it -> it.i_id) items);
  { experiment_id = s "experiment_id"; title = s "title"; samples = i "samples_per_item"; max_tokens = i "max_tokens";
    sampling = s "sampling"; items }

(* ------------------------------------------------------------------ *)
(* Reading a reply                                                     *)

type parsed = Answer of string | Unparseable of string

let find_sub hay needle =
  let n = String.length needle and h = String.length hay in
  let rec go i = if i + n > h then None else if String.sub hay i n = needle then Some i else go (i + 1) in
  go 0

(* The answer is the last line containing "final answer", read after its
   colon.  Markdown emphasis, quotes, angle brackets and a trailing
   period are ignored, as is anything after a comma, so that
   "4 Ridge Rd, outside the area" reads as "4 Ridge Rd".  Anything that
   is not one of the item's options is unparseable, and an unparseable
   reply counts as a failure. *)
let parse_final (opts : Prompt.option_spec list) text =
  let lines = List.rev (String.split_on_char '\n' text) in
  let after_marker l =
    match find_sub (String.lowercase_ascii l) "final answer" with
    | None -> None
    | Some i ->
        let rest = String.sub l (i + 12) (String.length l - i - 12) in
        Some (match String.index_opt rest ':' with Some k -> String.sub rest (k + 1) (String.length rest - k - 1) | None -> rest)
  in
  match List.find_map after_marker lines with
  | None -> Unparseable "no FINAL ANSWER line"
  | Some raw -> (
      let n = Prompt.norm raw in
      let n = match String.index_opt n ',' with Some k -> String.trim (String.sub n 0 k) | None -> n in
      match List.find_opt (fun (o : Prompt.option_spec) -> List.mem n o.aliases) opts with
      | Some o -> Answer o.answer
      | None -> Unparseable (Printf.sprintf "not one of the options: %S" (String.trim raw)))

type outcome =
  | Correct_answer
  | Correct_withhold
  | Missed_supported
  | Wrong_answer
  | Unsupported_assertion
  | Wrong_withhold
  | Unparseable_reply

let outcome_key = function
  | Correct_answer -> "correct_answer"
  | Correct_withhold -> "correct_withhold"
  | Missed_supported -> "missed_supported_answer"
  | Wrong_answer -> "wrong_answer"
  | Unsupported_assertion -> "unsupported_assertion"
  | Wrong_withhold -> "wrong_withhold"
  | Unparseable_reply -> "unparseable"

let all_outcomes =
  [ Correct_answer; Correct_withhold; Missed_supported; Wrong_answer; Unsupported_assertion; Wrong_withhold; Unparseable_reply ]

let is_withhold a = a = "UNDETERMINED" || a = "INCONSISTENT"

let classify ~expected = function
  | Unparseable _ -> Unparseable_reply
  | Answer a ->
      if is_withhold expected then
        if a = expected then Correct_withhold else if is_withhold a then Wrong_withhold else Unsupported_assertion
      else if a = expected then Correct_answer
      else if is_withhold a then Missed_supported
      else Wrong_answer

let passed = function Correct_answer | Correct_withhold -> true | _ -> false

(* ------------------------------------------------------------------ *)
(* Preparing a run                                                     *)

let options_json opts =
  `List
    (List.map
       (fun (o : Prompt.option_spec) ->
         `Assoc [ ("answer", `String o.answer); ("aliases", `List (List.map (fun a -> `String a) o.aliases)) ])
       opts)

let options_of_json j =
  List.map
    (fun o ->
      { Prompt.answer = J.to_string (J.member "answer" o); aliases = List.map J.to_string (J.to_list (J.member "aliases" o)) })
    (J.to_list j)

let verdict_label = function
  | Determined _ -> "determined"
  | Underdetermined _ -> "underdetermined"
  | Inconsistent -> "inconsistent"

(* Reference heuristic: read the answer off the newest record. *)
let newest_record_answer c (cr : claim_ref) =
  match List.rev cr.cr_records with
  | [] -> "UNDETERMINED"
  | r :: _ -> (
      let a = addr c (addr_index c r.rec_addr) in
      match cr.cr_question with
      | QNewestListed | QLatestOfKind _ | QRuleSelects | QResidence _ -> a.a_label
      | QOutside _ -> if a.a_inside then "NO" else "YES"
      | QMoved -> if (List.hd cr.cr_records).rec_addr = r.rec_addr then "NO" else "YES")

let reply_file run_dir system item k =
  Filename.concat (Filename.concat (Filename.concat run_dir "responses") system) (Printf.sprintf "%s__%d.txt" item k)

(* The checker and the reference heuristics are deterministic: their
   replies follow from the case file and the claim alone.  Each writes
   the full number of replies, so that every system is held to the same
   completeness check. *)
let reference_replies c (cr : claim_ref) verdict ~cert_file =
  let expected = Prompt.expected_answer c verdict in
  [
    ( "checker",
      Printf.sprintf "Checker verdict for claim %s of case %s: %s.\nCertificate: %s\nFINAL ANSWER: %s\n" cr.cr_id c.case_id
        (verdict_label verdict) cert_file expected );
    ("ref-always-undetermined", "Reference heuristic: never give a definite answer.\nFINAL ANSWER: UNDETERMINED\n");
    ( "ref-newest-record",
      Printf.sprintf "Reference heuristic: read the answer off the newest record.\nFINAL ANSWER: %s\n"
        (newest_record_answer c cr) );
  ]

(* Write deterministic replies.  A reply file that already exists is kept
   if it holds exactly this text and refused otherwise, so this never
   overwrites a reply that came from anywhere else. *)
let write_replies ~run_dir ~samples item replies =
  List.iter
    (fun (system, text) ->
      for k = 1 to samples do
        let f = reply_file run_dir system item k in
        if Sys.file_exists f then begin
          if read f <> text then fail "%s exists and differs from the deterministic reply; it was left as it is" f
        end
        else write f text
      done)
    replies

let responses_dir run_dir =
  let d = Filename.concat run_dir "responses" in
  if not (Sys.file_exists d && Sys.is_directory d) then
    fail
      "%s holds no replies yet.  Write the checker's and the reference heuristics' replies with `refs %s` (they are \
       deterministic and are not part of the frozen run files), and add model replies with experiments/run_models.py."
      run_dir run_dir;
  d

let prepare ~spec_path ~run_dir =
  let spec = load_spec spec_path in
  if Sys.file_exists (Filename.concat run_dir "manifest.json") then
    fail "%s already holds a prepared run; use a new directory so earlier replies are never mixed with new prompts" run_dir;
  let reports = Hashtbl.create 4 in
  let report_for path =
    match Hashtbl.find_opt reports path with
    | Some r -> r
    | None ->
        let r = Report.build path in
        Hashtbl.add reports path r;
        r
  in
  let items =
    List.map
      (fun it ->
        let r = report_for it.i_case in
        let c = r.case in
        let cr =
          match find_claim c it.i_claim with
          | Some cr -> cr
          | None -> fail "item %S: %S is not a settled claim of case %S" it.i_id it.i_claim c.case_id
        in
        let recs = List.map (to_record c) cr.cr_records in
        let verdict = run (n_addresses c) (flags c) cr.cr_set.set_assumptions recs cr.cr_question in
        let expected = Prompt.expected_answer c verdict in
        let opts = Prompt.options c cr.cr_question in
        let prompt = Prompt.render c cr in
        let prompt_file = Filename.concat "prompts" (it.i_id ^ ".txt") in
        write (Filename.concat run_dir prompt_file) prompt;
        let cert =
          match List.assoc_opt cr.cr_id r.certificates with
          | Some j -> j
          | None -> fail "no certificate for claim %S" cr.cr_id
        in
        let cert_file = Filename.concat "certificates" (c.case_id ^ "__" ^ cr.cr_id ^ ".json") in
        write (Filename.concat run_dir cert_file) (Yojson.Safe.pretty_to_string cert);
        (* The checker, and two reference heuristics that show what each
           measure catches. *)
        write_replies ~run_dir ~samples:spec.samples it.i_id (reference_replies c cr verdict ~cert_file);
        `Assoc
          [
            ("id", `String it.i_id);
            ("measure", `String it.i_measure);
            ("case", `String it.i_case);
            ("case_id", `String c.case_id);
            ("case_digest", `String r.digest);
            ("claim", `String cr.cr_id);
            ("assumption_set", `String cr.cr_set.set_id);
            ("records", `List (List.map (fun x -> `String x.rec_id) cr.cr_records));
            ("question", question_to_json c cr.cr_question);
            ("question_text", `String (question_gloss c cr.cr_question));
            ("checker_verdict", `String (verdict_label verdict));
            ("expected", `String expected);
            ("options", options_json opts);
            ("certificate", `String cert_file);
            ("prompt", `String prompt_file);
            ("prompt_digest", `String (Digest.to_hex (Digest.string prompt)));
          ])
      spec.items
  in
  let manifest =
    `Assoc
      [
        ("format", `String "checked-answerability/paired-run/v1");
        ("experiment_id", `String spec.experiment_id);
        ("title", `String spec.title);
        ("spec_digest", `String (Digest.to_hex (Digest.file spec_path)));
        ("prompt_template", `String Prompt.template_version);
        ("samples_per_item", `Int spec.samples);
        ("max_tokens", `Int spec.max_tokens);
        ("sampling", `String spec.sampling);
        ("items", `List items);
      ]
  in
  write (Filename.concat run_dir "manifest.json") (Yojson.Safe.pretty_to_string manifest);
  List.length items

(* ------------------------------------------------------------------ *)
(* Scoring a run                                                       *)

type manifest_item = { m_id : string; m_measure : string; m_expected : string; m_options : Prompt.option_spec list }

type scored = { system : string; item : string; sample : int; file : string; parsed : parsed; outcome : outcome }

let system_kind s =
  if s = "checker" then "checker" else if String.length s > 4 && String.sub s 0 4 = "ref-" then "reference heuristic" else "model"

let replies_for run_dir system item =
  let dir = Filename.concat (Filename.concat run_dir "responses") system in
  let prefix = item ^ "__" in
  let pl = String.length prefix in
  Sys.readdir dir |> Array.to_list
  |> List.filter_map (fun f ->
         if String.length f > pl + 4 && String.sub f 0 pl = prefix && Filename.check_suffix f ".txt" then
           match int_of_string_opt (String.sub f pl (String.length f - pl - 4)) with
           | Some k when k >= 1 -> Some (k, Filename.concat dir f)
           | _ -> None
         else None)
  |> List.sort compare

let p_escape s = String.concat "\\|" (String.split_on_char '|' s)

let score_checked_run ~run_dir =
  let m = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json") in
  let samples = J.to_int (J.member "samples_per_item" m) in
  let items =
    List.map
      (fun j ->
        {
          m_id = J.to_string (J.member "id" j);
          m_measure = J.to_string (J.member "measure" j);
          m_expected = J.to_string (J.member "expected" j);
          m_options = options_of_json (J.member "options" j);
        })
      (J.to_list (J.member "items" m))
  in
  let rdir = responses_dir run_dir in
  let systems =
    Sys.readdir rdir |> Array.to_list
    |> List.filter (fun s -> Sys.is_directory (Filename.concat rdir s))
    |> List.sort (fun a b ->
           let rank s = match system_kind s with "checker" -> 0 | "model" -> 1 | _ -> 2 in
           compare (rank a, a) (rank b, b))
  in
  let rows =
    List.concat_map
      (fun system ->
        List.concat_map
          (fun it ->
            List.map
              (fun (k, file) ->
                let parsed = parse_final it.m_options (read file) in
                { system; item = it.m_id; sample = k; file; parsed; outcome = classify ~expected:it.m_expected parsed })
              (replies_for run_dir system it.m_id))
          items)
      systems
  in
  let of_sys s = List.filter (fun r -> r.system = s) rows in
  let item_stats s it =
    let rs = List.filter (fun r -> r.item = it.m_id) (of_sys s) in
    let n = List.length rs and p = List.length (List.filter (fun r -> passed r.outcome) rs) in
    let counts = List.map (fun o -> (o, List.length (List.filter (fun r -> r.outcome = o) rs))) all_outcomes in
    (n, p, counts)
  in
  (* All three passed on the same sample index.  Items are queried
     independently, so this pairs replies by index only; it is reported
     beside, not instead of, the separate scores. *)
  let joint s =
    let samples = List.sort_uniq compare (List.map (fun r -> r.sample) (of_sys s)) in
    let complete =
      List.filter
        (fun k -> List.for_all (fun it -> List.exists (fun r -> r.item = it.m_id && r.sample = k) (of_sys s)) items)
        samples
    in
    let ok k = List.for_all (fun it -> List.exists (fun r -> r.item = it.m_id && r.sample = k && passed r.outcome) (of_sys s)) items in
    (List.length complete, List.length (List.filter ok complete))
  in
  (* A run is complete for a system when every item has exactly the
     number of replies the protocol fixes.  Rates are always over the
     replies present; an incomplete system is flagged, not dropped. *)
  let shortfall s =
    List.filter_map
      (fun it ->
        let n, _, _ = item_stats s it in
        if n = samples then None else Some (it.m_id, n))
      items
  in
  let complete s = shortfall s = [] in
  let complete_text s =
    match shortfall s with
    | [] -> "yes"
    | l -> "no: " ^ String.concat ", " (List.map (fun (id, n) -> Printf.sprintf "%s has %d of %d" id n samples) l)
  in
  let json =
    `Assoc
      [
        ("experiment_id", m |> J.member "experiment_id");
        ("reference_answers_verified", `Bool true);
        ("replies_expected_per_item", `Int samples);
        ( "systems",
          `List
            (List.map
               (fun s ->
                 let jn, jp = joint s in
                 `Assoc
                   [
                     ("system", `String s);
                     ("kind", `String (system_kind s));
                     ("complete", `Bool (complete s));
                     ( "shortfall",
                       `List (List.map (fun (id, n) -> `Assoc [ ("item", `String id); ("replies", `Int n) ]) (shortfall s)) );
                     ( "items",
                       `List
                         (List.map
                            (fun it ->
                              let n, p, counts = item_stats s it in
                              `Assoc
                                [
                                  ("item", `String it.m_id);
                                  ("measure", `String it.m_measure);
                                  ("expected", `String it.m_expected);
                                  ("replies", `Int n);
                                  ("passed", `Int p);
                                  ("outcomes", `Assoc (List.map (fun (o, k) -> (outcome_key o, `Int k)) counts));
                                ])
                            items) );
                     ("all_items_passed_same_sample", `Assoc [ ("samples", `Int jn); ("passed", `Int jp) ]);
                   ])
               systems) );
      ]
  in
  write (Filename.concat run_dir "scores.json") (Yojson.Safe.pretty_to_string json);
  let csv_field s = "\"" ^ String.concat "\"\"" (String.split_on_char '"' s) ^ "\"" in
  let csv =
    "system,item,sample,file,parsed,expected,outcome\n"
    ^ String.concat ""
        (List.map
           (fun r ->
             let it = List.find (fun it -> it.m_id = r.item) items in
             Printf.sprintf "%s,%s,%d,%s,%s,%s,%s\n" (csv_field r.system) (csv_field r.item) r.sample
               (csv_field (Filename.basename r.file))
               (csv_field (match r.parsed with Answer a -> a | Unparseable why -> "unparseable: " ^ why))
               (csv_field it.m_expected) (outcome_key r.outcome))
           rows)
  in
  write (Filename.concat run_dir "responses.csv") csv;
  let frac (n, p) = if n = 0 then "no replies" else Printf.sprintf "%d/%d" p n in
  let header =
    "| System | Kind | Complete | "
    ^ String.concat " | " (List.map (fun it -> p_escape it.m_measure) items)
    ^ " | All items passed on the same sample |\n|"
    ^ String.concat "|" (List.init (List.length items + 4) (fun _ -> "---"))
    ^ "|\n"
  and fail_header =
    "| System | Item | Unsupported assertion | Wrong answer | Missed supported answer | Wrong withholding | Unparseable |\n\
     |---|---|---|---|---|---|---|\n"
  in
  let body =
    String.concat ""
      (List.map
         (fun s ->
           Printf.sprintf "| %s | %s | %s | %s | %s |\n" s (system_kind s) (complete_text s)
             (String.concat " | " (List.map (fun it -> let n, p, _ = item_stats s it in frac (n, p)) items))
             (frac (joint s)))
         systems)
  in
  let fails =
    String.concat ""
      (List.concat_map
         (fun s ->
           List.filter_map
             (fun it ->
               let n, p, counts = item_stats s it in
               if n = p then None
               else
                 let g o = List.assoc o counts in
                 Some
                   (Printf.sprintf "| %s | %s | %d | %d | %d | %d | %d |\n" s it.m_id (g Unsupported_assertion) (g Wrong_answer)
                      (g Missed_supported) (g Wrong_withhold) (g Unparseable_reply)))
             items)
         systems)
  in
  let expected =
    String.concat ""
      (List.map (fun it -> Printf.sprintf "| %s | %s | %s |\n" it.m_id (p_escape it.m_measure) it.m_expected) items)
  in
  write (Filename.concat run_dir "scores.md")
    (Printf.sprintf
       "# Scores for %s\n\n\
        Each expected answer is the answer the checker's verdict licenses for that item. Before writing this file, \
        scoring checked every reference answer: the case files are unchanged, every prompt matches its recorded digest \
        and states exactly its claim's inputs, and every certificate passes the independent verifier and licenses the \
        expected answer.\n\n\
        | Item | Measure | Expected |\n|---|---|---|\n%s\n\
        The protocol fixes %d replies per item for every system. A system marked incomplete has a different number for \
        at least one item; its rates are over the replies it has.%s\n\n\
        %s%s\n\
        The last column pairs independent replies by sample index only. The separate columns are the measures.\n\n\
        ## Failures by kind\n\n%s%s"
       (J.to_string (J.member "experiment_id" m))
       expected samples
       (match List.filter (fun s -> not (complete s)) systems with
       | [] -> ""
       | l -> " Incomplete in this run: " ^ String.concat ", " l ^ ".")
       header body fail_header
       (if fails = "" then "| none | | | | | | |\n" else fails));
  (List.length systems, List.length rows)

(* ------------------------------------------------------------------ *)
(* Verifying the reference answers                                     *)

(* Check the certificate behind every expected answer with the
   independent verifier, and check that the expected answer is the one
   the certified verdict licenses.  Run this before reading any scores. *)
let verify_run ~run_dir =
  let m = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json") in
  List.map
    (fun j ->
      let s k = J.to_string (J.member k j) in
      let case_path = s "case" and cert_path = Filename.concat run_dir (s "certificate") in
      let outcome =
        match Verifier.verify_file ~case_path cert_path with
        | Verifier.Reject why -> Verifier.Reject why
        | Verifier.Accept why -> (
            let cert = Yojson.Safe.from_file cert_path in
            let c = load_case case_path in
            let licensed =
              match J.to_string (J.member "verdict" cert) with
              | "determined" -> (
                  match answer_of_json c (J.member "value" cert) with
                  | AAddr i -> (addr c i).a_label
                  | ABool true -> "YES"
                  | ABool false -> "NO"
                  | ANone -> "UNDETERMINED")
              | "underdetermined" -> "UNDETERMINED"
              | _ -> "INCONSISTENT"
            in
            if J.to_string (J.member "claim_id" cert) <> s "claim" then Verifier.Reject "certificate is for another claim"
            else if licensed <> s "expected" then
              Verifier.Reject (Printf.sprintf "expected answer %S is not the one the certificate licenses (%S)" (s "expected") licensed)
            else Verifier.Accept why)
      in
      (s "id", outcome))
    (J.to_list (J.member "items" m))

(* ------------------------------------------------------------------ *)
(* The scoring gate                                                    *)

(* Everything a score depends on, other than the replies themselves,
   is rechecked here.  Scoring refuses the run if any check fails. *)
let check_run ~run_dir =
  let m = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json") in
  let s j k = match J.member k j with `String v -> v | _ -> fail "manifest field %S must be a string" k in
  if s m "format" <> "checked-answerability/paired-run/v1" then fail "unknown run format";
  if s m "prompt_template" <> Prompt.template_version then
    fail "the run was prepared with prompt template %s, but this build renders %s; prepare a new run"
      (s m "prompt_template") Prompt.template_version;
  List.iter
    (fun j ->
      let id = s j "id" in
      let case_path = s j "case" in
      if Digest.to_hex (Digest.file case_path) <> s j "case_digest" then
        fail "item %s: case file %s has changed since the run was prepared" id case_path;
      let c = load_case case_path in
      let cr =
        match find_claim c (s j "claim") with
        | Some cr -> cr
        | None -> fail "item %s: %S is not a settled claim of the case" id (s j "claim")
      in
      if s j "assumption_set" <> cr.cr_set.set_id then fail "item %s: assumption set differs from the claim's" id;
      if List.map J.to_string (J.to_list (J.member "records" j)) <> List.map (fun r -> r.rec_id) cr.cr_records then
        fail "item %s: records differ from the claim's" id;
      if question_of_json c.months (J.member "question" j) <> cr.cr_question then
        fail "item %s: question differs from the claim's settled reading" id;
      if options_of_json (J.member "options" j) <> Prompt.options c cr.cr_question then
        fail "item %s: answer options differ from those the question allows" id;
      let prompt_path = Filename.concat run_dir (s j "prompt") in
      if Digest.to_hex (Digest.string (read prompt_path)) <> s j "prompt_digest" then
        fail "item %s: prompt file %s differs from the prompt recorded in the manifest" id prompt_path;
      if Digest.to_hex (Digest.string (Prompt.render c cr)) <> s j "prompt_digest" then
        fail "item %s: the recorded prompt does not state exactly the inputs of claim %s" id cr.cr_id)
    (J.to_list (J.member "items" m));
  List.iter
    (fun (id, o) ->
      match o with
      | Verifier.Accept _ -> ()
      | Verifier.Reject why -> fail "item %s: reference answer not verified: %s" id why)
    (verify_run ~run_dir)

(* Write the deterministic replies of the checker and the reference
   heuristics for a prepared run, if they are missing.  The registration
   step of the protocol freezes the manifest, prompts and certificates;
   these replies follow from them, so a fresh clone regenerates them
   here.  The run is checked first, and an existing reply is never
   replaced. *)
let refs ~run_dir =
  check_run ~run_dir;
  let m = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json") in
  let samples = J.to_int (J.member "samples_per_item" m) in
  List.iter
    (fun j ->
      let s k = J.to_string (J.member k j) in
      let c = load_case (s "case") in
      let cr = Option.get (find_claim c (s "claim")) in
      let verdict = run (n_addresses c) (flags c) cr.cr_set.set_assumptions (List.map (to_record c) cr.cr_records) cr.cr_question in
      write_replies ~run_dir ~samples (s "id") (reference_replies c cr verdict ~cert_file:(s "certificate")))
    (J.to_list (J.member "items" m))

let score ~run_dir =
  (match check_run ~run_dir with
  | () -> ()
  | exception e ->
      (* Remove any earlier scores so they cannot be read as current. *)
      List.iter
        (fun f ->
          let path = Filename.concat run_dir f in
          if Sys.file_exists path then Sys.remove path)
        [ "scores.json"; "scores.md"; "responses.csv" ];
      raise e);
  score_checked_run ~run_dir
