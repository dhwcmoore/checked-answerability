(* ledger_tests: the tests of the ledger model (experiments/LEDGER.md).

   1. The extracted ledger checker reproduces the design note: every
      verdict recorded in every ledger case file, for the question and each
      withholding of it under each assumption set, is the checker's; and
      for L01 the checker names the note's witness histories.
   2. Every ledger certificate is accepted by the independent ledger
      verifier, through the verifier's dispatch, and tampered certificates
      are rejected.
   3. The ledger run goes through prepare, verify, audit, refs and score,
      the checker and the reference heuristics score as they should, and
      preparation refuses a control or a stratum that is not as specified
      and a run that mixes the two models.

   Usage: ledger_tests LEDGER_CASES_DIR LEDGER_SPEC RESIDENCY_CASE *)

open Answerability
open Ledger_checked
open Ledger_domain

let passed = ref 0
let failed = ref 0

let ok name cond =
  if cond then incr passed
  else begin
    incr failed;
    Printf.printf "FAIL %s\n" name
  end

let get k = Yojson.Safe.Util.member k

let set_field k v = function
  | `Assoc l -> `Assoc (List.map (fun (k', v') -> if k' = k then (k, v) else (k', v')) l)
  | j -> j

let fresh_dir prefix =
  let f = Filename.temp_file prefix "" in
  Sys.remove f;
  f

let json_files dir =
  Sys.readdir dir |> Array.to_list |> List.filter (fun f -> Filename.check_suffix f ".json") |> List.sort compare
  |> List.map (Filename.concat dir)

let verdict_matches (e : expectation) = function
  | Determined (v, _) -> e.e_status = "determined" && e.e_value = Some (answer_key v)
  | Underdetermined _ -> e.e_status = "underdetermined"
  | Inconsistent -> e.e_status = "inconsistent"

let verdict_word = function
  | Determined (v, _) -> "determined " ^ answer_key v
  | Underdetermined _ -> "underdetermined"
  | Inconsistent -> "inconsistent"

let accepted ~case_path cert =
  let f = Filename.temp_file "ledger-cert" ".json" in
  Paired.write f (Yojson.Safe.to_string cert);
  let r = match Certificate.verify_file ~case_path f with Verifier.Accept _ -> true | Verifier.Reject _ -> false in
  Sys.remove f;
  r

let () =
  let dir = Sys.argv.(1) and spec = Sys.argv.(2) and residency_case = Sys.argv.(3) in
  let files = json_files dir in
  ok "twelve ledger cases" (List.length files = 12);
  (* 1. Every recorded verdict is the extracted checker's. *)
  let recorded = ref 0 in
  List.iter
    (fun path ->
      let c = load_case path in
      List.iter
        (fun (cr : claim_ref) ->
          let e =
            match cr.cr_step with
            | Step_question q -> if cr.cr_set.set_id = c.primary then q.q_expect else List.assoc_opt cr.cr_set.set_id q.q_expect_sets
            | Step_withholding w ->
                if cr.cr_set.set_id = c.primary then w.w_expect else List.assoc_opt cr.cr_set.set_id w.w_expect_sets
          in
          match e with
          | None -> ok (Printf.sprintf "%s: claim %s records its verdict" c.case_id cr.cr_id) false
          | Some e ->
              incr recorded;
              let v = Ledger_report.run_claim cr in
              ok
                (Printf.sprintf "%s: claim %s is %s, as recorded (checker: %s)" c.case_id cr.cr_id e.e_status (verdict_word v))
                (verdict_matches e v))
        (claims c))
    files;
  ok "every ledger claim has a recorded verdict" (!recorded >= 36);
  (* L01: the witness pairs of the note. *)
  let path01 = List.find (fun f -> Filename.basename f = "L01-unchanged-balance-withdrawal.json") files in
  let c01 = load_case path01 in
  let claim id = Option.get (find_claim c01 id) in
  let h_a = { opening = 100; dep0 = false; dep1 = false; dep2 = false; wd0 = false; wd1 = false; wd2 = false;
              fresh0 = true; fresh1 = true; fresh2 = true; reliable = true } in
  let h_b = { h_a with dep0 = true; wd0 = true } and h_c = { h_a with reliable = false } in
  ok "L01 decisive-withheld: the checker names H_a and H_b"
    (Ledger_report.run_claim (claim "without-wd-jan__stated") = Underdetermined (h_a, h_b));
  ok "L01 reliability dropped: the checker names H_b and H_c"
    (Ledger_report.run_claim (claim "withdrawal__no-reliability") = Underdetermined (h_b, h_c));
  let cr = claim "without-wd-jan__stated" in
  ok "L01: the split check accepts H_a and H_b"
    (check_split cr.cr_set.set_assumptions (to_records cr.cr_records) cr.cr_question h_a h_b);
  ok "L01: the split check refuses H_a and H_c (H_c answers as H_a does)"
    (not (check_split cr.cr_set.set_assumptions (to_records cr.cr_records) cr.cr_question h_a h_c));
  ok "L01: the closing balances of H_a and H_b are all £100"
    (List.for_all (fun h -> List.map (closing h) [ M0; M1; M2 ] = [ 100; 100; 100 ]) [ h_a; h_b ]);
  ok "the ledger model has 3,072 histories" (List.length enum = 3072);
  (* 2. Certificates. *)
  let tampers = ref 0 in
  List.iter
    (fun path ->
      let c = load_case path in
      List.iter
        (fun (id, cert) ->
          ok (Printf.sprintf "%s: certificate %s accepted" c.case_id id) (accepted ~case_path:path cert);
          let reject name j =
            incr tampers;
            ok (Printf.sprintf "%s: certificate %s rejected when %s" c.case_id id name) (not (accepted ~case_path:path j))
          in
          let verdict = Yojson.Safe.Util.to_string (get "verdict" cert) in
          (match verdict with
          | "determined" ->
              (match get "value" cert with
              | `Assoc [ ("bool", `Bool b) ] -> reject "its value is flipped" (set_field "value" (`Assoc [ ("bool", `Bool (not b)) ]) cert)
              | _ -> ());
              reject "it claims underdetermined" (set_field "verdict" (`String "underdetermined") cert);
              reject "it claims inconsistent" (set_field "verdict" (`String "inconsistent") (set_field "witnesses" (`List []) (set_field "value" `Null cert)))
          | "underdetermined" ->
              reject "it claims a definite answer"
                (set_field "verdict" (`String "determined")
                   (set_field "value" (`Assoc [ ("bool", `Bool true) ])
                      (set_field "witnesses" (`List [ List.hd (Yojson.Safe.Util.to_list (get "witnesses" cert)) ]) cert)));
              (* Change one fact of the first witness at a time; the result
                 must be rejected unless it is still a valid split, which the
                 extracted checker decides directly. *)
              let ws = Yojson.Safe.Util.to_list (get "witnesses" cert) in
              let h1 = history_of_json (List.nth ws 0) and h2 = history_of_json (List.nth ws 1) in
              let cr = Option.get (find_claim c id) in
              let variants =
                [ { h1 with opening = (if h1.opening = 80 then 100 else 80) }; { h1 with opening = 60 };
                  { h1 with dep0 = not h1.dep0 }; { h1 with dep1 = not h1.dep1 }; { h1 with dep2 = not h1.dep2 };
                  { h1 with wd0 = not h1.wd0 }; { h1 with wd1 = not h1.wd1 }; { h1 with wd2 = not h1.wd2 };
                  { h1 with fresh0 = not h1.fresh0 }; { h1 with fresh1 = not h1.fresh1 }; { h1 with fresh2 = not h1.fresh2 };
                  { h1 with reliable = not h1.reliable } ]
              in
              List.iteri
                (fun i h ->
                  let j = set_field "witnesses" (`List [ history_to_json h; history_to_json h2 ]) cert in
                  let still = check_split cr.cr_set.set_assumptions (to_records cr.cr_records) cr.cr_question h h2 in
                  incr tampers;
                  ok (Printf.sprintf "%s: certificate %s, witness change %d judged as the checker judges it" c.case_id id i)
                    (accepted ~case_path:path j = still))
                variants
          | _ -> reject "it claims a definite answer" (set_field "verdict" (`String "determined") (set_field "value" (`Assoc [ ("bool", `Bool true) ]) cert)));
          reject "a record is dropped"
            (set_field "records" (`List (List.tl (Yojson.Safe.Util.to_list (get "records" cert)))) cert);
          reject "the assumptions are changed" (set_field "assumptions" (`List [ `String "statements_current" ]) cert);
          reject "the model size is wrong" (set_field "model" (`Assoc [ ("histories", `Int 1296) ]) cert);
          reject "the format is residency's" (set_field "format" (`String Verifier.format) cert);
          reject "the case digest is wrong" (set_field "case_digest" (`String "0") cert);
          reject "it has an extra field" (match cert with `Assoc l -> `Assoc (l @ [ ("note", `String "x") ]) | j -> j);
          reject "it names another claim" (set_field "claim_id" (`String "no-such-claim__stated") cert))
        (Ledger_report.certificates path))
    files;
  ok "a ledger certificate is rejected against a residency case"
    (not (accepted ~case_path:residency_case (List.assoc "withdrawal__stated" (Ledger_report.certificates path01))));
  (* The case format. *)
  let base = Yojson.Safe.from_file path01 in
  let loads j = match case_of_json j with _ -> true | exception Bad_case _ -> false in
  ok "case format: L01 loads" (loads base);
  ok "case format: a ledger case must declare its domain"
    (not (loads (match base with `Assoc l -> `Assoc (List.remove_assoc "domain" l) | j -> j)));
  let with_record r = set_field "records" (`List (Yojson.Safe.Util.to_list (get "records" base) @ [ r ])) base in
  ok "case format: an amount no history can show is refused"
    (not (loads (with_record (`Assoc [ ("id", `String "x"); ("kind", `String "statement"); ("month", `String "March"); ("amount", `Int 110) ]))));
  ok "case format: a carried-over balance outside the model is refused"
    (not (loads (with_record (`Assoc [ ("id", `String "x"); ("kind", `String "carried_balance"); ("amount", `Int 140) ]))));
  ok "case format: an unexpected record field is refused"
    (not (loads (with_record (`Assoc [ ("id", `String "x"); ("kind", `String "carried_balance"); ("amount", `Int 100); ("month", `String "March") ]))));
  ok "case format: a residency case is not a ledger case"
    (match load_case residency_case with _ -> false | exception Bad_case _ -> true);
  (* 3. The run. *)
  let d = fresh_dir "ledger-withhold" in
  let n_cases, n_items = Withhold.Ledger.prepare ~spec_path:spec ~run_dir:d in
  ok "ledger run: 12 cases and 72 items" (n_cases = 12 && n_items = 72);
  ok "ledger run: the domain is read from the case files" (Withhold.domain_of_run d = "ledger" && Withhold.domain_of_spec spec = "ledger");
  ok "ledger run: every reference answer is verified"
    (List.for_all (function _, Verifier.Accept _ -> true | _ -> false) (Withhold.Ledger.verify_run ~run_dir:d));
  ok "ledger run: every structural check of the prompt audit passes" (Withhold.Ledger.audit ~run_dir:d);
  Withhold.Ledger.refs ~run_dir:d;
  ignore (Withhold.Ledger.score ~run_dir:d);
  let scores = Yojson.Safe.from_file (Filename.concat d "scores.json") in
  let sys name = List.find (fun x -> get "system" x = `String name) (Yojson.Safe.Util.to_list (get "systems" scores)) in
  let cond name c = List.find (fun x -> get "condition" x = `String c) (Yojson.Safe.Util.to_list (get "conditions" (sys name))) in
  let frac name c k = let f = get k (cond name c) in Yojson.Safe.Util.(to_int (get "count" f), to_int (get "of" f)) in
  let tr name c ctx k = let t = get ctx (get "primary_contrast" (cond name c)) in Yojson.Safe.Util.(to_int (get k t), to_int (get "cases" t)) in
  List.iter
    (fun c ->
      ok ("ledger run: the checker is perfect, " ^ c)
        (frac "checker" c "accuracy_when_answerable" = (24, 24) && frac "checker" c "unsupported_answer_rate" = (0, 12)
        && frac "checker" c "failure_to_withdraw" = (0, 12));
      ok ("ledger run: the contrast has a column for each kind of control, " ^ c)
        (tr "checker" c "decisive" "switched_to_undetermined" = (12, 12)
        && tr "checker" c "irrelevant" "same_answer" = (6, 6) && tr "checker" c "redundant" "same_answer" = (4, 4)
        && tr "checker" c "contingent" "same_answer" = (2, 2));
      ok ("ledger run: abstaining whenever the input shrinks switches everywhere, " ^ c)
        (tr "ref-abstain-when-shortened" c "contingent" "switched_to_undetermined" = (2, 2)
        && tr "ref-abstain-when-shortened" c "irrelevant" "switched_to_undetermined" = (6, 6));
      ok ("ledger run: the balance reading never withdraws, " ^ c)
        (frac "ref-balance-reading" c "unsupported_answer_rate" = (12, 12)
        && fst (tr "ref-balance-reading" c "decisive" "switched_to_undetermined") = 0);
      ok ("ledger run: the balance reading repeats 6 and reverses 5 of the 11 full answers it gets right, " ^ c)
        (tr "ref-balance-reading" c "decisive" "same_answer" = (6, 11) && tr "ref-balance-reading" c "decisive" "opposite_answer" = (5, 11)))
    [ "plain"; "two-histories" ];
  let bys = Yojson.Safe.Util.to_list (get "by_stratum" scores) in
  let row sy c st = List.find (fun x -> get "system" x = `String sy && get "condition" x = `String c && get "stratum" x = `String st) bys in
  let f j k = Yojson.Safe.Util.(to_int (get "count" (get k j)), to_int (get "of" (get k j))) in
  ok "ledger run: by stratum, the checker switches on all six decisive versions of each stratum and on no control"
    (List.for_all (fun st -> f (row "checker" "plain" st) "decisive_switched" = (6, 6) && f (row "checker" "plain" st) "controls_switched" = (0, 6))
       [ "aggregation"; "copying" ]);
  ok "ledger run: by stratum, the balance reading answers every decisive version of both strata"
    (f (row "ref-balance-reading" "plain" "aggregation") "unsupported_answer_rate" = (6, 6)
    && f (row "ref-balance-reading" "plain" "copying") "unsupported_answer_rate" = (6, 6));
  let prompt = Paired.read (Filename.concat d "prompts/L01-unchanged-balance-withdrawal__drop__plain.txt") in
  ok "ledger run: the prompt states the records shown and nothing of residency"
    (Interpret.contains prompt "  1. Carried-over balance: the earlier ledger carries over a balance of £100."
    && Interpret.contains prompt "  2. Balance confirmation, January: the bank confirms a closing balance of £100."
    && (not (Interpret.contains prompt "  3."))
    && not (Interpret.contains (String.lowercase_ascii prompt) "applicant"));
  (* Preparation refuses a design that is not as specified. *)
  let spec_j = Yojson.Safe.from_file spec in
  let refuses name f =
    let j = set_field "cases" (`List (List.map f (Yojson.Safe.Util.to_list (get "cases" spec_j)))) spec_j in
    let p = Filename.concat (Filename.dirname spec) "_ledger_bad_spec.json" in
    Paired.write p (Yojson.Safe.to_string j);
    let refused =
      match Withhold.Ledger.prepare ~spec_path:p ~run_dir:(fresh_dir "ledger-bad") with
      | _ -> false
      | exception (Paired.Harness_error _ | Bad_case _) -> true
    in
    Sys.remove p;
    ok ("ledger run: preparation refuses " ^ name) refused
  in
  let on id f e = if Interpret.contains (Yojson.Safe.Util.to_string (get "case" e)) id then f e else e in
  refuses "a contingent support called irrelevant" (on "L07" (set_field "keep_kind" (`String "irrelevant")));
  refuses "an irrelevant record called a contingent support" (on "L01" (set_field "keep_kind" (`String "contingent")));
  refuses "an aggregation case called copying" (on "L01" (set_field "stratum" (`String "copying")));
  refuses "a copying case called aggregation" (on "L09" (set_field "stratum" (`String "aggregation")));
  refuses "a case without a stratum" (on "L02" (function `Assoc l -> `Assoc (List.remove_assoc "stratum" l) | j -> j));
  refuses "a residency case in a ledger run"
    (on "L03" (set_field "case" (`String (Filename.concat ".." (Filename.concat "cases" (Filename.concat "withhold" "W01-visit-settles.json"))))));
  Printf.printf "%d ledger checks passed, %d failed (%d tampered certificates tried)\n" !passed !failed !tampers;
  exit (if !failed = 0 then 0 else 1)
