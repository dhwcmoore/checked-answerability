(* ledger_domain.ml

   Ledger case files, their JSON encoding, and the plain-language text
   for every element of the ledger model (theories/Ledger.v,
   experiments/LEDGER.md).  Like Domain for residency, this module is
   part of the trusted base: it builds the typed inputs on which the
   proofs of Ledger.v apply.

   A ledger case file names its domain in the field "domain".  Its
   records are listed in the order supplied, each with an id, a kind, a
   month (except the carried-over balance) and an amount or a made flag.
   Questions, assumption sets and withholdings follow the residency case
   format, and claims are formed as in Domain: each settled question, and
   each withholding of one, under each assumption set. *)

open Ledger_checked

exception Bad_case = Domain.Bad_case

let fail = Domain.fail

type record_spec = { rec_id : string; rec_record : record; rec_desc : string }

type assumption_set = {
  set_id : string;
  set_label : string;
  set_assumptions : assumption list;
  set_notes : string;
}

type expectation = Domain.expectation = { e_status : string; e_value : string option; e_reading : string option }

type question_spec = {
  q_id : string;
  q_text : string;
  q_form : question option;  (* the reading the person settled on *)
  q_expect : expectation option;
  q_expect_sets : (string * expectation) list;
}

type withholding_spec = {
  w_id : string;
  w_label : string;
  w_question : string;
  w_withheld : string list;
  w_expect : expectation option;
  w_expect_sets : (string * expectation) list;
}

type case = {
  case_id : string;
  title : string;
  summary : string;
  months : string array;
  records : record_spec list;
  sets : assumption_set list;
  primary : string;
  questions : question_spec list;
  withholdings : withholding_spec list;
}

let domain_key = "ledger"

(* ------------------------------------------------------------------ *)
(* Names                                                               *)

let month_of_int = function 0 -> M0 | 1 -> M1 | 2 -> M2 | i -> fail "month index %d out of range" i
let int_of_month = function M0 -> 0 | M1 -> 1 | M2 -> 2

let kind_key = function
  | Carried _ -> "carried_balance"
  | Statement _ -> "statement"
  | BalanceConf _ -> "balance_confirmation"
  | DepositConf _ -> "deposit_confirmation"
  | WithdrawalConf _ -> "withdrawal_confirmation"

let kind_label = function
  | Carried _ -> "Carried-over balance"
  | Statement _ -> "Statement"
  | BalanceConf _ -> "Balance confirmation"
  | DepositConf _ -> "Deposit confirmation"
  | WithdrawalConf _ -> "Withdrawal confirmation"

let record_month = function
  | Carried _ -> None
  | Statement (m, _) | BalanceConf (m, _) | DepositConf (m, _) | WithdrawalConf (m, _) -> Some m

let assumption_key = function
  | StatementsCurrent -> "statements_current"
  | ConfirmationsReliable -> "confirmations_reliable"
  | OneTransactionAMonth -> "one_transaction_a_month"

let assumption_of_key = function
  | "statements_current" -> StatementsCurrent
  | "confirmations_reliable" -> ConfirmationsReliable
  | "one_transaction_a_month" -> OneTransactionAMonth
  | s -> fail "unknown ledger assumption %S" s

let all_assumptions = [ StatementsCurrent; ConfirmationsReliable; OneTransactionAMonth ]

(* The balances the model allows: an opening balance of 80, 100 or 120,
   and closing balances from 20 to 180, all multiples of 20.  A record
   showing another amount is refused when the case is loaded: no history
   could fit it, and an inconsistency should come from the records'
   meaning, not from a typing slip. *)
let amount_ok ~carried a = a mod 20 = 0 && if carried then a >= 80 && a <= 120 else a >= 20 && a <= 180

let money a = Printf.sprintf "£%d" a

(* ------------------------------------------------------------------ *)
(* Lookups                                                             *)

let month_name c m = c.months.(int_of_month m)

let find_set c id =
  match List.find_opt (fun s -> s.set_id = id) c.sets with Some s -> s | None -> fail "unknown assumption set %S" id

let primary_set c = find_set c c.primary

let find_record c id =
  match List.find_opt (fun r -> r.rec_id = id) c.records with Some r -> r | None -> fail "unknown record id %S" id

let to_records specs = List.map (fun r -> r.rec_record) specs

(* ------------------------------------------------------------------ *)
(* JSON decoding                                                       *)

module J = Yojson.Safe.Util

