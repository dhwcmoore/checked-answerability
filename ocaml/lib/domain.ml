(* domain.ml

   Case files, their JSON encoding, and the plain-language text for every
   element of the declared model.  This module is part of the trusted
   base: it builds the typed inputs on which the Rocq proofs apply, so a
   mistake here would make the checker answer a different case from the
   one on screen.  It is kept small and free of logic for that reason. *)

open Checked

exception Bad_case of string

let fail fmt = Printf.ksprintf (fun s -> raise (Bad_case s)) fmt

type address = { a_id : string; a_label : string; a_inside : bool }

type record_spec = {
  rec_id : string;
  rec_kind : kind;
  rec_month : int;
  rec_addr : string;
  rec_desc : string;
}

type assumption_set = {
  set_id : string;
  set_label : string;
  set_assumptions : assumption list;
  set_notes : string;
}

type use = Inform | Deny_benefit

(* The person's reply to a proposed reading.  Both forms name the
   reading they settle on, so the case file records exactly which
   question each certificate may be bound to. *)
type response = Confirm of question | Correct of question

type expectation = { e_status : string; e_value : string option; e_reading : string option }

type question_spec = {
  q_id : string;
  q_text : string;
  q_use : use;
  q_proposal : question option;
  q_response : response option;
  q_expect : expectation option;
  q_expect_sets : (string * expectation) list;
  q_expect_family : string option;
  q_expect_interp : string option;
}

type update_spec = {
  u_id : string;
  u_label : string;
  u_record : record_spec;
  u_question : string;
  u_expect : expectation option;
  u_expect_ruled_out_all : bool option;
}

(* A withholding is the converse of an update: the same question under
   the same assumptions, put to the case's records with the named ones
   left out.  The records that remain keep their order. *)
type withholding_spec = {
  w_id : string;
  w_label : string;
  w_question : string;
  w_withheld : string list;
  w_expect : expectation option;
}

type case = {
  case_id : string;
  title : string;
  summary : string;
  months : string array;
  addresses : address array;
  records : record_spec list;
  sets : assumption_set list;
  primary : string;
  family : string list;
  questions : question_spec list;
  updates : update_spec list;
  withholdings : withholding_spec list;
}

(* ------------------------------------------------------------------ *)
(* Names                                                               *)

let kind_key = function Register -> "register" | Renewal -> "renewal" | HomeVisit -> "home_visit"

let kind_of_key = function
  | "register" -> Register
  | "renewal" -> Renewal
  | "home_visit" -> HomeVisit
  | s -> fail "unknown record kind %S" s

let kind_label = function
  | Register -> "Register entry"
  | Renewal -> "Renewal form"
  | HomeVisit -> "Home visit"

let assumption_key = function
  | RenewalsCurrent -> "renewals_current"
  | VisitsFindResidence -> "visits_find_residence"
  | AtMostOneMove -> "at_most_one_move"
  | NoMove -> "no_move"
  | MovedInWindow -> "moved_in_window"
  | PriorMatchesFirst -> "prior_matches_first"

let assumption_of_key = function
  | "renewals_current" -> RenewalsCurrent
  | "visits_find_residence" -> VisitsFindResidence
  | "at_most_one_move" -> AtMostOneMove
  | "no_move" -> NoMove
  | "moved_in_window" -> MovedInWindow
  | "prior_matches_first" -> PriorMatchesFirst
  | s -> fail "unknown assumption %S" s

let all_assumptions =
  [ RenewalsCurrent; VisitsFindResidence; AtMostOneMove; NoMove; MovedInWindow; PriorMatchesFirst ]

let month_of_int = function 0 -> M0 | 1 -> M1 | 2 -> M2 | i -> fail "month index %d out of range" i
let int_of_month = function M0 -> 0 | M1 -> 1 | M2 -> 2

(* ------------------------------------------------------------------ *)
(* Lookups                                                             *)

let addr_index c id =
  let rec go i =
    if i >= Array.length c.addresses then fail "unknown address id %S" id
    else if c.addresses.(i).a_id = id then i
    else go (i + 1)
  in
  go 0

let addr_id c i =
  if i < 0 || i >= Array.length c.addresses then fail "address index %d out of range" i
  else c.addresses.(i).a_id

let addr c i = c.addresses.(i)

