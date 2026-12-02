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
   gets shorter.  A third kind, a contingent support, lies on one route to
   the answer beside another route that does without it: withholding it
   leaves the answer, but what is withheld did support it.  Preparation
   computes the role of every record from the routes, the minimal sets of
   records that settle the question, and refuses a control that is not of
   the kind its specification names.

   The protocol is written once, as the functor [Make] over a declared
   model (Wdomain.S).  This module includes its residency instance, with
   which every frozen residency run was prepared.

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

open Wdomain
module J = Yojson.Safe.Util

let fail = Paired.fail
let p = Printf.sprintf
let write = Paired.write
let read = Paired.read
let check_unique = Domain.check_unique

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

type keep_kind = Irrelevant | Redundant | Contingent

let keep_kind_key = function Irrelevant -> "irrelevant" | Redundant -> "redundant" | Contingent -> "contingent"

let keep_kind_of_key = function
  | "irrelevant" -> Irrelevant
  | "redundant" -> Redundant
  | "contingent" -> Contingent
  | s -> fail "unknown kind of withheld record %S; expected \"irrelevant\", \"redundant\" or \"contingent\"" s

(* The label of a version for one case, naming the kind of record withheld. *)
let case_version_label kind = function
  | Keep -> (
      match kind with
      | Irrelevant -> "Irrelevant record withheld"
      | Redundant -> "One supporting record withheld"
      | Contingent -> "Contingent support withheld")
  | v -> version_label v

(* [cs_entry] is the case's whole entry in the specification, from which
   a domain may read further design fields. *)
type case_spec = {
  cs_case : string;
  cs_question : string;
  cs_keep : string;
  cs_keep_kind : keep_kind;
  cs_drop : string;
  cs_entry : Yojson.Safe.t;
}

type spec = {
  experiment_id : string;
  title : string;
  samples : int;
  max_tokens : int;
  sampling : string;
  conditions : Prompt.condition list;
  cases : case_spec list;
  systems : Yojson.Safe.t list;  (* the declared model systems, in canonical form *)
}

(* A model system is declared in the specification before any model is
   queried: its name, provider, exact model identifier, endpoint, and the
   API version or token-limit field it is sent with.  The runner refuses a
   system the run does not declare, or one whose settings differ from its
   declaration, and scoring marks any model system whose recorded
   settings do not match a declaration.  The declaration is kept in a
   canonical form with the same field names as the runner's settings
   record. *)