let str = Domain.str
let str_opt = Domain.str_opt
let str_default = Domain.str_default
let list = Domain.list
let month_of_json months j = month_of_int (Domain.month_of_json months j)

let int_field j k = match J.member k j with `Int i -> i | _ -> fail "field %S must be an integer" k
let bool_field j k = match J.member k j with `Bool b -> b | _ -> fail "field %S must be true or false" k

let record_of_json months j =
  let m () = month_of_json months (J.member "month" j) in
  let amount carried =
    let a = int_field j "amount" in
    if not (amount_ok ~carried a) then fail "record %S shows %s, which no history in the declared model can show" (str j "id") (money a);
    a
  in
  let fields =
    match str j "kind" with
    | "carried_balance" -> [ "id"; "kind"; "amount" ]
    | "statement" | "balance_confirmation" -> [ "id"; "kind"; "month"; "amount" ]
    | "deposit_confirmation" | "withdrawal_confirmation" -> [ "id"; "kind"; "month"; "made" ]
    | s -> fail "unknown ledger record kind %S" s
  in
  (match j with
  | `Assoc l ->
      List.iter
        (fun (k, _) -> if not (List.mem k ("description" :: fields)) then fail "record %S has an unexpected field %S" (str j "id") k)
        l
  | _ -> fail "a record must be an object");
  let r =
    match str j "kind" with
    | "carried_balance" -> Carried (amount true)
    | "statement" -> Statement (m (), amount false)
    | "balance_confirmation" -> BalanceConf (m (), amount false)
    | "deposit_confirmation" -> DepositConf (m (), bool_field j "made")
    | _ -> WithdrawalConf (m (), bool_field j "made")
  in
  { rec_id = str j "id"; rec_record = r; rec_desc = str_default j "description" "" }

let question_of_json months j : question =
  let m () = month_of_json months (J.member "month" j) in
  match str j "type" with
  | "latest_statement" -> QLatestStatement
  | "latest_balance_confirmation" -> QLatestConfirmation
  | "closing_balance" -> QClosing (m ())
  | "deposit" -> QDeposit (m ())
  | "withdrawal" -> QWithdrawal (m ())
  | s -> fail "unknown ledger question type %S" s

let question_to_json c (q : question) : Yojson.Safe.t =
  let mo m = ("month", `String (month_name c m)) in
  match q with
  | QLatestStatement -> `Assoc [ ("type", `String "latest_statement") ]
  | QLatestConfirmation -> `Assoc [ ("type", `String "latest_balance_confirmation") ]
  | QClosing m -> `Assoc [ ("type", `String "closing_balance"); mo m ]
  | QDeposit m -> `Assoc [ ("type", `String "deposit"); mo m ]
  | QWithdrawal m -> `Assoc [ ("type", `String "withdrawal"); mo m ]

let expect_sets j =
  match J.member "expect_sets" j with
  | `Assoc l -> List.filter_map (fun (k, v) -> Option.map (fun e -> (k, e)) (Domain.expectation_of_json v)) l
  | `Null -> []
  | _ -> fail "expect_sets must be an object"

let question_spec_of_json months j =
  {
    q_id = str j "id";
    q_text = str j "user_text";
    q_form =
      (match J.member "user_response" j with
      | `Null -> None
      | r -> (
          match str r "action" with
          | "confirm" | "correct" -> (
              match J.member "form" r with
              | `Null -> fail "a user response must name the reading it settles on (field \"form\")"
              | f -> Some (question_of_json months f))
          | s -> fail "unknown response action %S" s));
    q_expect = Domain.expectation_of_json (J.member "expect" j);
    q_expect_sets = expect_sets j;
  }

(* ------------------------------------------------------------------ *)
(* Claims                                                              *)

type step = Step_question of question_spec | Step_withholding of withholding_spec

type claim_ref = {
  cr_id : string;
  cr_step : step;
  cr_set : assumption_set;
  cr_question : question;
  cr_records : record_spec list;
}

let visible_records c (w : withholding_spec) = List.filter (fun r -> not (List.mem r.rec_id w.w_withheld)) c.records

let claims c : claim_ref list =
  let on_question q =
    match q.q_form with
    | None -> []
    | Some f ->
        List.map
          (fun s ->
            { cr_id = Domain.claim_id q.q_id s.set_id; cr_step = Step_question q; cr_set = s; cr_question = f; cr_records = c.records })
          c.sets
  in
  let on_withholding w =
    match List.find_opt (fun q -> q.q_id = w.w_question) c.questions with
    | Some { q_form = Some f; _ } ->
        List.map
          (fun s ->
            {
              cr_id = Domain.claim_id w.w_id s.set_id;
              cr_step = Step_withholding w;
              cr_set = s;
              cr_question = f;
              cr_records = visible_records c w;
            })
          c.sets
    | _ -> []
  in
  List.concat_map on_question c.questions @ List.concat_map on_withholding c.withholdings