let month_name c m = c.months.(int_of_month m)

let find_set c id =
  match List.find_opt (fun s -> s.set_id = id) c.sets with
  | Some s -> s
  | None -> fail "unknown assumption set %S" id

let primary_set c = find_set c c.primary

(* A record id may name one of the case's records or the record of an
   evidence update. *)
let find_record c id =
  match List.find_opt (fun r -> r.rec_id = id) c.records with
  | Some r -> r
  | None -> (
      match List.find_opt (fun u -> u.u_record.rec_id = id) c.updates with
      | Some u -> u.u_record
      | None -> fail "unknown record id %S" id)

let to_record c (r : record_spec) : record =
  { r_kind = r.rec_kind; r_month = month_of_int r.rec_month; r_addr = addr_index c r.rec_addr }

let flags c = Array.to_list (Array.map (fun a -> a.a_inside) c.addresses)
let n_addresses c = Array.length c.addresses

(* ------------------------------------------------------------------ *)
(* JSON decoding                                                       *)

module J = Yojson.Safe.Util

let str j k = try J.to_string (J.member k j) with _ -> fail "field %S must be a string" k
let str_opt j k = match J.member k j with `Null -> None | `String s -> Some s | _ -> fail "field %S must be a string" k
let str_default j k d = match str_opt j k with Some s -> s | None -> d
let list j k = match J.member k j with `Null -> [] | `List l -> l | _ -> fail "field %S must be a list" k

let month_of_json months j =
  match j with
  | `Int i -> if i >= 0 && i < 3 then i else fail "month index %d out of range" i
  | `String s ->
      let s' = String.lowercase_ascii s in
      let rec go i =
        if i >= Array.length months then fail "unknown month %S" s
        else if String.lowercase_ascii months.(i) = s' then i
        else go (i + 1)
      in
      go 0
  | _ -> fail "month must be an index or a month name"

let question_of_json months j : question =
  match str j "type" with
  | "newest_listed" -> QNewestListed
  | "latest_of_kind" -> QLatestOfKind (kind_of_key (str j "kind"))
  | "rule_selects" -> QRuleSelects
  | "residence" -> QResidence (month_of_int (month_of_json months (J.member "month" j)))
  | "outside" -> QOutside (month_of_int (month_of_json months (J.member "month" j)))
  | "moved" -> QMoved
  | s -> fail "unknown question type %S" s

