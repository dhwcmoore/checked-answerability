(* engine.ml

   Calls into the extracted checker and assembles what the presentation
   needs.  Every verdict shown comes from [Checked.run] or
   [Checked.run_family].  This module only chooses which compatible
   histories to display, and any history it chooses is validated by the
   extracted [check_split] or [check_member] before it is used.  If a
   chosen pair failed validation, the checker's own witnesses would be
   shown instead and the failure recorded. *)

open Checked
open Domain

type status = S_determined of answer | S_underdetermined | S_inconsistent

let status_of = function
  | Determined (v, _) -> S_determined v
  | Underdetermined _ -> S_underdetermined
  | Inconsistent -> S_inconsistent

let same_status a b =
  match (a, b) with
  | S_determined x, S_determined y -> answer_eqb x y
  | S_underdetermined, S_underdetermined | S_inconsistent, S_inconsistent -> true
  | _ -> false

let status_key = function
  | S_determined _ -> "determined"
  | S_underdetermined -> "underdetermined"
  | S_inconsistent -> "inconsistent"

type shown =
  | Show_determined of answer * history
  | Show_split of history * history
  | Show_inconsistent

type result = {
  verdict : (history, answer) verdict;
  record_reading : answer option;  (* what the records say, for record and rule questions *)
  shown : shown;
  model_size : int;
  fibre_size : int;
  validated : bool;
}

type input = {
  assumptions : assumption list;
  record_specs : record_spec list;
  question : question;
}

let records c inp = List.map (to_record c) inp.record_specs

(* A plainness score used only to choose which compatible histories to
   display.  It prefers histories with fewer moves, fresh renewals,
   reliable visits, and an original application that matches the first
   month.  It has no bearing on any verdict. *)
let score (h : history) =
  moves h
  + (if h.fresh0 then 0 else 1)
  + (if h.fresh1 then 0 else 1)
  + (if h.fresh2 then 0 else 1)
  + (if h.visits_reliable then 0 else 1)
  + if h.prior = h.res0 then 0 else 1

let min_by f = function
  | [] -> None
  | x :: rest -> Some (List.fold_left (fun best y -> if f y < f best then y else best) x rest)

let model c = enum (n_addresses c)

let fibre c inp =
  let cs = case_conditions inp.assumptions (records c inp) in
  List.filter (fun h -> compat cs h) (model c)

let run_input c inp =
  run (n_addresses c) (flags c) inp.assumptions (records c inp) inp.question