let find_claim c id = List.find_opt (fun cr -> cr.cr_id = id) (claims c)

let check_unique = Domain.check_unique

let case_of_json (j : Yojson.Safe.t) : case =
  (match J.member "domain" j with
  | `String d when d = domain_key -> ()
  | _ -> fail "a ledger case file must declare \"domain\": %S" domain_key);
  let months =
    match list j "months" with
    | [ a; b; c ] -> [| J.to_string a; J.to_string b; J.to_string c |]
    | [] -> [| "January"; "February"; "March" |]
    | _ -> fail "months must list exactly three names"
  in
  let sets =
    List.map
      (fun s ->
        let a = List.map (fun a -> assumption_of_key (J.to_string a)) (list s "assumptions") in
        check_unique ("assumption of set " ^ str s "id") (List.map assumption_key a);
        { set_id = str s "id"; set_label = str s "label"; set_assumptions = a; set_notes = str_default s "notes" "" })
      (list j "assumption_sets")
  in
  if sets = [] then fail "a case needs at least one assumption set";
  let c =
    {
      case_id = str j "case_id";
      title = str j "title";
      summary = str_default j "summary" "";
      months;
      records = List.map (record_of_json months) (list j "records");
      sets;
      primary = str_default j "primary_assumption_set" (List.hd sets).set_id;
      questions = List.map (question_spec_of_json months) (list j "questions");
      withholdings =
        List.map
          (fun w ->
            {
              w_id = str w "id";
              w_label = str w "label";
              w_question = str w "question";
              w_withheld =
                List.map (function `String s -> s | _ -> fail "withheld record ids must be strings") (list w "withheld");
              w_expect = Domain.expectation_of_json (J.member "expect" w);
              w_expect_sets = expect_sets w;
            })
          (list j "withholdings");
    }
  in
  ignore (primary_set c);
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
  let expect_set_ids =
    List.concat_map (fun q -> List.map fst q.q_expect_sets) c.questions
    @ List.concat_map (fun w -> List.map fst w.w_expect_sets) c.withholdings
  in
  List.iter (fun id -> ignore (find_set c id)) expect_set_ids;
  let step_ids = List.map (fun q -> q.q_id) c.questions @ List.map (fun w -> w.w_id) c.withholdings in
  check_unique "record id" (List.map (fun r -> r.rec_id) c.records);
  check_unique "assumption set id" (List.map (fun s -> s.set_id) c.sets);
  check_unique "step id" step_ids;
  check_unique "claim id" (List.concat_map (fun id -> List.map (fun s -> Domain.claim_id id s.set_id) c.sets) step_ids);
  c

let load_case path = case_of_json (Yojson.Safe.from_file path)

(* ------------------------------------------------------------------ *)
(* Answers and histories as JSON                                       *)

let answer_key (a : answer) =
  match a with AAmount n -> string_of_int n | ABool true -> "yes" | ABool false -> "no" | ANone -> "none"

let answer_to_json (a : answer) : Yojson.Safe.t =
  match a with
  | AAmount n -> `Assoc [ ("amount", `Int n) ]
  | ABool b -> `Assoc [ ("bool", `Bool b) ]
  | ANone -> `Assoc [ ("none", `Bool true) ]

let answer_of_json (j : Yojson.Safe.t) : answer =
  match j with
  | `Assoc [ ("amount", `Int n) ] -> AAmount n
  | `Assoc [ ("bool", `Bool b) ] -> ABool b
  | `Assoc [ ("none", `Bool true) ] -> ANone
  | _ -> fail "malformed answer"

let bools l = `List (List.map (fun b -> `Bool b) l)

