(* interpret.ml

   The interpretation layer.  In the full system a language model
   proposes a formal question for the person's plain-language question.
   In this prototype the proposal is scripted in the case file, which
   lets a demo case propose a deliberately wrong reading, and a small
   keyword matcher supplies a second reading.  Both stand in for the
   language model and both are outside the verified core.

   This layer certifies nothing.  It makes interpretation failures
   observable: the interpretation is shown before any certified result,
   clarification is requested when plausible readings differ
   materially, a correction from the person asking is accepted, and no
   verdict is presented until the person has settled the reading.  It
   does not detect every mismatch, and the evaluation scores mismatches
   against an annotated question set rather than trusting this layer. *)

open Checked
open Domain

type source = Proposal | Matcher

type candidate = { form : question; source : source }

type how =
  | Confirmed_by_user
  | Corrected_by_user of question option  (* the reading that was corrected, if there was one *)

type settled = {
  final : question;
  how : how;
  candidates : candidate list;
  difference : string option;  (* why clarification was requested, if it was *)
}

(* A reading is settled only by the person's response.  Until then the
   system shows the proposed reading, or the competing readings, and
   presents no verdict: a certificate is bound to a settled reading, so
   an unsettled one has nothing to certify. *)
type outcome =
  | Unsupported of string
  | Awaiting_clarification of candidate list * string
  | Awaiting_confirmation of candidate
  | Settled of settled

let outcome_key = function
  | Unsupported _ -> "unsupported"
  | Awaiting_clarification _ -> "awaiting_clarification"
  | Awaiting_confirmation _ -> "awaiting_confirmation"
  | Settled { how = Confirmed_by_user; _ } -> "confirmed"
  | Settled { how = Corrected_by_user _; _ } -> "corrected"

let source_label = function
  | Proposal -> "language-model proposal (scripted in this prototype)"
  | Matcher -> "keyword matcher"

let contains hay needle =
  let n = String.length needle and h = String.length hay in
  let rec go i = i + n <= h && (String.sub hay i n = needle || go (i + 1)) in
  n = 0 || go 0

let month_in c t =
  let rec go i =
    if i >= Array.length c.months then None
    else if contains t (String.lowercase_ascii c.months.(i)) then Some (month_of_int i)
    else go (i + 1)
  in
  go 0

(* Words that signal a question about reasons, intentions or norms,
   which the declared model does not represent. *)
let out_of_scope = [ "why"; "voluntar"; "intend"; "reason"; "should"; "deserve" ]

let matcher c text : (question list, string) result =
  let t = String.lowercase_ascii text in
  let has = contains t in
  match List.find_opt has out_of_scope with
  | Some stem ->
      (* Report the word as it appears in the question. *)
      let words = String.split_on_char ' ' t in
      let strip w = String.concat "" (List.map (String.make 1) (List.filter (fun ch -> ch <> '?' && ch <> ',' && ch <> '.') (List.init (String.length w) (String.get w)))) in
      let w = match List.find_opt (fun w -> contains w stem) words with Some w -> strip w | None -> stem in
      Error
        (Printf.sprintf
           "The question turns on \"%s\", which concerns reasons or intentions. The declared model represents \
            residence, records and observation rules only."
           w)
  | None ->
      let m = match month_in c t with Some m -> m | None -> M2 in
      let out = ref [] in
      let add q = if not (List.mem q !out) then out := !out @ [ q ] in
      if has "rule" || has "select" then add QRuleSelects;
      if has "register" && (has "list" || has "say" || has "show") then add (QLatestOfKind Register);
      if has "renewal" && (has "list" || has "say" || has "show") then add (QLatestOfKind Renewal);
      if has "newest record" || has "latest record" || has "most recent record" then add QNewestListed;
      if has "move" then add QMoved;
      let lives = has "live" || has "living" || has "reside" in
      if lives && has "outside" then add (QOutside m) else if lives then add (QResidence m);
      if !out = [] then Error "No supported question form matched the wording." else Ok !out

(* Two readings differ materially if they ask for different kinds of
   fact, or if the checker gives them different verdicts on the case.
   The verdicts are computed but not shown until the reading is settled. *)
let material_difference c (set : assumption_set) record_specs (cands : candidate list) =
  match cands with
  | [] | [ _ ] -> None
  | first :: rest -> (
      let k0 = question_kind first.form in
      match List.find_opt (fun x -> question_kind x.form <> k0) rest with
      | Some x ->
          Some
            (Printf.sprintf "One reading asks for a %s and another asks for a %s."
               (qkind_label k0) (qkind_label (question_kind x.form)))
      | None -> (
          let st q =
            Engine.status_of
              (Engine.run_input c { Engine.assumptions = set.set_assumptions; record_specs; question = q })
          in
          let s0 = st first.form in
          match List.find_opt (fun x -> not (Engine.same_status (st x.form) s0)) rest with
          | Some _ -> Some "The readings ask for the same kind of fact, but the checker gives them different verdicts."
          | None -> None))

let interpret c set record_specs (q : question_spec) : outcome =
  let matched = matcher c q.q_text in
  let proposal = match q.q_proposal with Some p -> [ { form = p; source = Proposal } ] | None -> [] in
  let from_matcher =
    match matched with
    | Ok l -> List.filter_map (fun f -> if q.q_proposal = Some f then None else Some { form = f; source = Matcher }) l
    | Error _ -> []
  in
  let cands = proposal @ from_matcher in
  let diff = material_difference c set record_specs cands in
  let first = match cands with x :: _ -> Some x.form | [] -> None in
  match q.q_response with
  | Some (Confirm f) when List.exists (fun x -> x.form = f) cands ->
      Settled { final = f; how = Confirmed_by_user; candidates = cands; difference = diff }
  | Some (Confirm f) | Some (Correct f) ->
      (* A reading the system did not propose is a correction. *)
      Settled { final = f; how = Corrected_by_user first; candidates = cands; difference = diff }
  | None -> (
      match (cands, diff) with
      | [], _ -> Unsupported (match matched with Error e -> e | Ok _ -> "No supported question form matched the wording.")
      | _, Some d -> Awaiting_clarification (cands, d)
      | x :: _, None -> Awaiting_confirmation x)