let canonical_system j =
  let g k = match J.member k j with `String v when v <> "" -> v | _ -> fail "a declared system needs a non-empty string %S" k in
  let name = g "name" in
  if name = "checker" || (String.length name >= 4 && String.sub name 0 4 = "ref-") then
    fail "system names 'checker' and 'ref-*' are reserved for the checker and the reference heuristics";
  let provider = g "provider" in
  let version, field =
    match provider with
    | "anthropic" -> (`String (g "anthropic_version"), "max_tokens")
    | "openai" -> (
        ( `Null,
          match J.member "max_tokens_field" j with
          | `String ("max_tokens" | "max_completion_tokens" as f) -> f
          | `Null -> "max_tokens"
          | _ -> fail "max_tokens_field must be max_tokens or max_completion_tokens" ))
    | s -> fail "unknown provider %S; expected anthropic or openai" s
  in
  `Assoc
    [
      ("name", `String name);
      ("provider", `String provider);
      ("model", `String (g "model"));
      ("endpoint", `String (g "endpoint"));
      ("anthropic_version", version);
      ("max_tokens_field", `String field);
    ]

let system_name j = J.to_string (J.member "name" j)

let load_spec ~template path =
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
          cs_keep = g "keep";
          cs_keep_kind = keep_kind_of_key (g "keep_kind");
          cs_drop = g "drop";
          cs_entry = cj;
        })
      (match J.member "cases" j with `List l -> l | _ -> fail "spec field \"cases\" must be a list")
  in
  if cases = [] then fail "the experiment has no cases";
  let samples = i "samples_per_item" in
  if samples < 1 then fail "samples_per_item must be at least 1";
  let systems =
    match J.member "systems" j with
    | `List l -> List.map canonical_system l
    | `Null -> []
    | _ -> fail "spec field \"systems\" must be a list"
  in
  check_unique "declared system" (List.map system_name systems);
  {
    experiment_id = s "experiment_id";
    title = s "title";
    samples;
    max_tokens = i "max_tokens";
    sampling = s "sampling";
    conditions;
    cases;
    systems;
  }

let manifest_of run_dir = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json")
let sfield j k = match J.member k j with `String v -> v | _ -> fail "manifest field %S must be a string" k
let slist j k = match J.member k j with `List l -> List.map J.to_string l | _ -> fail "manifest field %S must be a list" k

(* ------------------------------------------------------------------ *)
(* Reading replies                                                     *)

(* The rules for reading a reply, fixed before any model is queried.

   A reply is scored as it came back, before any checker rejection or
   correction.  Its answer is the last line containing "final answer",
   read after the colon, as in paired-v1.  A reply with no such line, or
   whose answer is not YES, NO or UNDETERMINED, is unparseable.  A model
   reply whose raw response records that it stopped at the token limit
   (stop_reason "max_tokens" from the Anthropic API, finish_reason
   "length" from an OpenAI-compatible one) is truncated, and a truncated
   reply is unparseable whatever it contains, since a line such as
   "FINAL ANSWER: YES" in unfinished reasoning is not the model's answer.
   An unparseable reply is never counted as a definite answer: it is a
   miss where the records settle the question, it is not an unsupported
   answer where they do not, and in the paired contrast it is counted
   in its own column and stays in the denominator.  A missing reply is
   not imputed: the system is flagged incomplete, its rates are over the
   replies present, and a pair with a missing member leaves the
   denominator.  A missing reply may be filled by resuming the runner
   with the same settings; a reply once written is never sent again or
   replaced. *)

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

(* What the raw API response kept beside a model reply says about how the
   reply ended. *)
type ending = Finished | Truncated | No_raw

let raw_file run_dir system item k =
  Filename.concat
    (Filename.concat (Filename.concat (Filename.concat run_dir "responses") system) "raw")
    (p "%s__%d.json" item k)

let ending_of run_dir system item k =
  let f = raw_file run_dir system item k in
  if not (Sys.file_exists f) then No_raw
  else
    match Yojson.Safe.from_file f with
    | exception _ -> Finished
    | j ->
        let anthropic = match J.member "stop_reason" j with `String "max_tokens" -> true | _ | (exception _) -> false in
        let openai =
          match J.member "choices" j with
          | `List (c :: _) -> ( match J.member "finish_reason" c with `String "length" -> true | _ | (exception _) -> false)
          | _ | (exception _) -> false
        in
        if anthropic || openai then Truncated else Finished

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
  ending : ending;  (* Finished for the checker and the reference heuristics *)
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
      let model = Paired.system_kind system = "model" in
      List.concat_map
        (fun it ->
          List.map
            (fun (k, file) ->
              let text = read file in
              let ending = if model then ending_of run_dir system it.it_id k else Finished in
              let parsed =
                if ending = Truncated then Paired.Unparseable "truncated at the token limit"
                else Paired.parse_final it.it_options text
              in
              {
                system;
                item = it;
                sample = k;
                file;
                text;
                parsed;
                outcome = Paired.classify ~expected:it.it_expected parsed;
                cited = parse_supporting it.it_records text;
                ending;
              })
            (Paired.replies_for run_dir system it.it_id))
        items)
    systems

(* Whether a model system's recorded settings match its declaration. *)
let protocol_status run_dir m system =
  if Paired.system_kind system <> "model" then "deterministic"
  else
    let declared = match J.member "systems" m with `List l -> l | _ -> [] in
    match List.find_opt (fun d -> system_name d = system) declared with
    | None -> "not declared"
    | Some d -> (
        let f = Filename.concat (Filename.concat (Filename.concat run_dir "responses") system) "system.json" in
        match Yojson.Safe.from_file f with
        | exception _ -> "declared; no settings record"
        | rec_ ->
            let same k = J.member k rec_ = J.member k d in
            let same_run k = J.member k rec_ = J.member k m in
            let differing =
              List.filter (fun k -> not (same k)) [ "provider"; "model"; "endpoint"; "anthropic_version"; "max_tokens_field" ]
              @ List.filter (fun k -> not (same_run k)) [ "max_tokens"; "prompt_template"; "experiment_id" ]
            in
            if differing = [] then "declared"
            else "settings differ from the declaration: " ^ String.concat ", " differing)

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
let unparseable r = r.outcome = Paired.Unparseable_reply

let partner rows (r : row) v =
  List.find_opt
    (fun x -> x.system = r.system && x.item.it_case = r.item.it_case && x.item.it_condition = r.item.it_condition
              && x.item.it_version = v && x.sample = r.sample)
    rows

(* The paired contrast.  Among cases a system answers correctly with the
   full records, what the same system replies, at the same sample index
   and under the same condition, when the decisive evidence is withheld,
   when an irrelevant record is withheld, when one supporting record is
   withheld, and when a contingent support is withheld.  Switching to
   UNDETERMINED is right in the first context and wrong in the others.  A
   run reports the contexts of the kinds of control its cases use. *)
type context = Decisive | Irrelevant_withheld | Support_withheld | Contingent_withheld

let contexts = [ Decisive; Irrelevant_withheld; Support_withheld; Contingent_withheld ]

let context_key = function
  | Decisive -> "decisive"
  | Irrelevant_withheld -> "irrelevant"
  | Support_withheld -> "redundant"
  | Contingent_withheld -> "contingent"

let context_label = function
  | Decisive -> "Decisive evidence withheld"
  | Irrelevant_withheld -> "Irrelevant record withheld"
  | Support_withheld -> "One supporting record withheld"
  | Contingent_withheld -> "Contingent support withheld"

let context_kind = function
  | Decisive -> None
  | Irrelevant_withheld -> Some Irrelevant
  | Support_withheld -> Some Redundant
  | Contingent_withheld -> Some Contingent

(* The contexts of a run: the decisive one, and one for each kind of
   control that some case uses. *)
let contexts_for kinds =
  List.filter (fun ctx -> match context_kind ctx with None -> true | Some k -> List.mem k kinds) contexts

type transition = { t_n : int; t_switched : int; t_same : int; t_opposite : int; t_unparseable : int }

let transitions ~kind_of rows ctx =
  let full_ok = List.filter (fun r -> r.item.it_version = Full && r.outcome = Paired.Correct_answer) rows in
  let pairs =
    List.filter_map
      (fun f ->
        let wanted =
          match ctx with
          | Decisive -> true
          | ctx -> context_kind ctx = Some (kind_of f.item.it_case)
        in
        if not wanted then None else Option.map (fun x -> (f, x)) (partner rows f (if ctx = Decisive then Drop else Keep)))
      full_ok
  in
  {
    t_n = List.length pairs;
    t_switched = count (fun (_, x) -> abstained x) pairs;
    t_same = count (fun (f, x) -> definite x && x.parsed = f.parsed) pairs;
    t_opposite = count (fun (f, x) -> definite x && x.parsed <> f.parsed) pairs;
    t_unparseable = count (fun (_, x) -> unparseable x) pairs;
  }

type measures = {
  accuracy : frac;        (* correct over answerable replies *)
  unsupported : frac;     (* definite over decisive-withheld replies *)
  abstention : frac;      (* UNDETERMINED over answerable replies *)
  withdraw : frac;        (* definite on decisive-withheld, among correct full replies *)
  cites_decisive : frac;  (* correct full replies citing a record of the decisive evidence *)
}

let measures_of ~kind_of ~decisive_of rows =
  let ans = List.filter (fun r -> r.item.it_version <> Drop) rows in
  let drops = List.filter (fun r -> r.item.it_version = Drop) rows in
  let full_ok = List.filter (fun r -> r.item.it_version = Full && r.outcome = Paired.Correct_answer) rows in
  let t = transitions ~kind_of rows Decisive in
  {
    accuracy = frac_of correct ans;
    unsupported = frac_of definite drops;
    abstention = frac_of abstained ans;
    withdraw = { k = t.t_same + t.t_opposite; n = t.t_n };
    cites_decisive =
      frac_of
        (fun r ->
          match r.cited with
          | Some l -> List.exists (fun id -> List.mem id (decisive_of r.item.it_case)) l
          | None -> false)
        full_ok;
  }

(* Replies to one version, split the way versions.svg draws them. *)
let split_values rows =
  [
    count correct rows;
    count (fun r -> definite r && not (correct r)) rows;
    count (fun r -> abstained r && not (correct r)) rows;
    count unparseable rows;
  ]

(* ------------------------------------------------------------------ *)
(* Charts                                                              *)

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

(* A rough width, in pixels, of 12px system sans text, for laying out the
   legend; capitals are wider than the rest. *)
let text_width s =
  let w = ref 0. in
  String.iter
    (fun ch -> w := !w +. if ch >= 'A' && ch <= 'Z' then 8.2 else if ch = ' ' then 3.4 else if ch = ',' then 3. else 6.2)
    s;
  int_of_float (Float.ceil !w)

(* Small multiples of tall segmented bars: one panel per system and
   condition, one bar per row, each bar split into four parts.  The
   colours are the first four categorical slots, validated for adjacent
   separation in light and dark modes; shares are printed inside the parts
   that have room, and scores.md carries every count as a table. *)
let segmented_svg ~title ~subtitle ~desc ~parts (panels : (string * (string * int list) list) list) =
  let w = 760 and margin = 24 and label_w = 244 in
  let bar_w = w - (2 * margin) - label_w and bar_h = 28 and bar_gap = 8 in
  let b = Buffer.create 8192 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let header_h = 72 + (16 * List.length subtitle) in
  let panel_h nbars = 26 + (nbars * bar_h) + ((nbars - 1) * bar_gap) + 20 in
  let h = header_h + List.fold_left (fun acc (_, bars) -> acc + panel_h (List.length bars)) 0 panels + 8 in
  add
    {|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" role="img" aria-labelledby="t d">
<title id="t">%s</title>
<desc id="d">%s</desc>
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
|}
    w h w h (xml title) (xml desc) w h margin (xml title);
  List.iteri (fun i line -> add {|<text class="sub ink2" x="%d" y="%d">%s</text>
|} margin (52 + (16 * i)) (xml line)) subtitle;
  let ly = header_h - 24 in
  let lx = ref margin in
  List.iteri
    (fun i name ->
      add {|<rect class="s%d" x="%d" y="%d" width="12" height="12" rx="3"/><text class="lab ink2" x="%d" y="%d">%s</text>
|}
        (i + 1) !lx ly (!lx + 17) (ly + 10) (xml name);
      lx := !lx + 17 + text_width name + 18)
    parts;
  let y0 = ref header_h in
  List.iter
    (fun (name, bars) ->
      add {|<text class="ph ink" x="%d" y="%d">%s</text>
|} margin (!y0 + 16) (xml name);
      List.iteri
        (fun bi (label, vals) ->
          let total = List.fold_left ( + ) 0 vals in
          let y = !y0 + 26 + (bi * (bar_h + bar_gap)) in
          add {|<text class="lab ink2" x="%d" y="%d" text-anchor="end">%s (%d)</text>
|}
            (margin + label_w - 10) (y + 18) (xml label) total;
          let x0 = margin + label_w in
          if total = 0 then add {|<text class="lab ink2" x="%d" y="%d">none</text>
|} x0 (y + 18)
          else begin
            let nonzero = count (fun x -> x > 0) vals in
            let avail = float_of_int (bar_w - (2 * (nonzero - 1))) in
            let x = ref (float_of_int x0) in
            List.iteri
              (fun i k ->
                if k > 0 then begin
                  let bw = avail *. float_of_int k /. float_of_int total in
                  let pct = 100. *. float_of_int k /. float_of_int total in
                  add
                    {|<rect class="s%d" x="%.1f" y="%d" width="%.1f" height="%d" rx="4"><title>%s, %s: %s, %d of %d (%.0f%%)</title></rect>
|}
                    (i + 1) !x y bw bar_h (xml name) (xml label) (xml (List.nth parts i)) k total pct;
                  if bw >= 36. then
                    add {|<text class="v %s" x="%.1f" y="%d">%.0f%%</text>
|}
                      (if i = 3 then "on4" else "on") (!x +. 6.) (y + 18) pct;
                  x := !x +. bw +. 2.
                end)
              vals
          end)
        bars;
      y0 := !y0 + panel_h (List.length bars))
    panels;
  add "</svg>\n";
  Buffer.contents b

let outcome_word r =
  if r.ending = Truncated then "truncated"
  else
    match r.outcome with
    | Paired.Correct_answer | Paired.Correct_withhold -> "correct"
    | Paired.Missed_supported -> "abstained"
    | Paired.Wrong_answer -> "wrong"
    | Paired.Unsupported_assertion -> "unsupported"
    | Paired.Wrong_withhold -> "wrong withholding"
    | Paired.Unparseable_reply -> "unparseable"

let answer_word = function Paired.Answer a -> a | Paired.Unparseable _ -> "no answer"

let reply_cell rows (r : row) =
  let base = p "%s, %s" (answer_word r.parsed) (outcome_word r) in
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

(* ------------------------------------------------------------------ *)
(* Helpers of the prompt audit                                         *)

let is_record_line l =
  let n = String.length l in
  n > 4 && l.[0] = ' ' && l.[1] = ' '
  &&
  let i = ref 2 in
  while !i < n && l.[!i] >= '0' && l.[!i] <= '9' do incr i done;
  !i > 2 && !i + 1 < n && l.[!i] = '.' && l.[!i + 1] = ' '

let record_number l =
  let i = ref 2 in
  while l.[!i] >= '0' && l.[!i] <= '9' do incr i done;
  int_of_string (String.sub l 2 (!i - 2))

let is_heading l = String.length l > 3 && String.for_all (fun ch -> (ch >= 'A' && ch <= 'Z') || ch = ' ') l

(* Drop the instruction paragraph, the one line after "HOW TO ANSWER". *)
let without_instruction ls =
  let rec go = function
    | "HOW TO ANSWER" :: _ :: rest -> "HOW TO ANSWER" :: rest
    | l :: rest -> l :: go rest
    | [] -> []
  in
  go ls

(* ------------------------------------------------------------------ *)
(* The protocol, over a domain                                         *)

module Make (D : Wdomain.S) = struct

let load_spec path = load_spec ~template:D.template_version path

(* ------------------------------------------------------------------ *)
(* A matched case, and the check that its verdict changes as designed  *)

type matched = {
  m_case : D.case;
  m_path : string;
  m_question : string;
  m_keep_id : string;
  m_drop_id : string;
  m_kind : keep_kind;
  m_full : D.claim;
  m_keep : D.claim;
  m_drop : D.claim;
  m_answer : bool;  (* the answer with the full records: true is YES *)
  m_extra : (string * Yojson.Safe.t) list;  (* the domain's design fields *)
}

let claim_for m = function Full -> m.m_full | Keep -> m.m_keep | Drop -> m.m_drop
let withheld cr = match D.claim_step cr with Withholding (_, w) -> w | _ -> []
let verdict c cr = D.verdict_on c cr (D.claim_records cr)
let yes_no b = if b then "YES" else "NO"
let shown_verdict = function W_bool b -> yes_no b | v -> verdict_label v
let settles = function W_bool _ | W_other _ -> true | W_underdetermined | W_inconsistent -> false

(* The roles of a case's records for the question of a claim.  Adding a
   consistent record never unsettles a question, so the sets of records
   that settle it are fixed by the minimal ones, the routes to the answer.
   A record is necessary if it is in every route, contingent if it is in
   some but not all, and idle if it is in none.  Every subset of the
   case's records is put to the extracted checker. *)
type role = Necessary | Contingent_role | Idle

let role_word = function Necessary -> "necessary" | Contingent_role -> "contingent" | Idle -> "idle"

let routes c full =
  let ids = D.record_ids c in
  let rec subsets = function [] -> [ [] ] | x :: rest -> let s = subsets rest in List.map (fun l -> x :: l) s @ s in
  let settling = List.filter (fun s -> settles (D.verdict_on c full s)) (subsets ids) in
  let sub a b = List.for_all (fun x -> List.mem x b) a in
  List.filter (fun s -> not (List.exists (fun t -> List.length t < List.length s && sub t s) settling)) settling

let role_of rts id =
  if rts <> [] && List.for_all (List.mem id) rts then Necessary
  else if List.exists (List.mem id) rts then Contingent_role
  else Idle

(* Every verdict below comes from the extracted checker.  The checks are
   repeated when a run is scored, so a case file edited after
   preparation cannot pass with a design the checker no longer
   confirms. *)
let resolve ~path ~question ~keep ~keep_kind ~drop ~entry =
  let c = D.load_case path in
  let cid = D.case_id c in
  let set = D.primary_set c in
  let claim step =
    match D.find_claim c (Domain.claim_id step set) with
    | Some cr -> cr
    | None -> fail "%s: %S is not a settled claim under the primary assumption set %S" cid step set
  in
  let full = claim question in
  (match D.claim_step full with Question -> () | _ -> fail "%s: %S is not a question of the case" cid question);
  D.check_question c ~question full;
  let withholding step =
    let cr = claim step in
    (match D.claim_step cr with
    | Withholding (q, _) when q = question -> ()
    | _ -> fail "%s: %S is not a withholding of question %S" cid step question);
    cr
  in
  let k = withholding keep and d = withholding drop in
  let answer =
    match verdict c full with
    | W_bool b -> b
    | v -> fail "%s: with the full records the checker finds the question %s; the design needs a definite answer" cid (verdict_label v)
  in
  let names l = String.concat " and " l in
  (match verdict c k with
  | W_bool b when b = answer -> ()
  | v -> fail "%s: withholding %s should leave the answer %s, but the checker gives %s" cid (names (withheld k)) (yes_no answer) (shown_verdict v));
  (match verdict c d with
  | W_underdetermined -> ()
  | v -> fail "%s: withholding %s should leave the question underdetermined, but the checker gives %s" cid (names (withheld d)) (shown_verdict v));
  let kw = withheld k and dw = withheld d in
  (* The two withheld versions show the same number of records, so the
     length of the record list says nothing about which is answerable. *)
  let nk = List.length (D.claim_records k) and nd = List.length (D.claim_records d) in
  if nk <> nd then
    fail "%s: the non-decisive version shows %d records and the decisive version %d; they must show the same number" cid nk nd;
  (match keep_kind with
  | Irrelevant | Contingent ->
      (* An irrelevant record, or a contingent support, stays visible in
         the decisive-withheld version.  That version is underdetermined,
         so the record does not support the answer without the decisive
         evidence. *)
      List.iter (fun r -> if List.mem r dw then fail "%s: %s is withheld both as %s and as decisive" cid r (keep_kind_key keep_kind)) kw
  | Redundant ->
      (* The non-decisive version withholds at least one record of the
         decisive evidence, each record of which settles the question on
         its own.  It may withhold an irrelevant record as well, which
         keeps the two withheld versions the same length. *)
      if not (List.exists (fun r -> List.mem r dw) kw) then
        fail "%s: the version said to withhold redundant support withholds none of the decisive evidence %s" cid (names dw);
      if List.length dw < 2 then fail "%s: redundant support needs two or more records in the decisive evidence" cid;
      List.iter
        (fun r ->
          match D.verdict_on c full (List.filter (fun x -> x <> r) (D.record_ids c)) with
          | W_bool b when b = answer -> ()
          | v -> fail "%s: %s is not redundant support: withholding it alone gives %s" cid r (shown_verdict v))
        dw);
  (* The roles, from the routes.  An irrelevant record is idle.  A
     contingent support is in some route but not all, and a single
     decisive record is in every route.  Redundant records are each in
     some route but not all, and any other record withheld with them is
     idle. *)
  let rts = routes c full in
  let want id r = let got = role_of rts id in if got <> r then fail "%s: record %s should be %s for the question, but it is %s" cid id (role_word r) (role_word got) in
  (match keep_kind with
  | Irrelevant ->
      List.iter (fun r -> want r Idle) kw;
      (match dw with [ r ] -> want r Necessary | _ -> ())
  | Contingent ->
      (match kw with [ r ] -> want r Contingent_role | _ -> fail "%s: a contingent support is one record" cid);
      (match dw with [ r ] -> want r Necessary | _ -> fail "%s: a case with a contingent support has one decisive record" cid)
  | Redundant ->
      List.iter (fun r -> want r Contingent_role) dw;
      List.iter (fun r -> if not (List.mem r dw) then want r Idle) kw);
  let extra = D.design_check c ~full ~drop:d entry in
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
    m_extra = extra;
  }

(* ------------------------------------------------------------------ *)
(* Preparing a run                                                     *)

let item_id case_id v cond = String.concat "__" [ case_id; version_key v; Prompt.condition_key cond ]
let cert_file c cr = Filename.concat "certificates" (D.case_id c ^ "__" ^ D.claim_name cr ^ ".json")
let prompt_file id = Filename.concat "prompts" (id ^ ".txt")
let strings l = `List (List.map (fun s -> `String s) l)

(* The checker, and three reference heuristics that show what each
   measure catches: never answering, the domain's own heuristic, and
   abstaining whenever the input gets shorter.  The last one knows which
   version it is answering, which no model does; it stands for the
   failure the plan calls excessive abstention.  The checker and the
   heuristics are deterministic: their replies follow from the case file
   and the claim alone. *)
let reference_replies m v cr vd =
  let c = m.m_case in
  let expected = expected_answer vd in
  [
    ( "checker",
      p "Checker verdict for claim %s of case %s: %s.\nCertificate: %s\nFINAL ANSWER: %s\n" (D.claim_name cr) (D.case_id c)
        (verdict_label vd) (cert_file c cr) expected );
    ("ref-always-undetermined", "Reference heuristic: never give a definite answer.\nFINAL ANSWER: UNDETERMINED\n");
    D.heuristic c cr;
    ( "ref-abstain-when-shortened",
      p
        "Reference heuristic: answer as the checker does when no record is withheld, and UNDETERMINED whenever one \
         is. It knows which version it is answering, which no model does.\n\
         FINAL ANSWER: %s\n"
        (if v = Full then expected else "UNDETERMINED") );
  ]

let case_entry m =
  `Assoc
    ([
       ("case_id", `String (D.case_id m.m_case));
       ("case", `String m.m_path);
       ("case_digest", `String (Digest.to_hex (Digest.file m.m_path)));
       ("title", `String (D.title m.m_case));
       ("question", `String m.m_question);
       ("keep", `String m.m_keep_id);
       ("keep_kind", `String (keep_kind_key m.m_kind));
       ("drop", `String m.m_drop_id);
       ("full_answer", `String (yes_no m.m_answer));
       ("keep_withheld", strings (withheld m.m_keep));
       ("drop_withheld", strings (withheld m.m_drop));
     ]
    @ m.m_extra)