let evaluate c inp =
  let recs = records c inp in
  let n = n_addresses c in
  let fl = flags c in
  let q = eval_q fl recs inp.question in
  let verdict = run_input c inp in
  let fib = fibre c inp in
  let model_size = List.length (model c) in
  let shown, validated =
    match verdict with
    | Inconsistent -> (Show_inconsistent, true)
    | Determined (v, w) -> (
        match min_by score fib with
        | Some h when check_member n inp.assumptions recs h && answer_eqb (q h) v -> (Show_determined (v, h), true)
        | _ -> (Show_determined (v, w), false))
    | Underdetermined (h1, h2) -> (
        (* Best history for each answer value, then the two plainest. *)
        let groups =
          List.fold_left
            (fun acc h ->
              let a = q h in
              match List.partition (fun (a', _) -> answer_eqb a a') acc with
              | [ (_, best) ], rest -> if score h < score best then (a, h) :: rest else (a, best) :: rest
              | _, rest -> (a, h) :: rest)
            [] fib
        in
        let sorted = List.sort (fun (_, x) (_, y) -> compare (score x) (score y)) groups in
        match sorted with
        | (_, a) :: (_, b) :: _ when check_split n fl inp.assumptions recs inp.question a b ->
            (Show_split (a, b), true)
        | _ -> (Show_split (h1, h2), false))
  in
  { verdict; record_reading = read_records recs inp.question; shown; model_size; fibre_size = List.length fib; validated }

(* ------------------------------------------------------------------ *)
(* Why no compatible history gives a different answer                   *)

type exclusion_group = { by : label; count : int; example : history }

let explain_determined c inp v =
  let recs = records c inp in
  let table = run_exclusions (n_addresses c) (flags c) inp.assumptions recs inp.question v in
  let groups =
    List.fold_left
      (fun acc (h, o) ->
        match o with
        | None -> acc (* impossible when the verdict is determined, by run_exclusions_sound *)
        | Some l -> (
            match List.partition (fun g -> g.by = l) acc with
            | [ g ], rest ->
                { g with count = g.count + 1; example = (if score h < score g.example then h else g.example) }
                :: rest
            | _, rest -> { by = l; count = 1; example = h } :: rest))
      [] table
  in
  let unexplained = List.length (List.filter (fun (_, o) -> o = None) table) in
  let index_of a =
    let rec go i = function [] -> i | b :: rest -> if b = a then i else go (i + 1) rest in
    go 0 inp.assumptions
  in
  let order = function LRecord i -> i | LAssumption a -> 1000 + index_of a in
  (List.length table, unexplained, List.sort (fun a b -> compare (order a.by) (order b.by)) groups)

(* ------------------------------------------------------------------ *)
(* Which assumptions and records the verdict depends on                *)

type dependence = {
  assumption_effects : (assumption * status) list;  (* assumptions whose removal changes the verdict *)
  record_effects : (record_spec * status) list;     (* records whose removal changes the verdict *)
}

let remove_nth i l = List.filteri (fun j _ -> j <> i) l

let dependence c inp =
  let base = status_of (run_input c inp) in
  let assumption_effects =
    List.filter_map
      (fun a ->
        let inp' = { inp with assumptions = List.filter (fun b -> b <> a) inp.assumptions } in
        let s = status_of (run_input c inp') in
        if same_status s base then None else Some (a, s))
      inp.assumptions
  in
  let record_effects =
    if not (is_world inp.question) then []
    else
      List.concat
        (List.mapi
           (fun i r ->
             let inp' = { inp with record_specs = remove_nth i inp.record_specs } in
             let s = status_of (run_input c inp') in
             if same_status s base then [] else [ (r, s) ])
           inp.record_specs)
  in
  { assumption_effects; record_effects }

(* ------------------------------------------------------------------ *)
(* Robustness across the family of assumption sets                     *)

type family_result = {
  per_set : (assumption_set * status) list;
  fam_status : answer family_status;
}

let family c (sets : assumption_set list) record_specs question =
  let recs = List.map (to_record c) record_specs in
  let vds, st =
    run_family (n_addresses c) (flags c) (List.map (fun s -> s.set_assumptions) sets) recs question
  in
  { per_set = List.map2 (fun s v -> (s, status_of v)) sets vds; fam_status = st }

let family_key = function
  | FamEmpty -> "empty"
  | FamHasInconsistent -> "has_inconsistent"
  | FamHasUnderdetermined -> "has_underdetermined"
  | FamDivergent -> "divergent"
  | FamRobust _ -> "robust"

(* ------------------------------------------------------------------ *)
(* Evidence update                                                     *)

type update_result = {
  before : result;
  after : result;
  added : record_spec;
  contrary_count : int;              (* contrary histories compatible before the update *)
  all_fail_new : bool;               (* runtime recheck of evidence_update_sound *)
  representative : history option;   (* plainest contrary history ruled out *)
  after_dependence : dependence;
}

let update c inp (added : record_spec) =
  let before = evaluate c inp in
  let inp_after = { inp with record_specs = inp.record_specs @ [ added ] } in
  let after = evaluate c inp_after in
  let contrary, all_fail_new =
    match after.verdict with
    | Determined (v, _) when is_world inp.question ->
        let l = contrary_before (n_addresses c) (flags c) inp.assumptions (records c inp) inp.question v in
        let r = to_record c added in
        (l, List.for_all (fun h -> not (record_ok r h)) l)
    | _ -> ([], false)
  in
  {
    before;
    after;
    added;
    contrary_count = List.length contrary;
    all_fail_new;
    representative = min_by score contrary;
    after_dependence = dependence c inp_after;
  }

(* ------------------------------------------------------------------ *)
(* What would settle an open question                                   *)

(* When the records leave a question about the world open, the checker
   cannot produce what happened, but it can say what further observation
   would decide it.  An observation is a kind of record in a month; its
   outcomes are the addresses such a record could list.  For each outcome
   the extracted checker is run on the claim's records with that record
   added, under the same assumptions.  An outcome that no compatible
   history allows is impossible and is dropped.  The observation settles
   the question when at least one outcome is possible and every possible
   outcome gives a determined verdict; the answer each outcome gives is
   kept.  Each outcome is a separate run of the checker on a hypothetical
   record, so nothing here changes any verdict of the case. *)

type observation = {
  o_kind : kind;
  o_month : int;
  o_outcomes : (int * answer) list;  (* possible outcome (address index) and the answer it settles *)
}

let observation c inp kind month =
  let outcomes =
    List.init (n_addresses c) (fun a ->
        let r = { rec_id = "observation"; rec_kind = kind; rec_month = month; rec_addr = addr_id c a; rec_desc = "" } in
        (a, run_input c { inp with record_specs = inp.record_specs @ [ r ] }))
  in
  let possible = List.filter (fun (_, v) -> match v with Inconsistent -> false | _ -> true) outcomes in
  let settled = List.filter_map (fun (a, v) -> match v with Determined (ans, _) -> Some (a, ans) | _ -> None) possible in
  if possible <> [] && List.length settled = List.length possible then
    Some { o_kind = kind; o_month = month; o_outcomes = settled }
  else None

(* Every single observation that would settle the question, or [] when
   the question is not an open question about the world. *)
let would_settle c inp =
  match run_input c inp with
  | Underdetermined _ when is_world inp.question ->
      List.concat_map
        (fun kind -> List.filter_map (fun m -> observation c inp kind m) [ 0; 1; 2 ])
        [ Register; Renewal; HomeVisit ]
  | _ -> []