let question_to_json c (q : question) : Yojson.Safe.t =
  match q with
  | QNewestListed -> `Assoc [ ("type", `String "newest_listed") ]
  | QLatestOfKind k -> `Assoc [ ("type", `String "latest_of_kind"); ("kind", `String (kind_key k)) ]
  | QRuleSelects -> `Assoc [ ("type", `String "rule_selects") ]
  | QResidence m -> `Assoc [ ("type", `String "residence"); ("month", `String (month_name c m)) ]
  | QOutside m -> `Assoc [ ("type", `String "outside"); ("month", `String (month_name c m)) ]
  | QMoved -> `Assoc [ ("type", `String "moved") ]

let record_of_json months j =
  {
    rec_id = str j "id";
    rec_kind = kind_of_key (str j "kind");
    rec_month = month_of_json months (J.member "month" j);
    rec_addr = str j "address";
    rec_desc = str_default j "description" "";
  }

let expectation_of_json j =
  match j with
  | `Null -> None
  | _ -> Some { e_status = str j "status"; e_value = str_opt j "value"; e_reading = str_opt j "record_reading" }

let use_of_key = function
  | "inform" -> Inform
  | "deny_benefit" -> Deny_benefit
  | s -> fail "unknown intended use %S" s

let use_key = function Inform -> "inform" | Deny_benefit -> "deny_benefit"

let response_of_json months j =
  match j with
  | `Null -> None
  | _ -> (
      let form () =
        match J.member "form" j with
        | `Null -> fail "a user response must name the reading it settles on (field \"form\")"
        | f -> question_of_json months f
      in
      match str j "action" with
      | "confirm" -> Some (Confirm (form ()))
      | "correct" -> Some (Correct (form ()))
      | s -> fail "unknown response action %S" s)

let question_spec_of_json months j =
  let sets_expect =
    match J.member "expect_sets" j with
    | `Assoc l -> List.filter_map (fun (k, v) -> Option.map (fun e -> (k, e)) (expectation_of_json v)) l
    | `Null -> []
    | _ -> fail "expect_sets must be an object"
  in
  {
    q_id = str j "id";
    q_text = str j "user_text";
    q_use = use_of_key (str_default j "intended_use" "inform");
    q_proposal =
      (match J.member "proposal" j with `Null -> None | p -> Some (question_of_json months p));
    q_response = response_of_json months (J.member "user_response" j);
    q_expect = expectation_of_json (J.member "expect" j);
    q_expect_sets = sets_expect;
    q_expect_family = str_opt j "expect_family";
    q_expect_interp = str_opt j "expect_interpretation";
  }

(* ------------------------------------------------------------------ *)
(* Claims                                                              *)

(* A claim is one checked question, one evidence update, or one
   withholding, under one assumption set.  Its id is the step id and the
   set id joined by a double underscore; case loading rejects any case in
   which two claims would share an id.  Only steps whose reading the
   person has settled are claims: a certificate can be bound to nothing
   else.  The records of a claim are the case's records, followed by the
   added record for an update, or less the withheld records for a
   withholding. *)

type step = Step_question of question_spec | Step_update of update_spec | Step_withholding of withholding_spec

(* The records a withholding leaves visible, in the order supplied. *)
let visible_records c (w : withholding_spec) = List.filter (fun r -> not (List.mem r.rec_id w.w_withheld)) c.records

type claim_ref = {
  cr_id : string;
  cr_step : step;
  cr_set : assumption_set;
  cr_question : question;
  cr_records : record_spec list;
}

let claim_id step_id set_id = step_id ^ "__" ^ set_id

let settled_form (q : question_spec) =
  match q.q_response with Some (Confirm f) | Some (Correct f) -> Some f | None -> None

let claims c : claim_ref list =
  let on_question q =
    match settled_form q with
    | None -> []
    | Some f ->
        List.map
          (fun s -> { cr_id = claim_id q.q_id s.set_id; cr_step = Step_question q; cr_set = s; cr_question = f; cr_records = c.records })
          c.sets
  in
  let on_update u =
    match List.find_opt (fun q -> q.q_id = u.u_question) c.questions with
    | None -> []
    | Some q -> (
        match settled_form q with
        | None -> []
        | Some f ->
            List.map
              (fun s ->
                {
                  cr_id = claim_id u.u_id s.set_id;
                  cr_step = Step_update u;
                  cr_set = s;
                  cr_question = f;
                  cr_records = c.records @ [ u.u_record ];
                })
              c.sets)
  in
  let on_withholding w =
    match List.find_opt (fun q -> q.q_id = w.w_question) c.questions with
    | None -> []
    | Some q -> (
        match settled_form q with
        | None -> []
        | Some f ->
            List.map
              (fun s ->
                {
                  cr_id = claim_id w.w_id s.set_id;
                  cr_step = Step_withholding w;
                  cr_set = s;
                  cr_question = f;
                  cr_records = visible_records c w;
                })
              c.sets)
  in
  List.concat_map on_question c.questions @ List.concat_map on_update c.updates
  @ List.concat_map on_withholding c.withholdings

let find_claim c id = List.find_opt (fun cr -> cr.cr_id = id) (claims c)

let check_unique what ids =
  let sorted = List.sort compare ids in
  let rec go = function
    | a :: (b :: _ as rest) -> if a = b then fail "duplicate %s %S" what a else go rest
    | _ -> ()
  in
  go sorted

let case_of_json (j : Yojson.Safe.t) : case =
  let months =
    match list j "months" with
    | [ a; b; c ] -> [| J.to_string a; J.to_string b; J.to_string c |]
    | [] -> [| "January"; "February"; "March" |]
    | _ -> fail "months must list exactly three names"
  in
  let addresses =
    Array.of_list
      (List.map
         (fun a ->
           { a_id = str a "id"; a_label = str a "label"; a_inside = J.to_bool (J.member "inside" a) })
         (list j "addresses"))
  in
  if Array.length addresses = 0 then fail "a case needs at least one address";
  let sets =
    List.map
      (fun s ->
        {
          set_id = str s "id";
          set_label = str s "label";
          set_assumptions = List.map (fun a -> assumption_of_key (J.to_string a)) (list s "assumptions");
          set_notes = str_default s "notes" "";
        })
      (list j "assumption_sets")
  in
  if sets = [] then fail "a case needs at least one assumption set";
  let primary = str_default j "primary_assumption_set" (List.hd sets).set_id in
  let family =
    match J.member "family" j with
    | `Null -> List.map (fun s -> s.set_id) sets
    | `List l -> List.map J.to_string l
    | _ -> fail "family must be a list of set ids"
  in
  let c =
    {
      case_id = str j "case_id";
      title = str j "title";
      summary = str_default j "summary" "";
      months;
      addresses;
      records = List.map (record_of_json months) (list j "records");
      sets;
      primary;
      family;
      questions = List.map (question_spec_of_json months) (list j "questions");
      updates =
        List.map
          (fun u ->
            {
              u_id = str u "id";
              u_label = str u "label";
              u_record = record_of_json months (J.member "record" u);
              u_question = str u "question";
              u_expect = expectation_of_json (J.member "expect" u);
              u_expect_ruled_out_all =
                (match J.member "expect_all_contrary_ruled_out" u with `Bool b -> Some b | _ -> None);
            })
          (list j "updates");
      withholdings =
        List.map
          (fun w ->
            {
              w_id = str w "id";
              w_label = str w "label";
              w_question = str w "question";
              w_withheld =
                List.map (function `String s -> s | _ -> fail "withheld record ids must be strings") (list w "withheld");
              w_expect = expectation_of_json (J.member "expect" w);
            })
          (list j "withholdings");
    }
  in
  (* Validate references now, so that later stages cannot fail on them. *)
  ignore (primary_set c);
  List.iter (fun id -> ignore (find_set c id)) c.family;
  List.iter (fun r -> ignore (addr_index c r.rec_addr)) c.records;
  List.iter (fun u -> ignore (addr_index c u.u_record.rec_addr)) c.updates;
  List.iter
    (fun u ->
      if not (List.exists (fun q -> q.q_id = u.u_question) c.questions) then
        fail "update %S refers to unknown question %S" u.u_id u.u_question)
    c.updates;
  (* A withholding names its question and withholds at least one of the
     case's own records; an update's added record cannot be withheld,
     because it is not among the records the question was put to. *)
  List.iter
    (fun w ->
      if not (List.exists (fun q -> q.q_id = w.w_question) c.questions) then
        fail "withholding %S refers to unknown question %S" w.w_id w.w_question;
      if w.w_withheld = [] then fail "withholding %S withholds no record" w.w_id;
      List.iter
        (fun id ->
          if not (List.exists (fun r -> r.rec_id = id) c.records) then
            fail "withholding %S withholds %S, which is not one of the case's records" w.w_id id)
        w.w_withheld;
      check_unique ("withheld record of " ^ w.w_id) w.w_withheld)
    c.withholdings;
  let step_ids =
    List.map (fun q -> q.q_id) c.questions @ List.map (fun u -> u.u_id) c.updates
    @ List.map (fun w -> w.w_id) c.withholdings
  in
  check_unique "address id" (Array.to_list (Array.map (fun a -> a.a_id) c.addresses));
  check_unique "record id" (List.map (fun r -> r.rec_id) (c.records @ List.map (fun u -> u.u_record) c.updates));
  check_unique "assumption set id" (List.map (fun s -> s.set_id) c.sets);
  check_unique "step id" step_ids;
  check_unique "claim id" (List.concat_map (fun id -> List.map (fun s -> claim_id id s.set_id) c.sets) step_ids);
  c

let load_case path = case_of_json (Yojson.Safe.from_file path)

(* ------------------------------------------------------------------ *)
(* Answers and histories as JSON                                       *)

let answer_key c (a : answer) =
  match a with
  | AAddr i -> addr_id c i
  | ABool true -> "yes"
  | ABool false -> "no"
  | ANone -> "none"

let answer_to_json c (a : answer) : Yojson.Safe.t =
  match a with
  | AAddr i -> `Assoc [ ("address", `String (addr_id c i)) ]
  | ABool b -> `Assoc [ ("bool", `Bool b) ]
  | ANone -> `Assoc [ ("none", `Bool true) ]

let answer_of_json c (j : Yojson.Safe.t) : answer =
  match j with
  | `Assoc [ ("address", `String s) ] -> AAddr (addr_index c s)
  | `Assoc [ ("bool", `Bool b) ] -> ABool b
  | `Assoc [ ("none", `Bool true) ] -> ANone
  | _ -> fail "malformed answer"

let history_to_json c (h : history) : Yojson.Safe.t =
  `Assoc
    [
      ("original_application", `String (addr_id c h.prior));
      ("residence", `List [ `String (addr_id c h.res0); `String (addr_id c h.res1); `String (addr_id c h.res2) ]);
      ("renewal_fresh", `List [ `Bool h.fresh0; `Bool h.fresh1; `Bool h.fresh2 ]);
      ("visits_reliable", `Bool h.visits_reliable);
    ]

let history_of_json c (j : Yojson.Safe.t) : history =
  let keys = match j with `Assoc l -> List.map fst l | _ -> fail "history must be an object" in
  let expected = [ "original_application"; "residence"; "renewal_fresh"; "visits_reliable" ] in
  if List.sort compare keys <> List.sort compare expected then fail "history has unexpected fields";
  let res = List.map (fun x -> addr_index c (J.to_string x)) (list j "residence") in
  let fr = List.map J.to_bool (list j "renewal_fresh") in
  match (res, fr) with
  | [ r0; r1; r2 ], [ f0; f1; f2 ] ->
      {
        prior = addr_index c (str j "original_application");
        res0 = r0;
        res1 = r1;
        res2 = r2;
        fresh0 = f0;
        fresh1 = f1;
        fresh2 = f2;
        visits_reliable = J.to_bool (J.member "visits_reliable" j);
      }
  | _ -> fail "history must give three residences and three renewal flags"

(* ------------------------------------------------------------------ *)
(* Plain-language text                                                 *)

let assumption_text = function
  | RenewalsCurrent -> "Every renewal form lists the applicant's residence in the month it was filed."
  | VisitsFindResidence -> "A home visit finds the applicant at the address where the applicant lives that month."
  | AtMostOneMove -> "The applicant's residence changes at most once in the window."
  | NoMove -> "The applicant's residence does not change in the window."
  | MovedInWindow -> "The applicant's residence changes at least once in the window."
  | PriorMatchesFirst -> "The original application lists the residence of the first month in the window."

let rule_text = function
  | Register -> "A register entry lists the applicant's residence in the month of the entry."
  | Renewal ->
      "A renewal form lists the applicant's residence in its month if it was filled in fresh. \
       If it was prefilled, it lists the address on the original application."
  | HomeVisit ->
      "When home visits are reliable, a visit finds the applicant at the residence for its month. \
       When they are not, the visit says nothing about residence."

let agency_rule_text =
  "Rule R selects the address on the most recent register entry or renewal form. Home visits are not consulted."

type qkind = Record_fact | Rule_application | World_fact

let question_kind = function
  | QNewestListed | QLatestOfKind _ -> Record_fact
  | QRuleSelects -> Rule_application
  | QResidence _ | QOutside _ | QMoved -> World_fact

let qkind_label = function
  | Record_fact -> "record fact"
  | Rule_application -> "rule application"
  | World_fact -> "fact about the world"

let question_gloss c = function
  | QNewestListed -> "What address does the newest record list?"
  | QLatestOfKind k ->
      Printf.sprintf "What address does the most recent %s list?" (String.lowercase_ascii (kind_label k))
  | QRuleSelects -> "Which address does the agency's rule R select?"
  | QResidence m -> Printf.sprintf "Where did the applicant live in %s?" (month_name c m)
  | QOutside m -> Printf.sprintf "Did the applicant live outside the area in %s?" (month_name c m)
  | QMoved ->
      Printf.sprintf "Did the applicant's residence change between %s and %s?" c.months.(0) c.months.(2)

let address_text c i =
  let a = addr c i in
  Printf.sprintf "%s, %s" a.a_label (if a.a_inside then "inside the area" else "outside the area")

let answer_text c (a : answer) =
  match a with
  | AAddr i -> address_text c i
  | ABool true -> "Yes"
  | ABool false -> "No"
  | ANone -> "No such record"

let record_title c (r : record_spec) =
  Printf.sprintf "%s, %s" (kind_label r.rec_kind) c.months.(r.rec_month)