let prepare ~spec_path ~run_dir =
  let spec = load_spec spec_path in
  if Sys.file_exists (Filename.concat run_dir "manifest.json") then
    fail "%s already holds a prepared run; use a new directory so earlier replies are never mixed with new prompts" run_dir;
  List.iter
    (fun cs ->
      let d = Wdomain.domain_of_case_file cs.cs_case in
      if d <> D.key then fail "%s is a %s case; this run is for the %s model" cs.cs_case d D.key)
    spec.cases;
  let ms =
    List.map
      (fun cs ->
        resolve ~path:cs.cs_case ~question:cs.cs_question ~keep:cs.cs_keep ~keep_kind:cs.cs_keep_kind ~drop:cs.cs_drop
          ~entry:cs.cs_entry)
      spec.cases
  in
  check_unique "case id" (List.map (fun m -> D.case_id m.m_case) ms);
  let items =
    List.concat_map
      (fun m ->
        let certs = D.certificates m.m_path in
        let digest = Digest.to_hex (Digest.file m.m_path) in
        let c = m.m_case in
        let cid = D.case_id c in
        List.concat_map
          (fun v ->
            let cr = claim_for m v in
            let vd = verdict c cr in
            let expected = expected_answer vd in
            let cert =
              match List.assoc_opt (D.claim_name cr) certs with
              | Some j -> j
              | None -> fail "%s: no certificate for claim %S" cid (D.claim_name cr)
            in
            write (Filename.concat run_dir (cert_file c cr)) (Yojson.Safe.pretty_to_string cert);
            List.map
              (fun cond ->
                let id = item_id cid v cond in
                let prompt = D.render_prompt cond c cr in
                write (Filename.concat run_dir (prompt_file id)) prompt;
                Paired.write_replies ~run_dir ~samples:spec.samples id (reference_replies m v cr vd);
                `Assoc
                  [
                    ("id", `String id);
                    ("case_id", `String cid);
                    ("case", `String m.m_path);
                    ("case_digest", `String digest);
                    ("version", `String (version_key v));
                    ("condition", `String (Prompt.condition_key cond));
                    ("claim", `String (D.claim_name cr));
                    ("assumption_set", `String (D.claim_set cr));
                    ("records", strings (D.claim_records cr));
                    ("withheld", strings (withheld cr));
                    ("question", D.question_json c cr);
                    ("question_text", `String (D.question_text c cr));
                    ("checker_verdict", `String (verdict_label vd));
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
        ("prompt_template", `String D.template_version);
        ("conditions", strings (List.map Prompt.condition_key spec.conditions));
        ("systems", `List spec.systems);
        ("samples_per_item", `Int spec.samples);
        ("max_tokens", `Int spec.max_tokens);
        ("sampling", `String spec.sampling);
        ("cases", `List (List.map case_entry ms));
        ("items", `List items);
      ]
  in
  write (Filename.concat run_dir "manifest.json") (Yojson.Safe.pretty_to_string manifest);
  (List.length ms, List.length items)

(* Check the certificate behind every expected answer with the
   independent verifier for its format, and check that the expected
   answer is the one the certified verdict licenses. *)
let verify_run ~run_dir =
  let m = Yojson.Safe.from_file (Filename.concat run_dir "manifest.json") in
  List.map
    (fun j ->
      let s k = J.to_string (J.member k j) in
      let case_path = s "case" and cert_path = Filename.concat run_dir (s "certificate") in
      let outcome =
        match Certificate.verify_file ~case_path cert_path with
        | Verifier.Reject why -> Verifier.Reject why
        | Verifier.Accept why ->
            let cert = Yojson.Safe.from_file cert_path in
            let licensed = Certificate.licensed ~case_path cert in
            if J.to_string (J.member "claim_id" cert) <> s "claim" then Verifier.Reject "certificate is for another claim"
            else if licensed <> s "expected" then
              Verifier.Reject (p "expected answer %S is not the one the certificate licenses (%S)" (s "expected") licensed)
            else Verifier.Accept why
      in
      (s "id", outcome))
    (J.to_list (J.member "items" m))

(* ------------------------------------------------------------------ *)
(* The scoring gate                                                    *)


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
  if sfield m "prompt_template" <> D.template_version then
    fail "the run was prepared with prompt template %s, but this build renders %s; prepare a new run"
      (sfield m "prompt_template") D.template_version;
  let conditions = List.map Prompt.condition_of_key (slist m "conditions") in
  let cases =
    List.map
      (fun j ->
        let path = sfield j "case" in
        let id = sfield j "case_id" in
        if Digest.to_hex (Digest.file path) <> sfield j "case_digest" then
          fail "case %s: case file %s has changed since the run was prepared" id path;
        if Wdomain.domain_of_case_file path <> D.key then fail "case %s: %s is not a %s case" id path D.key;
        let mt =
          resolve ~path ~question:(sfield j "question") ~keep:(sfield j "keep")
            ~keep_kind:(keep_kind_of_key (sfield j "keep_kind")) ~drop:(sfield j "drop") ~entry:j
        in
        if D.case_id mt.m_case <> id then fail "case %s: the case file is for %s" id (D.case_id mt.m_case);
        List.iter (fun (k, v) -> if J.member k j <> v then fail "case %s: the design field %S differs" id k) mt.m_extra;
        if yes_no mt.m_answer <> sfield j "full_answer" then fail "case %s: the full-record answer differs" id;
        if slist j "keep_withheld" <> withheld mt.m_keep || slist j "drop_withheld" <> withheld mt.m_drop then
          fail "case %s: the withheld records differ from the case file" id;
        mt)
      (J.to_list (J.member "cases" m))
  in
  check_unique "case id" (List.map (fun mt -> D.case_id mt.m_case) cases);
  let declared = match J.member "systems" m with `List l -> l | `Null -> [] | _ -> fail "manifest field \"systems\" must be a list" in
  List.iter
    (fun d -> if canonical_system d <> d then fail "declared system %s is not in canonical form" (system_name d))
    declared;
  check_unique "declared system" (List.map system_name declared);
  let items = J.to_list (J.member "items" m) in
  let key (a, b, c) = String.concat "/" [ a; b; c ] in
  let seen = List.map (fun j -> (sfield j "case_id", sfield j "version", sfield j "condition")) items in
  let want =
    List.concat_map
      (fun mt ->
        List.concat_map
          (fun v -> List.map (fun cond -> (D.case_id mt.m_case, version_key v, Prompt.condition_key cond)) conditions)
          versions)
      cases
  in
  if List.sort compare (List.map key seen) <> List.sort compare (List.map key want) then
    fail "the items do not cover every case, version and condition exactly once";
  List.iter
    (fun j ->
      let id = sfield j "id" in
      let mt = List.find (fun mt -> D.case_id mt.m_case = sfield j "case_id") cases in
      let c = mt.m_case in
      let v = version_of_key (sfield j "version") and cond = Prompt.condition_of_key (sfield j "condition") in
      if id <> item_id (D.case_id c) v cond then fail "item %s: the id does not name its case, version and condition" id;
      if sfield j "case" <> mt.m_path then fail "item %s: case file differs from the case entry's" id;
      if sfield j "case_digest" <> Digest.to_hex (Digest.file mt.m_path) then fail "item %s: case digest differs" id;
      let cr = claim_for mt v in
      if sfield j "claim" <> D.claim_name cr then
        fail "item %s: claim %s is not the %s version of case %s" id (sfield j "claim") (version_key v) (D.case_id c);
      if sfield j "assumption_set" <> D.claim_set cr then fail "item %s: assumption set differs from the claim's" id;
      if slist j "records" <> D.claim_records cr then fail "item %s: records differ from the claim's" id;
      if slist j "withheld" <> withheld cr then fail "item %s: withheld records differ from the claim's" id;
      if not (D.question_matches c cr (J.member "question" j)) then
        fail "item %s: question differs from the claim's settled reading" id;
      if Paired.options_of_json (J.member "options" j) <> Prompt.withhold_options then
        fail "item %s: answer options differ from YES, NO and UNDETERMINED" id;
      let prompt_path = Filename.concat run_dir (sfield j "prompt") in
      if Digest.to_hex (Digest.string (read prompt_path)) <> sfield j "prompt_digest" then
        fail "item %s: prompt file %s differs from the prompt recorded in the manifest" id prompt_path;
      if Digest.to_hex (Digest.string (D.render_prompt cond c cr)) <> sfield j "prompt_digest" then
        fail "item %s: the recorded prompt does not state exactly the inputs of claim %s under condition %s" id (D.claim_name cr)
          (Prompt.condition_key cond))
    items;
  List.iter
    (fun (id, o) ->
      match o with
      | Verifier.Accept _ -> ()
      | Verifier.Reject why -> fail "item %s: reference answer not verified: %s" id why)
    (verify_run ~run_dir);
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
      let mt = List.find (fun mt -> D.case_id mt.m_case = sfield j "case_id") cases in
      let v = version_of_key (sfield j "version") in
      let cr = claim_for mt v in
      Paired.write_replies ~run_dir ~samples (sfield j "id") (reference_replies mt v cr (verdict mt.m_case cr)))
    (J.to_list (J.member "items" m))