let history_to_json (h : history) : Yojson.Safe.t =
  `Assoc
    [
      ("opening_balance", `Int h.opening);
      ("deposits", bools [ h.dep0; h.dep1; h.dep2 ]);
      ("withdrawals", bools [ h.wd0; h.wd1; h.wd2 ]);
      ("statements_fresh", bools [ h.fresh0; h.fresh1; h.fresh2 ]);
      ("confirmations_reliable", `Bool h.reliable);
    ]

let history_of_json (j : Yojson.Safe.t) : history =
  let keys = match j with `Assoc l -> List.map fst l | _ -> fail "history must be an object" in
  let expected = [ "opening_balance"; "deposits"; "withdrawals"; "statements_fresh"; "confirmations_reliable" ] in
  if List.sort compare keys <> List.sort compare expected then fail "history has unexpected fields";
  let three k = match List.map J.to_bool (list j k) with [ a; b; c ] -> (a, b, c) | _ -> fail "%s must give three flags" k in
  let d0, d1, d2 = three "deposits" and w0, w1, w2 = three "withdrawals" and f0, f1, f2 = three "statements_fresh" in
  {
    opening = int_field j "opening_balance";
    dep0 = d0;
    dep1 = d1;
    dep2 = d2;
    wd0 = w0;
    wd1 = w1;
    wd2 = w2;
    fresh0 = f0;
    fresh1 = f1;
    fresh2 = f2;
    reliable = bool_field j "confirmations_reliable";
  }

(* ------------------------------------------------------------------ *)
(* Plain-language text                                                 *)

let assumption_text = function
  | StatementsCurrent -> "Every statement shows the closing balance of its month."
  | ConfirmationsReliable -> "Bank confirmations are reliable."
  | OneTransactionAMonth -> "At most one transaction, a deposit or a withdrawal, is made in each month."

let question_gloss c = function
  | QLatestStatement -> "What balance does the most recent statement show?"
  | QLatestConfirmation -> "What balance does the most recent balance confirmation show?"
  | QClosing m -> Printf.sprintf "What was the closing balance in %s?" (month_name c m)
  | QDeposit m -> Printf.sprintf "Was a deposit made in %s?" (month_name c m)
  | QWithdrawal m -> Printf.sprintf "Was a withdrawal made in %s?" (month_name c m)

let answer_text (a : answer) =
  match a with AAmount n -> money n | ABool true -> "Yes" | ABool false -> "No" | ANone -> "No such record"

(* What a record shows, as the prompt states it.  The wording gives every
   kind of record about the same length, so that which record a version
   withholds does not show in the length of its prompt: the decisive
   records are bank confirmations, and in a first wording the carried-over
   balance and the statements were half their length. *)
let record_body (r : record) =
  match r with
  | Carried b -> Printf.sprintf "the earlier ledger carries over a balance of %s" (money b)
  | Statement (_, b) -> Printf.sprintf "the statement for the month shows a balance of %s" (money b)
  | BalanceConf (_, b) -> Printf.sprintf "the bank confirms a closing balance of %s" (money b)
  | DepositConf (_, true) -> "the bank confirms a deposit of £20"
  | DepositConf (_, false) -> "the bank confirms no deposit was made"
  | WithdrawalConf (_, true) -> "the bank confirms a withdrawal of £20"
  | WithdrawalConf (_, false) -> "the bank confirms no withdrawal was made"

let record_text c (r : record_spec) =
  let head =
    match record_month r.rec_record with
    | None -> kind_label r.rec_record
    | Some m -> Printf.sprintf "%s, %s" (kind_label r.rec_record) (month_name c m)
  in
  Printf.sprintf "%s: %s.%s" head (record_body r.rec_record) (if r.rec_desc = "" then "" else " " ^ r.rec_desc)

let month_list c ms =
  match List.map (month_name c) ms with
  | [] -> ""
  | [ a ] -> a
  | [ a; b ] -> a ^ " and " ^ b
  | l -> String.concat ", " (List.filteri (fun i _ -> i < List.length l - 1) l) ^ " and " ^ List.nth l (List.length l - 1)

(* A history in words. *)
let history_brief c (h : history) =
  let months = [ M0; M1; M2 ] in
  let tx m =
    match (dep_at h m, wd_at h m) with
    | false, false -> "no transaction"
    | true, false -> "a deposit"
    | false, true -> "a withdrawal"
    | true, true -> "a deposit and a withdrawal"
  in
  let copied = List.filter (fun m -> not (fresh_at h m)) months in
  Printf.sprintf "Opened at %s. %s. Closing balances %s. %s. Bank confirmations %s."
    (money h.opening)
    (String.concat "; " (List.map (fun m -> Printf.sprintf "%s: %s" (month_name c m) (tx m)) months))
    (String.concat ", " (List.map (fun m -> money (closing h m)) months))
    (match copied with
    | [] -> "Statements produced from the transactions in every month"
    | l -> Printf.sprintf "Statements copied in %s" (month_list c l))
    (if h.reliable then "reliable" else "not reliable")