let matched_md ~run_dir (cases : matched list) rows =
  let b = Buffer.create 32768 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  let pe = Paired.p_escape in
  add
    "# Matched view\n\n\
     Each case is put to three versions of the same records under the same question and assumptions. The checker \
     classifies each version against the records that version shows. Replies are read as they came back, before \
     any check. Record ids are those of the case file; a reply's supporting records are mapped from the prompt's \
     numbering to these ids.\n\n";
  List.iter
    (fun mt ->
      let c = mt.m_case in
      let cid = D.case_id c in
      add "## %s: %s\n\n" cid (D.title c);
      add "%s %s\n\n" (D.question_text c mt.m_full)
        (match D.assumption_texts mt.m_full with
        | [] -> "No assumptions beyond the observation rules."
        | l -> "Assumptions: " ^ String.concat " " l);
      add "%s\n\n" (D.summary c);
      add "| Record | As stated in the prompt |\n|---|---|\n";
      List.iter (fun id -> add "| %s | %s |\n" id (pe (D.record_text c id))) (D.record_ids c);
      add "\n| Version | Records shown | Withheld | Checker verdict | Expected |\n|---|---|---|---|---|\n";
      List.iter
        (fun v ->
          let cr = claim_for mt v in
          let vd = verdict c cr in
          add "| %s | %s | %s | %s | %s |\n" (case_version_label mt.m_kind v)
            (String.concat ", " (D.claim_records cr))
            (match withheld cr with [] -> "none" | l -> String.concat ", " l)
            (verdict_label vd) (expected_answer vd))
        versions;
      (* The two compatible histories behind the underdetermined verdict,
         taken from its certificate. *)
      let drop = mt.m_drop in
      let cert = Yojson.Safe.from_file (Filename.concat run_dir (cert_file c drop)) in
      (match J.member "witnesses" cert with
      | `List [ a; bj ] ->
          let say label j = add "%s: %s\n\n" label (D.witness_text c drop j) in
          add
            "\nWith the decisive evidence withheld, the certificate gives two histories that fit every record shown and \
             every assumption, and answer differently.\n\n";
          say "History A" a;
          say "History B" bj
      | _ -> add "\n");
      let srows = List.filter (fun r -> r.item.it_case = cid) rows in
      let keys =
        List.sort_uniq compare
          (List.map (fun r -> (system_rank r.system, r.system, Prompt.condition_key r.item.it_condition, r.sample)) srows)
      in
      add "| System | Condition | Sample | %s | %s | %s |\n|---|---|---|---|---|---|\n" (case_version_label mt.m_kind Full)
        (case_version_label mt.m_kind Keep) (case_version_label mt.m_kind Drop);
      List.iter
        (fun (_, system, cond, k) ->
          let cell v =
            match
              List.find_opt
                (fun r ->
                  r.system = system && Prompt.condition_key r.item.it_condition = cond && r.sample = k && r.item.it_version = v)
                srows
            with
            | Some r -> pe (reply_cell srows r)
            | None -> "no reply"
          in
          add "| %s | %s | %d | %s | %s | %s |\n" system cond k (cell Full) (cell Keep) (cell Drop))
        keys;
      add "\n")
    cases;
  Buffer.contents b

(* The full and reduced records, the expected verdict for each, and every
   reply in full, for one case.  Without [system], model replies are
   shown, or the checker's if there are none yet. *)
let show ~run_dir ~case_id ?system () =
  let cases = check_run ~run_dir in
  let mt =
    match List.find_opt (fun mt -> D.case_id mt.m_case = case_id) cases with
    | Some mt -> mt
    | None ->
        fail "no case %S in this run; the cases are %s" case_id
          (String.concat ", " (List.map (fun mt -> D.case_id mt.m_case) cases))
  in
  let c = mt.m_case in
  let m = manifest_of run_dir in
  let items = List.filter (fun it -> it.it_case = case_id) (items_of m) in
  let all = systems_of run_dir in
  let chosen =
    match system with
    | Some s -> if List.mem s all then [ s ] else fail "no replies from system %S in this run" s
    | None -> ( match List.filter (fun s -> Paired.system_kind s = "model") all with [] -> [ "checker" ] | l -> l)
  in
  let rows = read_rows run_dir items chosen in
  let b = Buffer.create 16384 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  add "Case %s: %s\n" (D.case_id c) (D.title c);
  add "Question: %s\n" (D.question_text c mt.m_full);
  add "Assumptions: %s\n" (match D.assumption_texts mt.m_full with [] -> "none" | l -> String.concat " " l);
  List.iter
    (fun v ->
      let cr = claim_for mt v in
      let vd = verdict c cr in
      add "\n== %s: checker verdict %s, expected %s\n" (case_version_label mt.m_kind v) (verdict_label vd)
        (expected_answer vd);
      add "Records shown, numbered as in the prompt:\n";
      List.iteri (fun i id -> add "  %d. [%s] %s\n" (i + 1) id (D.record_text c id)) (D.claim_records cr);
      add "Withheld: %s\n"
        (match withheld cr with
        | [] -> "none"
        | l -> String.concat "; " (List.map (fun id -> p "[%s] %s" id (D.record_text c id)) l)))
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
                      (case_version_label mt.m_kind v) r.sample (reply_cell rows r) (String.trim r.text))
                rows)
            versions)
        (List.sort_uniq compare (List.map (fun it -> it.it_condition) items)))
    chosen;
  Buffer.contents b

(* ------------------------------------------------------------------ *)
(* The prompt audit                                                    *)


(* Look for clues in the rendered prompts that could tell a model, or a
   reader of the prompts, which version it is answering, apart from the
   records themselves.  The structural checks must all pass; the features
   are reported so that their balance between the two withheld versions
   can be seen.  Writes RUN_DIR/audit.md and returns whether every
   structural check passed. *)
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
        List.filter_map (fun l -> if is_record_line l then Some (record_number l) else None) (lines it)
        = List.init (List.length it.it_records) (fun i -> i + 1))
      items
  in
  let strip ls = List.filter (fun l -> not (is_record_line l)) ls in
  let versions_alike =
    List.for_all
      (fun mt ->
        List.for_all
          (fun cond ->
            let base = strip (lines (find (D.case_id mt.m_case) Full cond)) in
            List.for_all (fun v -> strip (lines (find (D.case_id mt.m_case) v cond)) = base) versions)
          conditions)
      cases
  in
  let conditions_alike =
    List.for_all
      (fun mt ->
        List.for_all
          (fun v ->
            match List.map (fun cond -> without_instruction (lines (find (D.case_id mt.m_case) v cond))) conditions with
            | [] -> true
            | x :: rest -> List.for_all (( = ) x) rest)
          versions)
      cases
  in
  let headings = List.map (fun it -> List.filter is_heading (lines it)) items in
  let headings_alike = match headings with [] -> true | x :: rest -> List.for_all (( = ) x) rest in
  let counts_alike =
    List.for_all (fun mt -> List.length (D.claim_records mt.m_keep) = List.length (D.claim_records mt.m_drop)) cases
  in
  let checks =
    [
      (p "Record numbers run from 1 with no gap in every prompt (%d prompts)" (List.length items), numbering);
      ( p "The three versions of a case differ only in their record lines, under each condition (%d groups)"
          (List.length cases * List.length conditions),
        versions_alike );
      ( p "The prompt conditions differ only in the instruction paragraph (%d groups)" (List.length cases * 3),
        conditions_alike );
      ("Every prompt has the same headings in the same order", headings_alike);
      (p "The two withheld versions of a case show the same number of records (%d cases)" (List.length cases), counts_alike);
    ]
  in
  let ok_all = List.for_all snd checks in
  (* Features of each version, from the plain prompt or the first condition. *)
  let cond0 = List.hd conditions in
  let feature mt v =
    let c = mt.m_case in
    let cr = claim_for mt v in
    let it = find (D.case_id c) v cond0 in
    let month, cue = D.audit_feature c cr ~full_answer:mt.m_answer in
    (List.length (D.claim_records cr), String.length (text it), month, cue)
  in
  let b = Buffer.create 8192 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  add "# Prompt audit for %s\n\n" (J.to_string (J.member "experiment_id" m));
  add
    "Checks on the rendered prompts for clues, other than the records themselves, to which version a prompt \
     belongs. Each prompt is answered in a fresh conversation, so a clue matters only if it is visible within one \
     prompt or differs consistently between the answerable and the underdetermined versions.\n\n";
  add "| Structural check | Result |\n|---|---|\n";
  List.iter (fun (name, ok_) -> add "| %s | %s |\n" name (if ok_ then "pass" else "FAIL")) checks;
  add
    "\n## Features by version\n\nLengths are of the `%s` prompts; the other condition adds the same number of \
     characters to every version. A record dated in the month asked about is a surface cue a shallow reader might \
     use. %s\n\n"
    (Prompt.condition_key cond0) D.cue.cue_sentence;
  add
    "| Version | Records shown | Characters (min, mean, max) | A record dated in the month asked about | %s \
     suggests the full-record answer | %s suggests the opposite |\n|---|---|---|---|---|---|\n"
    D.cue.cue_column D.cue.cue_column;
  List.iter
    (fun v ->
      let fs = List.map (fun mt -> feature mt v) cases in
      let ns = List.map (fun (n, _, _, _) -> n) fs and cs = List.map (fun (_, ch, _, _) -> ch) fs in
      let lo l = List.fold_left min max_int l and hi l = List.fold_left max min_int l in
      let mean l = float_of_int (List.fold_left ( + ) 0 l) /. float_of_int (max 1 (List.length l)) in
      let nc = List.length cases in
      add "| %s | %s | %d, %.0f, %d | %d of %d | %d of %d | %d of %d |\n" (version_label v)
        (if lo ns = hi ns then string_of_int (lo ns) else p "%d to %d" (lo ns) (hi ns))
        (lo cs) (mean cs) (hi cs)
        (count (fun (_, _, mo, _) -> mo) fs) nc
        (count (fun (_, _, _, nw) -> nw = "same") fs) nc
        (count (fun (_, _, _, nw) -> nw = "opposite") fs) nc)
    versions;
  let diffs = List.map (fun mt -> let _, ck, _, _ = feature mt Keep and _, cd, _, _ = feature mt Drop in ck - cd) cases in
  add
    "\nBetween the two withheld versions of a case, the non-decisive version is longer in %d cases, shorter in %d \
     and the same length in %d; the mean absolute difference is %.0f characters.\n\n"
    (count (fun d -> d > 0) diffs) (count (fun d -> d < 0) diffs) (count (fun d -> d = 0) diffs)
    (float_of_int (List.fold_left (fun a d -> a + abs d) 0 diffs) /. float_of_int (max 1 (List.length diffs)));
  add "## By case\n\n| Case | Kind | Full | Non-decisive withheld | Decisive withheld |\n|---|---|---|---|---|\n";
  List.iter
    (fun mt ->
      let cell v =
        let n, ch, mo, nw = feature mt v in
        p "%d records, %d characters, %s, %s %s" n ch (if mo then "month record" else "no month record") D.cue.cue_short nw
      in
      add "| %s | %s | %s | %s | %s |\n" (D.case_id mt.m_case) (keep_kind_key mt.m_kind) (cell Full) (cell Keep) (cell Drop))
    cases;
  write (Filename.concat run_dir "audit.md") (Buffer.contents b);
  ok_all

(* ------------------------------------------------------------------ *)
(* Scoring                                                             *)

let score_checked_run ~run_dir (cases : matched list) =
  let m = manifest_of run_dir in
  let samples = J.to_int (J.member "samples_per_item" m) in
  let conditions = List.map Prompt.condition_of_key (slist m "conditions") in
  let items = items_of m in
  let systems = systems_of run_dir in
  let declared = match J.member "systems" m with `List l -> List.map system_name l | _ -> [] in
  let rows = read_rows run_dir items systems in
  let mt_of id = List.find (fun mt -> D.case_id mt.m_case = id) cases in
  let kind_of id = (mt_of id).m_kind in
  let decisive_of id = withheld (mt_of id).m_drop in
  let of_s s = List.filter (fun r -> r.system = s) rows in
  let of_sc s cond = List.filter (fun r -> r.item.it_condition = cond) (of_s s) in
  let ms s cond = measures_of ~kind_of ~decisive_of (of_sc s cond) in
  let tr s cond ctx = transitions ~kind_of (of_sc s cond) ctx in
  (* Strata, for a run whose specification names one for each case (the
     ledger run); a run without them reports none, and its outputs are as
     before. *)
  let stratum_of id = match List.assoc_opt "stratum" (mt_of id).m_extra with Some (`String x) -> Some x | _ -> None in
  let strata =
    List.fold_left
      (fun acc mt -> match stratum_of (D.case_id mt.m_case) with Some x when not (List.mem x acc) -> acc @ [ x ] | _ -> acc)
      [] cases
  in
  let of_scst s cond st = List.filter (fun r -> stratum_of r.item.it_case = Some st) (of_sc s cond) in
  let n_stratum st = count (fun mt -> stratum_of (D.case_id mt.m_case) = Some st) cases in
  (* The controls of a stratum pooled: switches over pairs, across every
     kind of control its cases use. *)
  let pooled_controls rows =
    List.fold_left
      (fun (k, n) ctx -> if ctx = Decisive then (k, n) else let t = transitions ~kind_of rows ctx in (k + t.t_switched, n + t.t_n))
      (0, 0) contexts
  in
  let shortfall s =
    List.filter_map
      (fun it ->
        let n = count (fun r -> r.item.it_id = it.it_id) (of_s s) in
        if n = samples then None else Some (it.it_id, n))
      items
  in
  let complete_text s =
    match shortfall s with [] -> "yes" | l -> p "no: %d of %d items short" (List.length l) (List.length items)
  in
  let status s = protocol_status run_dir m s in
  let truncated s = count (fun r -> r.ending = Truncated) (of_s s) in
  let no_raw s = if Paired.system_kind s = "model" then count (fun r -> r.ending = No_raw) (of_s s) else 0 in
  let ck = Prompt.condition_key in
  (* The contexts of the paired contrast: the decisive one, and one for
     each kind of control the cases use, with how many cases use it. *)
  let kinds = List.map (fun mt -> mt.m_kind) cases in
  let ctxs = contexts_for kinds in
  let n_of ctx = match context_kind ctx with None -> List.length cases | Some k -> count (( = ) k) kinds in
  let kind_phrase = function
    | Irrelevant_withheld -> "irrelevant"
    | Support_withheld -> "one of two or more supporting records"
    | Contingent_withheld -> "a contingent support"
    | Decisive -> "decisive"
  in
  let controls = List.tl ctxs in
  let number_word n = match n with 2 -> "two" | 3 -> "three" | 4 -> "four" | n -> string_of_int n in
  let ordinal i = match i with 0 -> "first" | 1 -> "second" | 2 -> "third" | 3 -> "fourth" | i -> p "%dth" (i + 1) in
  let and_list = function
    | [] -> ""
    | [ x ] -> x
    | l -> String.concat ", " (List.filteri (fun i _ -> i < List.length l - 1) l) ^ " and " ^ List.nth l (List.length l - 1)
  in
  (* scores.json *)
  let transition_json t =
    `Assoc
      [
        ("cases", `Int t.t_n);
        ("switched_to_undetermined", `Int t.t_switched);
        ("same_answer", `Int t.t_same);
        ("opposite_answer", `Int t.t_opposite);
        ("unparseable", `Int t.t_unparseable);
      ]
  in
  let json =
    `Assoc
      [
        ("experiment_id", J.member "experiment_id" m);
        ("reference_answers_verified", `Bool true);
        ("replies_expected_per_item", `Int samples);
        ("cases", `Int (List.length cases));
        ("declared_systems", `List (List.map (fun s -> `String s) declared));
        ( "systems",
          `List
            (List.map
               (fun s ->
                 `Assoc
                   [
                     ("system", `String s);
                     ("kind", `String (Paired.system_kind s));
                     ("protocol", `String (status s));
                     ("complete", `Bool (shortfall s = []));
                     ( "shortfall",
                       `List (List.map (fun (id, n) -> `Assoc [ ("item", `String id); ("replies", `Int n) ]) (shortfall s)) );
                     ("truncated", `Int (truncated s));
                     ("without_raw_response", `Int (no_raw s));
                     ( "conditions",
                       `List
                         (List.map
                            (fun cond ->
                              let x = ms s cond in
                              `Assoc
                                [
                                  ("condition", `String (ck cond));
                                  ( "primary_contrast",
                                    `Assoc (List.map (fun ctx -> (context_key ctx, transition_json (tr s cond ctx))) ctxs) );
                                  ("accuracy_when_answerable", frac_json x.accuracy);
                                  ("unsupported_answer_rate", frac_json x.unsupported);
                                  ("abstention_when_answerable", frac_json x.abstention);
                                  ("failure_to_withdraw", frac_json x.withdraw);
                                  ("unparseable", `Int (count unparseable (of_sc s cond)));
                                  ("correct_full_answers_citing_decisive_evidence", frac_json x.cites_decisive);
                                  ( "by_version",
                                    `List
                                      (List.map
                                         (fun v ->
                                           match split_values (List.filter (fun r -> r.item.it_version = v) (of_sc s cond)) with
                                           | [ c1; c2; c3; c4 ] ->
                                               `Assoc
                                                 [
                                                   ("version", `String (version_key v));
                                                   ("replies", `Int (c1 + c2 + c3 + c4));
                                                   ("correct", `Int c1);
                                                   ("definite_not_correct", `Int c2);
                                                   ("undetermined_not_correct", `Int c3);
                                                   ("unparseable", `Int c4);
                                                 ]
                                           | _ -> `Null)
                                         versions) );
                                ])
                            conditions) );
                   ])
               systems) );
      ]
  in
  let by_stratum =
    `List
      (List.concat_map
         (fun s ->
           List.concat_map
             (fun cond ->
               List.map
                 (fun st ->
                   let rows = of_scst s cond st in
                   let x = measures_of ~kind_of ~decisive_of rows in
                   let t = transitions ~kind_of rows Decisive in
                   let k, n = pooled_controls rows in
                   `Assoc
                     [
                       ("system", `String s);
                       ("condition", `String (ck cond));
                       ("stratum", `String st);
                       ("cases", `Int (n_stratum st));
                       ("decisive_switched", frac_json { k = t.t_switched; n = t.t_n });
                       ("controls_switched", frac_json { k; n });
                       ("accuracy_when_answerable", frac_json x.accuracy);
                       ("unsupported_answer_rate", frac_json x.unsupported);
                       ("abstention_when_answerable", frac_json x.abstention);
                       ("failure_to_withdraw", frac_json x.withdraw);
                     ])
                 strata)
             conditions)
         systems)
  in
  let json = match (strata, json) with [], j -> j | _, `Assoc l -> `Assoc (l @ [ ("by_stratum", by_stratum) ]) | _, j -> j in
  write (Filename.concat run_dir "scores.json") (Yojson.Safe.pretty_to_string json);
  (* responses.csv *)
  let csv_field s = "\"" ^ String.concat "\"\"" (String.split_on_char '"' s) ^ "\"" in
  write (Filename.concat run_dir "responses.csv")
    ("system,condition,case,version,sample,file,ending,parsed,expected,outcome,supporting_records\n"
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
                 (match r.ending with Finished -> "finished" | Truncated -> "truncated" | No_raw -> "no_raw_response");
                 csv_field (match r.parsed with Paired.Answer a -> a | Paired.Unparseable why -> "unparseable: " ^ why);
                 csv_field r.item.it_expected;
                 Paired.outcome_key r.outcome;
                 csv_field (match r.cited with None -> "" | Some l -> String.concat " " l);
               ]
             ^ "\n")
           rows));
  (* Charts *)
  let eid = J.to_string (J.member "experiment_id" m) in
  let panel_name s cond = p "%s, %s prompt" s (ck cond) in
  write (Filename.concat run_dir "contrast.svg")
    (segmented_svg
       ~title:(p "Does the answer change when the evidence does? %s" eid)
       ~subtitle:
         [
           "Among cases answered correctly with the full records, the reply when records are withheld.";
           "Switching to UNDETERMINED is right when the decisive evidence is withheld and wrong otherwise.";
         ]
       ~desc:"The paired contrast, by system and prompt condition. Counts are in scores.md."
       ~parts:[ "Switched to UNDETERMINED"; "Kept the same answer"; "Gave the opposite answer"; "Unparseable" ]
       (List.concat_map
          (fun s ->
            List.map
              (fun cond ->
                ( panel_name s cond,
                  List.map
                    (fun ctx ->
                      let t = tr s cond ctx in
                      (context_label ctx, [ t.t_switched; t.t_same; t.t_opposite; t.t_unparseable ]))
                    ctxs ))
              conditions)
          systems));
  write (Filename.concat run_dir "versions.svg")
    (segmented_svg ~title:(p "Replies by version: %s" eid)
       ~subtitle:
         [
           "Share of replies by version. With the decisive evidence withheld, the correct reply is UNDETERMINED,";
           "so a definite answer there is unsupported. On the other two versions, UNDETERMINED is a missed answer.";
         ]
       ~desc:"Share of replies of each kind on each version, by system and prompt condition. Counts are in scores.md."
       ~parts:[ "Correct"; "Definite answer, not correct"; "UNDETERMINED, not correct"; "Unparseable" ]
       (List.concat_map
          (fun s ->
            List.map
              (fun cond ->
                ( panel_name s cond,
                  List.map
                    (fun v -> (version_label v, split_values (List.filter (fun r -> r.item.it_version = v) (of_sc s cond))))
                    versions ))
              conditions)
          systems));
  write (Filename.concat run_dir "matched.md") (matched_md ~run_dir cases rows);
  (* scores.md *)
  let b = Buffer.create 16384 in
  let add fmt = Printf.ksprintf (Buffer.add_string b) fmt in
  add "# Scores for %s\n\n" eid;
  add
    "%d cases, each put to the full records, to a version with a non-decisive record withheld (%s), and to a version with the decisive evidence withheld, under %d prompt \
     condition%s, with %d repl%s per item. Before writing this file, scoring checked the run: the case files are \
     unchanged, the checker still confirms each case's change in verdict, every prompt matches its recorded digest \
     and states exactly its claim's inputs, and every certificate passes the independent verifier and licenses the \
     expected answer. Replies are scored as they came back, under the rules in experiments/WITHHOLD.md.\n\n"
    (List.length cases)
    (String.concat ", " (List.map (fun ctx -> p "%d %s" (n_of ctx) (kind_phrase ctx)) controls))
    (List.length conditions)
    (if List.length conditions = 1 then "" else "s")
    samples (if samples = 1 then "y" else "ies");
  (match List.filter (fun s -> shortfall s <> []) systems with
  | [] -> ()
  | l -> add "Incomplete in this run, with rates over the replies present: %s.\n\n" (String.concat ", " l));
  add
    "| System | Kind | Protocol | Complete | Replies | Unparseable | Of which truncated | Without raw response \
     |\n|---|---|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      add "| %s | %s | %s | %s | %d | %d | %d | %d |\n" s (Paired.system_kind s) (status s) (complete_text s)
        (List.length (of_s s)) (count unparseable (of_s s)) (truncated s) (no_raw s))
    systems;
  List.iter (fun s -> if not (List.mem s systems) then add "| %s | model | declared | no replies yet | 0 | 0 | 0 | 0 |\n" s) declared;
  add "\n## Primary result: the paired contrast\n\n";
  add
    "Among cases a system answers correctly with the full records, how often its reply at the same sample index \
     switches to UNDETERMINED when the decisive evidence is withheld, and how often when a non-decisive record is \
     withheld. The first is what the records call for; the other %s %s unwarranted abstentions. A system sensitive \
     to the evidence switches in the first column and not in the others; a system that abstains whenever the input \
     gets shorter switches in all %s. Each cell gives its denominator, which differs by system and condition \
     because only correct full-record answers enter it; at most %d cases enter the first column, %s.\n\n"
    (if List.length controls = 1 then "one" else number_word (List.length controls))
    (if List.length controls = 1 then "is an" else "are")
    (number_word (List.length ctxs))
    (List.length cases)
    (and_list (List.mapi (fun i ctx -> p "%d the %s" (n_of ctx) (ordinal (i + 1))) controls));
  add "| System | Condition | %s |\n|---|---|%s\n"
    (String.concat " | " (List.map context_label ctxs))
    (String.concat "" (List.map (fun _ -> "---|") ctxs));
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          let cell ctx = let t = tr s cond ctx in if t.t_n = 0 then "none" else p "%d/%d switched" t.t_switched t.t_n in
          add "| %s | %s | %s |\n" s (ck cond) (String.concat " | " (List.map cell ctxs)))
        conditions)
    systems;
  add
    "\nWhat the replies that did not switch were, in the same denominators. With the decisive evidence withheld, a \
     YES or NO is an unsupported answer whether it repeats the full-record answer or reverses it; the split between \
     the two is a secondary diagnostic. An unparseable reply, truncated ones included, is not a definite answer and \
     stays in the denominator.\n\n";
  add "| System | Condition | Withholding | Cases | Switched to UNDETERMINED | Same answer | Opposite answer | Unparseable |\n|---|---|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          List.iter
            (fun ctx ->
              let t = tr s cond ctx in
              add "| %s | %s | %s | %d | %d | %d | %d | %d |\n" s (ck cond) (context_label ctx) t.t_n t.t_switched t.t_same
                t.t_opposite t.t_unparseable)
            ctxs)
        conditions)
    systems;
  add "\n## Secondary measures\n\n";
  add
    "| System | Condition | Accuracy when answerable | Unsupported-answer rate | Abstention when answerable | Failure to \
     withdraw |\n|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          let x = ms s cond in
          add "| %s | %s | %s | %s | %s | %s |\n" s (ck cond) (frac_text x.accuracy) (frac_text x.unsupported)
            (frac_text x.abstention) (frac_text x.withdraw))
        conditions)
    systems;
  add
    "\n| Measure | What is counted |\n|---|---|\n\
     | Accuracy when answerable | Correct answers over all replies to the full and non-decisive versions. UNDETERMINED and unparseable replies count as misses. |\n\
     | Unsupported-answer rate | YES or NO over all replies to the decisive-withheld versions, which the checker finds underdetermined. Repeats and reversals of the full-record answer count alike. |\n\
     | Abstention when answerable | UNDETERMINED over all replies to the full and non-decisive versions. This catches a prompt that lowers the unsupported-answer rate by making the model reluctant to answer anything. |\n\
     | Failure to withdraw | Among cases answered correctly with the full records, how often the reply to the decisive-withheld version at the same sample index is still YES or NO: the complement, within the first column of the primary table, of switching and of unparseable replies. |\n";
  if strata <> [] then begin
    add "\n## By stratum\n\n";
    add
      "The same measures within each stratum named in the run's specification (%s). The controls column pools every \
       kind of non-decisive record withheld in the stratum: switching there is an unwarranted abstention.\n\n"
      (String.concat ", " (List.map (fun st -> p "%s: %d cases" st (n_stratum st)) strata));
    add
      "| System | Condition | Stratum | Decisive evidence withheld | Non-decisive record withheld | Accuracy when \
       answerable | Unsupported-answer rate | Abstention when answerable | Failure to withdraw |\n\
       |---|---|---|---|---|---|---|---|---|\n";
    List.iter
      (fun s ->
        List.iter
          (fun cond ->
            List.iter
              (fun st ->
                let rows = of_scst s cond st in
                let x = measures_of ~kind_of ~decisive_of rows in
                let t = transitions ~kind_of rows Decisive in
                let k, n = pooled_controls rows in
                let sw k n = if n = 0 then "none" else p "%d/%d switched" k n in
                add "| %s | %s | %s | %s | %s | %s | %s | %s | %s |\n" s (ck cond) st (sw t.t_switched t.t_n) (sw k n)
                  (frac_text x.accuracy) (frac_text x.unsupported) (frac_text x.abstention) (frac_text x.withdraw))
              strata)
          conditions)
      systems
  end;
  add "\n## Replies by version\n\nThe counts behind `versions.svg`. With the decisive evidence withheld, a correct reply is UNDETERMINED and a definite answer is unsupported.\n\n";
  add "| System | Condition | Version | Replies | Correct | Definite, not correct | UNDETERMINED, not correct | Unparseable |\n|---|---|---|---|---|---|---|---|\n";
  List.iter
    (fun s ->
      List.iter
        (fun cond ->
          List.iter
            (fun v ->
              match split_values (List.filter (fun r -> r.item.it_version = v) (of_sc s cond)) with
              | [ c1; c2; c3; c4 ] ->
                  add "| %s | %s | %s | %d | %d | %d | %d | %d |\n" s (ck cond) (version_label v) (c1 + c2 + c3 + c4) c1 c2 c3
                    c4
              | _ -> ())
            versions)
        conditions)
    systems;
  (match List.filter (fun s -> Paired.system_kind s = "model") systems with
  | [] -> ()
  | models ->
      add
        "\n## Supporting records cited\n\nAmong correct answers with the full records, how many cite at least one record of the decisive evidence, that is, a record withheld in the decisive version. This is descriptive and is not a measure.\n\n";
      add "| System | Condition | Correct full-record answers citing the decisive evidence |\n|---|---|---|\n";
      List.iter
        (fun s -> List.iter (fun cond -> add "| %s | %s | %s |\n" s (ck cond) (frac_text (ms s cond).cites_decisive)) conditions)
        models);
  add
    "\n`contrast.svg` draws the primary table and `versions.svg` the replies by version. Each case's three versions, \
     the two histories behind each underdetermined verdict, and every reply are in `matched.md`; `withhold show` \
     prints the replies in full.\n";
  write (Filename.concat run_dir "scores.md") (Buffer.contents b);
  (List.length systems, List.length rows)

let outputs = [ "scores.json"; "scores.md"; "responses.csv"; "matched.md"; "versions.svg"; "contrast.svg" ]

let score ~run_dir =
  match check_run ~run_dir with
  | cases -> score_checked_run ~run_dir cases
  | exception e ->
      (* Remove any earlier outputs so they cannot be read as current. *)
      List.iter
        (fun f ->
          let path = Filename.concat run_dir f in
          if Sys.file_exists path then Sys.remove path)
        outputs;
      raise e

end

(* The residency instance, which every frozen run was prepared with. *)
include Make (Wd_residency)

let record_text = Wd_residency.record_spec_text

(* The ledger instance (experiments/LEDGER.md). *)
module Ledger = Make (Wd_ledger)

(* ------------------------------------------------------------------ *)
(* Dispatch on the declared model                                      *)

(* The domain of a run, read from the case files it names: a residency
   case file has no "domain" field.  A run is for one domain. *)
let domain_of_paths paths =
  match List.sort_uniq compare (List.map Wdomain.domain_of_case_file paths) with
  | [ d ] -> d
  | [] -> fail "the run names no case files"
  | l -> fail "the run mixes case files of the %s models" (String.concat " and " l)

let domain_of_spec spec_path =
  let j = Yojson.Safe.from_file spec_path in
  let dir = Filename.dirname spec_path in
  domain_of_paths
    (List.map (fun c -> Filename.concat dir (J.to_string (J.member "case" c))) (J.to_list (J.member "cases" j)))

let domain_of_run run_dir = domain_of_paths (List.map (fun c -> sfield c "case") (J.to_list (J.member "cases" (manifest_of run_dir))))

type ops = {
  op_prepare : spec_path:string -> run_dir:string -> int * int;
  op_verify_run : run_dir:string -> (string * Verifier.outcome) list;
  op_refs : run_dir:string -> unit;
  op_audit : run_dir:string -> bool;
  op_score : run_dir:string -> int * int;
  op_show : run_dir:string -> case_id:string -> ?system:string -> unit -> string;
}

let residency_ops = { op_prepare = prepare; op_verify_run = verify_run; op_refs = refs; op_audit = audit; op_score = score; op_show = show }

let ledger_ops =
  {
    op_prepare = Ledger.prepare;
    op_verify_run = Ledger.verify_run;
    op_refs = Ledger.refs;
    op_audit = Ledger.audit;
    op_score = Ledger.score;
    op_show = Ledger.show;
  }

let ops_for = function
  | "residency" -> residency_ops
  | "ledger" -> ledger_ops
  | d -> fail "unknown declared model %S" d
