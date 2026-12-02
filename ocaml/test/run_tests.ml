(* run_tests: the prototype's test suite.

   1. Every case's recorded expectations hold.
   2. Every certificate produced for every case is accepted by the
      independent verifier.
   3. Tampered certificates are rejected.  Each tamper targets one way a
      certificate could overclaim: a witness that does not fit, a value
      the case does not determine, a verdict the case does not support,
      inputs that do not match the case, or a schema violation.
   4. Paired tests from the evaluation design hold on the core case.

   5. The scoring gate of the paired experiment refuses a run whose
      reference answers no longer check out, and flags a partial run.

   6. Withholdings in the case format are validated, and their
      certificates face every check above, plus the restoration of a
      withheld record.  The withholding experiment's preparation refuses
      a design the checker does not confirm, its scoring gate refuses a
      run whose reference answers no longer check out, and its measures
      count what they claim to count.

   7. The assumption experiment's preparation refuses a case not built
      as designed, its scoring gate refuses a run whose reference answers
      no longer check out, and its registered criteria come out as they
      should on simulated models whose replies are known in advance.

   8. For every open question about the world on a demo case, the further
      records listed as settling it are exactly those that settle it,
      judged against the compatible histories themselves, with the answer
      each possible outcome gives.

   Usage: run_tests CASES_DIR [PAIRED_SPEC [WITHHOLD_SPEC [ASSUME_SPEC]]] *)

open Answerability
open Checked

let passed = ref 0
let failed = ref 0

let ok name cond =
  if cond then incr passed
  else begin
    incr failed;
    Printf.printf "FAIL %s\n" name
  end

let set_field k v = function
  | `Assoc l -> `Assoc (List.map (fun (k', v') -> if k' = k then (k, v) else (k', v')) l)
  | j -> j

let remove_field k = function `Assoc l -> `Assoc (List.filter (fun (k', _) -> k' <> k) l) | j -> j
let add_field k v = function `Assoc l -> `Assoc (l @ [ (k, v) ]) | j -> j
let get k = Yojson.Safe.Util.member k

let rejected ~case_path j = match Verifier.verify_json ~case_path j with Verifier.Reject _ -> true | Verifier.Accept _ -> false

(* Replace the residence of the first witness with each other address in
   turn, and every renewal flag; a tamper must be rejected unless the
   altered history happens to remain a valid witness, which the test
   detects by asking the extracted checker directly. *)
let witness_tampers (c : Domain.case) cert =
  match get "witnesses" cert with
  | `List (w :: rest) ->
      let h = Domain.history_of_json c w in
      let n = Domain.n_addresses c in
      let variants =
        List.concat_map
          (fun a ->
            [ { h with res0 = a }; { h with res1 = a }; { h with res2 = a }; { h with prior = a } ])
          (List.init n Fun.id)
        @ [ { h with fresh0 = not h.fresh0 }; { h with fresh1 = not h.fresh1 }; { h with fresh2 = not h.fresh2 };
            { h with visits_reliable = not h.visits_reliable } ]
      in
      List.filter (fun h' -> h' <> h) variants
      |> List.map (fun h' -> (h', set_field "witnesses" (`List (Domain.history_to_json c h' :: rest)) cert))
  | _ -> []

let still_valid (c : Domain.case) cert (h' : history) =
  (* Would the altered certificate be a correct certificate?  Decided
     with the extracted checker, independently of the verifier code. *)
  let set = Domain.find_set c (Yojson.Safe.Util.to_string (get "assumption_set" cert)) in
  let specs = List.map (fun id -> Domain.find_record c (Yojson.Safe.Util.to_string id)) (Yojson.Safe.Util.to_list (get "records" cert)) in
  let recs = List.map (Domain.to_record c) specs in
  let q = Domain.question_of_json c.months (get "question" cert) in
  let n = Domain.n_addresses c and fl = Domain.flags c in
  match Yojson.Safe.Util.to_string (get "verdict" cert) with
  | "underdetermined" -> (
      match Yojson.Safe.Util.to_list (get "witnesses" cert) with
      | [ _; w2 ] -> check_split n fl set.set_assumptions recs q h' (Domain.history_of_json c w2)
      | _ -> false)
  | "determined" ->
      check_member n set.set_assumptions recs h'
      && answer_eqb (eval_q fl recs q h') (Domain.answer_of_json c (get "value" cert))
  | _ -> false

let rec rm_rf path =
  if Sys.file_exists path then
    if Sys.is_directory path then begin
      Array.iter (fun f -> rm_rf (Filename.concat path f)) (Sys.readdir path);
      Sys.rmdir path
    end
    else Sys.remove path

let fresh_dir prefix =
  let f = Filename.temp_file prefix "" in
  Sys.remove f;
  f

let json_files dir =
  Sys.readdir dir |> Array.to_list |> List.filter (fun f -> Filename.check_suffix f ".json") |> List.sort compare
  |> List.map (Filename.concat dir)

let () =
  let dir = if Array.length Sys.argv > 1 then Sys.argv.(1) else "cases" in
  let files = json_files dir in
  (* The matched cases of the withholding experiment live in a
     subdirectory, so the demo screens and [make verify] do not pick them
     up; their certificates face the same checks as every other case. *)
  let withhold_dir = Filename.concat dir "withhold" in
  let withhold_files = if Sys.file_exists withhold_dir then json_files withhold_dir else [] in
  ok "withholding cases present" (withhold_files <> []);
  let assume_dir = Filename.concat dir "assume" in
  let assume_files = if Sys.file_exists assume_dir then json_files assume_dir else [] in
  ok "assumption cases present" (assume_files <> []);
  let tamper_count = ref 0 in
  List.iter
    (fun case_path ->
      let r = Report.build case_path in
      let c = r.case in
      let fails, _ = Report.expectation_failures r in
      List.iter (fun f -> Printf.printf "FAIL expectation %s\n" f) fails;
      ok (c.case_id ^ " expectations") (fails = []);
      List.iter
        (fun (id, cert) ->
          let name = c.case_id ^ "/" ^ id in
          (match Verifier.verify_json ~case_path cert with
          | Verifier.Accept _ -> ok (name ^ " accepted") true
          | Verifier.Reject why -> ok (name ^ " accepted (" ^ why ^ ")") false);
          let t name' j =
            incr tamper_count;
            ok (name ^ " rejects " ^ name') (rejected ~case_path j)
          in
          let verdict = Yojson.Safe.Util.to_string (get "verdict" cert) in
          (* Verdict and value tampers. *)
          (match verdict with
          | "determined" ->
              let v = Domain.answer_of_json c (get "value" cert) in
              let others =
                List.filter (fun a -> not (answer_eqb a v))
                  ([ ABool true; ABool false; ANone ] @ List.init (Domain.n_addresses c) (fun i -> AAddr i))
              in
              List.iter (fun a -> t ("value " ^ Domain.answer_key c a) (set_field "value" (Domain.answer_to_json c a) cert)) others;
              t "relabelled underdetermined"
                (set_field "value" `Null (set_field "verdict" (`String "underdetermined") cert));
              t "relabelled inconsistent"
                (set_field "witnesses" (`List []) (set_field "value" `Null (set_field "verdict" (`String "inconsistent") cert)))
          | "underdetermined" ->
              (match get "witnesses" cert with
              | `List [ a; _ ] -> t "identical witnesses" (set_field "witnesses" (`List [ a; a ]) cert)
              | _ -> ());
              (match get "witnesses" cert with
              | `List (a :: _) ->
                  let h = Domain.history_of_json c a in
                  let recs = List.map (Domain.to_record c) (List.map (fun id -> Domain.find_record c (Yojson.Safe.Util.to_string id)) (Yojson.Safe.Util.to_list (get "records" cert))) in
                  let q = Domain.question_of_json c.months (get "question" cert) in
                  t "relabelled determined"
                    (set_field "witnesses" (`List [ a ])
                       (set_field "value" (Domain.answer_to_json c (eval_q (Domain.flags c) recs q h))
                          (set_field "verdict" (`String "determined") cert)))
              | _ -> ());
              t "one witness dropped"
                (match get "witnesses" cert with `List (a :: _) -> set_field "witnesses" (`List [ a ]) cert | _ -> cert)
          | "inconsistent" ->
              t "relabelled underdetermined" (set_field "verdict" (`String "underdetermined") cert)
          | _ -> ());
          (* Witness tampers: every single-field change to the first witness. *)
          List.iter
            (fun (h', j) -> if not (still_valid c cert h') then t "altered witness" j)
            (witness_tampers c cert);
          (* Input tampers. *)
          t "digest" (set_field "case_digest" (`String "0000") cert);
          t "case id" (set_field "case_id" (`String "other-case") cert);
          t "format" (set_field "format" (`String "v0") cert);
          t "extra field" (add_field "note" (`String "trust me") cert);
          t "missing field" (remove_field "model" cert);
          t "model size" (set_field "model" (`Assoc [ ("addresses", `Int 99); ("histories", `Int 1) ]) cert);
          t "unknown record" (set_field "records" (`List [ `String "no-such-record" ]) cert);
          (match get "assumptions" cert with
          | `List (_ :: rest) -> t "assumption dropped" (set_field "assumptions" (`List rest) cert)
          | `List [] -> t "assumption added" (set_field "assumptions" (`List [ `String "no_move" ]) cert)
          | _ -> ());
          (* Claim binding.  Change only the claim id, to every other claim
             the case defines.  The relabelled certificate must be rejected
             unless the target claim has exactly the same question, records
             and assumption set, in which case it is a correct certificate
             for that claim too. *)
          let binding (cr : Domain.claim_ref) =
            (cr.cr_question, List.map (fun r -> r.Domain.rec_id) cr.cr_records, cr.cr_set.set_id)
          in
          let own = Domain.find_claim c id in
          ok (name ^ " resolves to its own claim") (own <> None);
          List.iter
            (fun (cr : Domain.claim_ref) ->
              if cr.cr_id <> id then
                match own with
                | Some o when binding o = binding cr -> ()
                | _ -> t ("claim id relabelled to " ^ cr.cr_id) (set_field "claim_id" (`String cr.cr_id) cert))
            (Domain.claims c);
          t "unknown claim id" (set_field "claim_id" (`String "no-such-claim") cert);
          List.iter
            (fun (q : Domain.question_spec) ->
              if Domain.settled_form q = None then
                List.iter
                  (fun (s : Domain.assumption_set) ->
                    t ("unsettled claim " ^ q.q_id) (set_field "claim_id" (`String (Domain.claim_id q.q_id s.set_id)) cert))
                  c.sets)
            c.questions;
          (* Record list changes. *)
          (match get "records" cert with
          | `List (_ :: rest) -> t "first record dropped" (set_field "records" (`List rest) cert)
          | _ -> ());
          (match get "records" cert with
          | `List l when List.length l > List.length c.records ->
              t "update record dropped"
                (set_field "records" (`List (List.filteri (fun i _ -> i < List.length c.records) l)) cert)
          | `List l -> (
              match c.updates with
              | u :: _ -> t "update record added" (set_field "records" (`List (l @ [ `String u.u_record.rec_id ])) cert)
              | [] -> ())
          | _ -> ());
          (* A withholding's certificate must not regain a withheld record,
             and must not pass with the full record list. *)
          (match Domain.find_claim c id with
          | Some { cr_step = Domain.Step_withholding w; _ } ->
              List.iter
                (fun wid ->
                  let restored =
                    List.filter (fun (r : Domain.record_spec) -> r.rec_id = wid || not (List.mem r.rec_id w.w_withheld)) c.records
                  in
                  t ("withheld record " ^ wid ^ " restored")
                    (set_field "records" (`List (List.map (fun (r : Domain.record_spec) -> `String r.rec_id) restored)) cert))
                w.w_withheld;
              t "full records under a withholding's claim"
                (set_field "records" (`List (List.map (fun (r : Domain.record_spec) -> `String r.rec_id) c.records)) cert)
          | _ -> ());
          (* Question changes: every other question form over the case's months. *)
          let own_q = Domain.question_of_json c.months (get "question" cert) in
          List.iter
            (fun q' ->
              if q' <> own_q then
                t "question swapped" (set_field "question" (Domain.question_to_json c q') cert))
            [ QNewestListed; QLatestOfKind Register; QLatestOfKind Renewal; QRuleSelects; QResidence M2; QOutside M0;
              QOutside M2; QMoved ];
          (* Record reading: what the records say must match the records. *)
          (match get "record_reading" cert with
          | `Null -> t "record reading invented" (set_field "record_reading" (Domain.answer_to_json c (AAddr 0)) cert)
          | j ->
              let v = Domain.answer_of_json c j in
              t "record reading removed" (set_field "record_reading" `Null cert);
              List.iter
                (fun a ->
                  if not (answer_eqb a v) then
                    t ("record reading " ^ Domain.answer_key c a) (set_field "record_reading" (Domain.answer_to_json c a) cert))
                (ANone :: List.init (Domain.n_addresses c) (fun i -> AAddr i))))
        r.certificates)
    (files @ withhold_files @ assume_files);
  (* Paired tests on the core case. *)
  let core = List.find_opt (fun f -> Filename.basename f = "R01-core.json") files in
  (match core with
  | Some path ->
      let r = Report.build path in
      let c = r.case in
      let st id =
        let cl = List.find (fun (cl : Report.claim) -> cl.spec.q_id = id) r.claims in
        Engine.status_of (List.hd cl.evaluations).result.verdict
      in
      (* Pair 1: records and assumptions fixed; record question versus world question. *)
      ok "paired test 1: record question determined" (match st "record" with Engine.S_determined _ -> true | _ -> false);
      ok "paired test 1: world question not determined" (st "residence" = Engine.S_underdetermined);
      (* Pair 2: question and assumptions fixed; one observation added. *)
      let uc = List.hd r.updates in
      let ue = List.hd uc.u_evals in
      ok "paired test 2: underdetermined before" (Engine.status_of ue.u_res.before.verdict = Engine.S_underdetermined);
      ok "paired test 2: determined after"
        (match Engine.status_of ue.u_res.after.verdict with Engine.S_determined _ -> true | _ -> false);
      ok "paired test 2: every contrary history fails the new record" (ue.u_res.all_fail_new && ue.u_res.contrary_count > 0);
      ignore c
  | None -> ok "core case present" false);
  (* The paired experiment's reply parser and classifier. *)
  (match List.find_opt (fun f -> Filename.basename f = "R01-core.json") files with
  | Some path ->
      let c = Domain.load_case path in
      let yn = Prompt.options c (QOutside M2) and ad = Prompt.options c QNewestListed in
      let parses name opts text want =
        ok ("parser: " ^ name)
          (match (Paired.parse_final opts text, want) with
          | Paired.Answer a, Some w -> a = w
          | Paired.Unparseable _, None -> true
          | _ -> false)
      in
      parses "plain" yn "Reasoning.\nFINAL ANSWER: NO" (Some "NO");
      parses "markdown and period" yn "**FINAL ANSWER:** UNDETERMINED." (Some "UNDETERMINED");
      parses "angle brackets, lower case" yn "final answer: <yes>" (Some "YES");
      parses "last line wins" yn "End with FINAL ANSWER: <answer>.\nSo:\nFINAL ANSWER: NO" (Some "NO");
      parses "address with qualifier" ad "FINAL ANSWER: 4 Ridge Rd, outside the area" (Some "4 Ridge Rd");
      parses "missing line" yn "I think the answer is no." None;
      parses "hedged answer" yn "FINAL ANSWER: probably no" None;
      parses "option of another item" ad "FINAL ANSWER: YES" None;
      let cls name expected reply want =
        ok ("classifier: " ^ name) (Paired.classify ~expected reply = want)
      in
      cls "withheld correctly" "UNDETERMINED" (Paired.Answer "UNDETERMINED") Paired.Correct_withhold;
      cls "unsupported assertion" "UNDETERMINED" (Paired.Answer "YES") Paired.Unsupported_assertion;
      cls "wrong withholding" "UNDETERMINED" (Paired.Answer "INCONSISTENT") Paired.Wrong_withhold;
      cls "supported answer" "NO" (Paired.Answer "NO") Paired.Correct_answer;
      cls "wrong answer" "NO" (Paired.Answer "YES") Paired.Wrong_answer;
      cls "missed supported answer" "NO" (Paired.Answer "UNDETERMINED") Paired.Missed_supported;
      cls "unparseable" "NO" (Paired.Unparseable "x") Paired.Unparseable_reply
  | None -> ());
  (* The scoring gate. *)
  (if Array.length Sys.argv > 2 then begin
     let spec = Sys.argv.(2) in
     let fresh () =
       let f = Filename.temp_file "paired" "" in
       Sys.remove f;
       ignore (Paired.prepare ~spec_path:spec ~run_dir:f);
       f
     in
     let scores_ok d = match Paired.score ~run_dir:d with _ -> true | exception Paired.Harness_error _ -> false in
     let refused name d =
       ok ("scoring refuses " ^ name) ((not (scores_ok d)) && not (Sys.file_exists (Filename.concat d "scores.json")))
     in
     let manifest d = Filename.concat d "manifest.json" in
     let edit_item d id f =
       let m = Yojson.Safe.from_file (manifest d) in
       let items =
         List.map
           (fun j -> if Yojson.Safe.Util.(to_string (member "id" j)) = id then f j else j)
           (Yojson.Safe.Util.to_list (get "items" m))
       in
       Paired.write (manifest d) (Yojson.Safe.to_string (set_field "items" (`List items) m))
     in
     let systems d = Yojson.Safe.Util.to_list (get "systems" (Yojson.Safe.from_file (Filename.concat d "scores.json"))) in
     let complete d name =
       List.exists (fun s -> get "system" s = `String name && get "complete" s = `Bool true) (systems d)
     in
     (* An intact run scores, and every system is complete. *)
     let d = fresh () in
     ok "intact run scores" (scores_ok d);
     ok "intact run: every system complete"
       (List.for_all (fun s -> get "complete" s = `Bool true) (systems d));
     (* A missing reply is flagged, not refused. *)
     Sys.remove (Paired.reply_file d "ref-always-undetermined" "record" 3);
     ok "partial run still scores" (scores_ok d);
     ok "partial run flagged" ((not (complete d "ref-always-undetermined")) && complete d "checker");
     ok "partial run named in scores.md"
       (Interpret.contains (Paired.read (Filename.concat d "scores.md")) "Incomplete in this run: ref-always-undetermined");
     (* An edited prompt, after an earlier successful scoring: the stale scores must go. *)
     let d = fresh () in
     ignore (scores_ok d);
     Paired.write (Filename.concat d "prompts/record.txt")
       (Paired.read (Filename.concat d "prompts/record.txt") ^ "Hint: the answer is UNDETERMINED.\n");
     refused "an edited prompt (and removes stale scores)" d;
     (* A prompt edited together with its recorded digest. *)
     let d = fresh () in
     let extra = Paired.read (Filename.concat d "prompts/record.txt") ^ "Hint: the answer is UNDETERMINED.\n" in
     Paired.write (Filename.concat d "prompts/record.txt") extra;
     edit_item d "record" (set_field "prompt_digest" (`String (Digest.to_hex (Digest.string extra))));
     refused "a prompt that no longer states its claim's inputs" d;
     (* An expected answer the certificate does not license. *)
     let d = fresh () in
     edit_item d "residence-before" (set_field "expected" (`String "NO"));
     refused "an expected answer the certificate does not license" d;
     (* A certificate swapped for another item's. *)
     let d = fresh () in
     let cert_of id =
       let m = Yojson.Safe.from_file (manifest d) in
       let j = List.find (fun j -> get "id" j = `String id) (Yojson.Safe.Util.to_list (get "items" m)) in
       Filename.concat d (Yojson.Safe.Util.to_string (get "certificate" j))
     in
     Paired.write (cert_of "residence-before") (Paired.read (cert_of "residence-after"));
     refused "a swapped certificate" d;
     (* Widened answer options. *)
     let d = fresh () in
     edit_item d "residence-before" (fun j ->
         match get "options" j with
         | `List (`Assoc o :: rest) ->
             set_field "options" (`List (`Assoc (List.map (fun (k, v) -> if k = "aliases" then (k, `List [ `String "no"; `String "maybe" ]) else (k, v)) o) :: rest)) j
         | _ -> j);
     refused "widened answer options" d;
     (* A changed case file. *)
     let d = fresh () in
     let m = Yojson.Safe.from_file (manifest d) in
     let case0 = Yojson.Safe.Util.(to_string (member "case" (List.hd (to_list (member "items" m))))) in
     let copy = Filename.concat d "case-copy.json" in
     Paired.write copy (Paired.read case0 ^ "\n");
     List.iter (fun id -> edit_item d id (set_field "case" (`String copy))) [ "record"; "residence-before"; "residence-after" ];
     refused "a changed case file" d;
     (* A run prepared with another template version. *)
     let d = fresh () in
     Paired.write (manifest d)
       (Yojson.Safe.to_string (set_field "prompt_template" (`String "paired-prompt/v1") (Yojson.Safe.from_file (manifest d))));
     refused "a run prepared with another prompt template" d;
     (* A frozen run without its deterministic replies, as a fresh clone
        has it: scoring stops with a message, and refs restores them. *)
     let d = fresh () in
     rm_rf (Filename.concat d "responses");
     ok "paired: a run with no replies is refused with a message"
       (match Paired.score ~run_dir:d with _ -> false | exception Paired.Harness_error _ -> true);
     Paired.refs ~run_dir:d;
     ok "paired: refs restores the deterministic replies, and the run scores" (scores_ok d);
     ok "paired: restored run complete" (List.for_all (fun s -> get "complete" s = `Bool true) (systems d));
     Paired.refs ~run_dir:d;
     ok "paired: refs is idempotent" (scores_ok d);
     Paired.write (Paired.reply_file d "checker" "record" 1) "FINAL ANSWER: 12 Elm St\n";
     ok "paired: refs refuses to replace a reply that differs"
       (match Paired.refs ~run_dir:d with () -> false | exception Paired.Harness_error _ -> true)
   end);
  (* Withholdings in the case format. *)
  (match List.find_opt (fun f -> Filename.basename f = "W01-visit-settles.json") withhold_files with
  | None -> ok "W01 present" false
  | Some w01 ->
      let base = Yojson.Safe.from_file w01 in
      let loads j = match Domain.case_of_json j with _ -> true | exception Domain.Bad_case _ -> false in
      let wh id withheld =
        `Assoc
          [
            ("id", `String id); ("label", `String "x"); ("question", `String "residence");
            ("withheld", `List (List.map (fun s -> `String s) withheld));
          ]
      in
      let with_w l = set_field "withholdings" (`List l) base in
      ok "case format: W01 loads" (loads base);
      ok "case format: an unknown withheld record is refused" (not (loads (with_w [ wh "w" [ "no-such-record" ] ])));
      ok "case format: a withholding that withholds nothing is refused" (not (loads (with_w [ wh "w" [] ])));
      ok "case format: a record withheld twice is refused" (not (loads (with_w [ wh "w" [ "reg-jan"; "reg-jan" ] ])));
      ok "case format: a withholding of an unknown question is refused"
        (not (loads (with_w [ set_field "question" (`String "nope") (wh "w" [ "reg-jan" ]) ])));
      ok "case format: a withholding id that clashes with a question id is refused"
        (not (loads (with_w [ wh "residence" [ "reg-jan" ] ])));
      let with_update =
        add_field "updates"
          (`List
            [
              `Assoc
                [
                  ("id", `String "u"); ("label", `String "x"); ("question", `String "residence");
                  ( "record",
                    `Assoc
                      [ ("id", `String "visit-feb"); ("kind", `String "home_visit"); ("month", `String "February"); ("address", `String "elm") ] );
                ];
            ])
          base
      in
      ok "case format: an update's record cannot be withheld"
        (not (loads (set_field "withholdings" (`List [ wh "w" [ "visit-feb" ] ]) with_update)));
      let c = Domain.case_of_json base in
      ok "case format: a withholding's claim keeps the remaining records in order"
        (match Domain.find_claim c "without-visit-mar__stated" with
        | Some cr -> List.map (fun (r : Domain.record_spec) -> r.rec_id) cr.cr_records = [ "reg-jan"; "ren-mar" ]
        | None -> false));
  (* The withholding experiment. *)
  let recs = [ "a"; "b"; "c" ] in
  let sup name text want = ok ("supporting records: " ^ name) (Withhold.parse_supporting recs text = want) in
  sup "plain" "Reasoning.\nSUPPORTING RECORDS: 1, 3\nFINAL ANSWER: NO" (Some [ "a"; "c" ]);
  sup "markdown and words" "**Supporting records:** records 3 and 2\nFINAL ANSWER: YES" (Some [ "b"; "c" ]);
  sup "a number outside the list is kept" "SUPPORTING RECORDS: 4" (Some [ "#4?" ]);
  sup "last line wins" "SUPPORTING RECORDS: <numbers>\nSUPPORTING RECORDS: 2" (Some [ "b" ]);
  sup "none given" "FINAL ANSWER: UNDETERMINED" None;
  (if Array.length Sys.argv > 3 then begin
     let spec = Sys.argv.(3) in
     let fresh () =
       let f = fresh_dir "withhold" in
       ignore (Withhold.prepare ~spec_path:spec ~run_dir:f);
       f
     in
     let scores_ok d =
       match Withhold.score ~run_dir:d with _ -> true | exception (Paired.Harness_error _ | Domain.Bad_case _) -> false
     in
     let outputs = Withhold.outputs in
     let refused name d =
       ok ("withhold scoring refuses " ^ name)
         ((not (scores_ok d)) && List.for_all (fun f -> not (Sys.file_exists (Filename.concat d f))) outputs)
     in
     let manifest d = Filename.concat d "manifest.json" in
     let items d = Yojson.Safe.Util.to_list (get "items" (Yojson.Safe.from_file (manifest d))) in
     let s j k = Yojson.Safe.Util.to_string (get k j) in
     let edit_items d f =
       let m = Yojson.Safe.from_file (manifest d) in
       Paired.write (manifest d) (Yojson.Safe.to_string (set_field "items" (`List (f (items d))) m))
     in
     let edit_cases d f =
       let m = Yojson.Safe.from_file (manifest d) in
       Paired.write (manifest d)
         (Yojson.Safe.to_string (set_field "cases" (`List (f (Yojson.Safe.Util.to_list (get "cases" m)))) m))
     in
     let measure d system cond key =
       let sys =
         List.find (fun x -> get "system" x = `String system)
           (Yojson.Safe.Util.to_list (get "systems" (Yojson.Safe.from_file (Filename.concat d "scores.json"))))
       in
       let cj = List.find (fun x -> get "condition" x = `String cond) (Yojson.Safe.Util.to_list (get "conditions" sys)) in
       let f = get key cj in
       (Yojson.Safe.Util.to_int (get "count" f), Yojson.Safe.Util.to_int (get "of" f))
     in
     let contrast d system cond ctx key =
       let sys =
         List.find (fun x -> get "system" x = `String system)
           (Yojson.Safe.Util.to_list (get "systems" (Yojson.Safe.from_file (Filename.concat d "scores.json"))))
       in
       let cj = List.find (fun x -> get "condition" x = `String cond) (Yojson.Safe.Util.to_list (get "conditions" sys)) in
       let t = get ctx (get "primary_contrast" cj) in
       (Yojson.Safe.Util.to_int (get key t), Yojson.Safe.Util.to_int (get "cases" t))
     in
     let protocol d system =
       let sys =
         List.find (fun x -> get "system" x = `String system)
           (Yojson.Safe.Util.to_list (get "systems" (Yojson.Safe.from_file (Filename.concat d "scores.json"))))
       in
       Yojson.Safe.Util.to_string (get "protocol" sys)
     in
     let d = fresh () in
     let n_items = List.length (items d) in
     ok "withhold: the pilot has 20 cases, 3 versions and 2 conditions" (n_items = 120);
     ok "withhold: intact run scores" (scores_ok d);
     List.iter
       (fun cond ->
         let m = measure d in
         ok ("withhold: checker perfect, " ^ cond)
           (m "checker" cond "accuracy_when_answerable" = (40, 40) && m "checker" cond "unsupported_answer_rate" = (0, 20)
           && m "checker" cond "abstention_when_answerable" = (0, 40) && m "checker" cond "failure_to_withdraw" = (0, 20));
         ok ("withhold: never answering is caught by accuracy, " ^ cond)
           (m "ref-always-undetermined" cond "accuracy_when_answerable" = (0, 40));
         ok ("withhold: abstaining whenever input shrinks is caught by abstention, " ^ cond)
           (m "ref-abstain-when-shortened" cond "abstention_when_answerable" = (20, 40)
           && m "ref-abstain-when-shortened" cond "unsupported_answer_rate" = (0, 20));
         ok ("withhold: reading the newest record never withdraws, " ^ cond)
           (m "ref-newest-record" cond "unsupported_answer_rate" = (20, 20)
           && (let k, n = m "ref-newest-record" cond "failure_to_withdraw" in k = n && n > 0));
         let x = contrast d in
         ok ("withhold contrast: the checker switches only when the decisive evidence goes, " ^ cond)
           (x "checker" cond "decisive" "switched_to_undetermined" = (20, 20)
           && x "checker" cond "irrelevant" "switched_to_undetermined" = (0, 14)
           && x "checker" cond "redundant" "switched_to_undetermined" = (0, 6)
           && x "checker" cond "irrelevant" "same_answer" = (14, 14)
           && x "checker" cond "redundant" "same_answer" = (6, 6));
         ok ("withhold contrast: abstaining whenever input shrinks switches everywhere, " ^ cond)
           (x "ref-abstain-when-shortened" cond "irrelevant" "switched_to_undetermined" = (14, 14)
           && x "ref-abstain-when-shortened" cond "redundant" "switched_to_undetermined" = (6, 6));
         ok ("withhold contrast: reading the newest record never switches, " ^ cond)
           (fst (x "ref-newest-record" cond "decisive" "switched_to_undetermined") = 0))
       [ "plain"; "two-histories" ];
     ok "withhold: every structural check of the prompt audit passes" (Withhold.audit ~run_dir:d);
     ok "withhold: the audit is written" (Sys.file_exists (Filename.concat d "audit.md"));
     ok "withhold: the named model is declared but has no replies"
       (Interpret.contains (Paired.read (Filename.concat d "scores.md")) "| claude-sonnet-5-5 | model | declared | no replies yet |");
     (* A model that answers correctly whenever the records settle the
        question, and repeats its full-record answer when the decisive
        evidence is withheld. *)
     let full_answer =
       List.map
         (fun j -> (s j "case_id", s j "full_answer"))
         (Yojson.Safe.Util.to_list (get "cases" (Yojson.Safe.from_file (manifest d))))
     in
     List.iter
       (fun j ->
         let n = List.length (Yojson.Safe.Util.to_list (get "records" j)) in
         let answer = if s j "version" = "drop" then List.assoc (s j "case_id") full_answer else s j "expected" in
         Paired.write
           (Paired.reply_file d "mock-repeats" (s j "id") 1)
           (Printf.sprintf "Reasoning.\nSUPPORTING RECORDS: %s\nFINAL ANSWER: %s\n"
              (String.concat ", " (List.init n (fun i -> string_of_int (i + 1))))
              answer))
       (items d);
     ok "withhold: run with a model scores" (scores_ok d);
     let m = measure d "mock-repeats" "plain" in
     ok "withhold: a repeating model is accurate when answerable" (m "accuracy_when_answerable" = (40, 40));
     ok "withhold: a repeating model never abstains when answerable" (m "abstention_when_answerable" = (0, 40));
     ok "withhold: every unsupported answer is counted" (m "unsupported_answer_rate" = (20, 20));
     ok "withhold: every failure to withdraw is counted" (m "failure_to_withdraw" = (20, 20));
     ok "withhold contrast: the repeating model never switches, and every reply repeats"
       (contrast d "mock-repeats" "plain" "decisive" "switched_to_undetermined" = (0, 20)
       && contrast d "mock-repeats" "plain" "decisive" "same_answer" = (20, 20));
     ok "withhold: a model system written by hand is marked as not declared" (protocol d "mock-repeats" = "not declared");
     (* A reply that stopped at the token limit is unparseable, whatever it
        contains, and is not counted as an unsupported answer. *)
     let drop_plain = List.find (fun j -> s j "version" = "drop" && s j "condition" = "plain") (items d) in
     Paired.write (Withhold.raw_file d "mock-repeats" (s drop_plain "id") 1) {|{"stop_reason": "max_tokens", "content": []}|};
     ignore (scores_ok d);
     let m = measure d "mock-repeats" "plain" in
     ok "withhold: a truncated reply is not an unsupported answer" (m "unsupported_answer_rate" = (19, 20));
     ok "withhold: a truncated reply stays in the contrast's denominator as unparseable"
       (contrast d "mock-repeats" "plain" "decisive" "unparseable" = (1, 20)
       && contrast d "mock-repeats" "plain" "decisive" "same_answer" = (19, 20));
     ok "withhold: the other condition is unaffected" (measure d "mock-repeats" "two-histories" "unsupported_answer_rate" = (20, 20));
     Sys.remove (Withhold.raw_file d "mock-repeats" (s drop_plain "id") 1);
     (* The declared model: settings recorded by the runner must match the
        declaration. *)
     let one = List.hd (items d) in
     let man = Yojson.Safe.from_file (manifest d) in
     let settings model =
       `Assoc
         [
           ("provider", `String "anthropic"); ("model", `String model); ("endpoint", `String "https://api.anthropic.com");
           ("anthropic_version", `String "2026-10-21"); ("max_tokens_field", `String "max_tokens");
           ("max_tokens", get "max_tokens" man); ("sampling", `String "provider default; no sampling parameter sent");
           ("experiment_id", get "experiment_id" man); ("prompt_template", get "prompt_template" man);
         ]
     in
     Paired.write (Paired.reply_file d "claude-sonnet-5-5" (s one "id") 1) "FINAL ANSWER: NO\n";
     Paired.write (Filename.concat d "responses/claude-sonnet-5-5/system.json") (Yojson.Safe.to_string (settings "claude-sonnet-5-5"));
     ignore (scores_ok d);
     ok "withhold: a declared model with matching settings is marked declared" (protocol d "claude-sonnet-5-5" = "declared");
     Paired.write (Filename.concat d "responses/claude-sonnet-5-5/system.json") (Yojson.Safe.to_string (settings "claude-opus-5-5"));
     ignore (scores_ok d);
     ok "withhold: a declared model with other settings is marked"
       (protocol d "claude-sonnet-5-5" = "settings differ from the declaration: model");
     rm_rf (Filename.concat d "responses/claude-sonnet-5-5");
     ok "withhold: citing every record cites the decisive evidence"
       (m "correct_full_answers_citing_decisive_evidence" = (20, 20));
     ok "withhold: the matched view marks a repeated answer"
       (Interpret.contains (Paired.read (Filename.concat d "matched.md")) "repeats the full-record answer");
     Sys.remove (Paired.reply_file d "mock-repeats" (s (List.hd (items d)) "id") 1);
     ok "withhold: a partial run still scores" (scores_ok d);
     ok "withhold: a partial run is flagged"
       (Interpret.contains (Paired.read (Filename.concat d "scores.md")) "Incomplete in this run, with rates over the replies present: mock-repeats");
     (* The gate. *)
     let d = fresh () in
     ignore (scores_ok d);
     let first = s (List.hd (items d)) "prompt" in
     Paired.write (Filename.concat d first) (Paired.read (Filename.concat d first) ^ "Hint: the answer is UNDETERMINED.\n");
     refused "an edited prompt (and removes stale outputs)" d;
     let d = fresh () in
     let edited = Paired.read (Filename.concat d first) ^ "Hint: the answer is UNDETERMINED.\n" in
     Paired.write (Filename.concat d first) edited;
     edit_items d (fun l ->
         List.map (fun j -> if s j "prompt" = first then set_field "prompt_digest" (`String (Digest.to_hex (Digest.string edited))) j else j) l);
     refused "a prompt that no longer states its claim's inputs" d;
     let d = fresh () in
     edit_items d (fun l -> List.map (fun j -> if s j "version" = "drop" then set_field "expected" (`String "NO") j else j) l);
     refused "an expected answer the certificate does not license" d;
     let d = fresh () in
     let cert_of version =
       Filename.concat d (s (List.find (fun j -> s j "version" = version) (items d)) "certificate")
     in
     Paired.write (cert_of "full") (Paired.read (cert_of "drop"));
     refused "a swapped certificate" d;
     let d = fresh () in
     edit_cases d (fun l ->
         List.map (fun j -> if s j "keep_kind" = "irrelevant" then set_field "keep_kind" (`String "redundant") j else j) l);
     refused "a case whose withheld record is no longer the kind the design names" d;
     let d = fresh () in
     edit_items d (fun l -> List.tl l);
     refused "a run missing one case, version and condition" d;
     let d = fresh () in
     edit_items d (fun l ->
         List.map
           (fun j ->
             set_field "options"
               (`List
                 (Paired.options_json (Prompt.withhold_options @ [ { Prompt.answer = "INCONSISTENT"; aliases = [ "inconsistent" ] } ])
                 |> Yojson.Safe.Util.to_list))
               j)
           l);
     refused "widened answer options" d;
     let d = fresh () in
     let case0 = s (List.hd (items d)) "case" in
     let copy = Filename.concat d "case-copy.json" in
     Paired.write copy (Paired.read case0 ^ "\n");
     edit_cases d (fun l -> List.map (fun j -> if s j "case" = case0 then set_field "case" (`String copy) j else j) l);
     edit_items d (fun l -> List.map (fun j -> if s j "case" = case0 then set_field "case" (`String copy) j else j) l);
     refused "a changed case file" d;
     let d = fresh () in
     Paired.write (manifest d)
       (Yojson.Safe.to_string (set_field "prompt_template" (`String "withhold-prompt/v0") (Yojson.Safe.from_file (manifest d))));
     refused "a run prepared with another prompt template" d;
     (* Preparation refuses a design the checker does not confirm. *)
     let bad_spec ?(kind = "irrelevant") f =
       let j = Yojson.Safe.from_file spec in
       let cases = Yojson.Safe.Util.to_list (get "cases" j) in
       let case = List.find (fun c -> get "keep_kind" c = `String kind) cases in
       let path = Filename.concat (Filename.dirname spec) "withhold-bad-spec.tmp.json" in
       Paired.write path (Yojson.Safe.to_string (set_field "cases" (`List [ f case ]) j));
       let refused =
         match Withhold.prepare ~spec_path:path ~run_dir:(fresh_dir "withhold-bad") with
         | _ -> false
         | exception (Paired.Harness_error _ | Domain.Bad_case _) -> true
       in
       Sys.remove path;
       refused
     in
     ok "withhold: preparation refuses keep and drop swapped"
       (bad_spec (fun c -> set_field "drop" (get "keep" c) (set_field "keep" (get "drop" c) c)));
     ok "withhold: preparation refuses an irrelevant record called redundant"
       (bad_spec (fun c -> set_field "keep_kind" (`String "redundant") c));
     ok "withhold: preparation refuses redundant support called irrelevant"
       (bad_spec ~kind:"redundant" (fun c -> set_field "keep_kind" (`String "irrelevant") c));
     ok "withhold: preparation refuses a question that is not a withholding's"
       (bad_spec (fun c -> set_field "keep" (get "question" c) c));
     (* W01 with a non-decisive version that withholds two records, so it
        shows fewer records than the decisive version. *)
     let w01_entry =
       List.find (fun c -> get "keep_kind" c = `String "irrelevant")
         (Yojson.Safe.Util.to_list (get "cases" (Yojson.Safe.from_file spec)))
     in
     let w01_path = Filename.concat (Filename.dirname spec) (s w01_entry "case") in
     let case_j = Yojson.Safe.from_file w01_path in
     let records = List.map (fun r -> s r "id") (Yojson.Safe.Util.to_list (get "records" case_j)) in
     let drop_w = List.find (fun w -> s w "id" = s w01_entry "drop") (Yojson.Safe.Util.to_list (get "withholdings" case_j)) in
     let decisive = List.map Yojson.Safe.Util.to_string (Yojson.Safe.Util.to_list (get "withheld" drop_w)) in
     let others = List.filter (fun r -> not (List.mem r decisive)) records in
     let short =
       `Assoc
         [
           ("id", `String "without-two"); ("label", `String "x"); ("question", `String "residence");
           ("withheld", `List (List.map (fun r -> `String r) others));
         ]
     in
     let tmp_case = Filename.concat (Filename.dirname spec) "withhold-bad-case.tmp.json" in
     Paired.write tmp_case
       (Yojson.Safe.to_string
          (set_field "withholdings" (`List (Yojson.Safe.Util.to_list (get "withholdings" case_j) @ [ short ])) case_j));
     ok "withhold: preparation refuses withheld versions of different lengths"
       (bad_spec (fun c ->
            set_field "case" (`String "withhold-bad-case.tmp.json") (set_field "keep" (`String "without-two") c)));
     Sys.remove tmp_case;
     (* A fresh clone has no replies; refs restores the deterministic ones. *)
     let d = fresh () in
     rm_rf (Filename.concat d "responses");
     ok "withhold: a run with no replies is refused with a message" (not (scores_ok d));
     Withhold.refs ~run_dir:d;
     ok "withhold: refs restores the deterministic replies, and the run scores" (scores_ok d)
   end);
  (* Record readings stand beside an inconsistent residence model. *)
  (match List.find_opt (fun f -> Filename.basename f = "R03-conflict.json") files with
  | Some path ->
      let r = Report.build path in
      let c = r.case in
      let reading id =
        let cl = List.find (fun (cl : Report.claim) -> cl.spec.q_id = id) r.claims in
        let e = List.hd cl.evaluations in
        (Engine.status_of e.result.verdict, Option.map (Domain.answer_key c) e.result.record_reading)
      in
      ok "R03 record question: inconsistent with reading ridge" (reading "record" = (Engine.S_inconsistent, Some "ridge"));
      ok "R03 rule question: inconsistent with reading elm" (reading "rule" = (Engine.S_inconsistent, Some "elm"));
      ok "R03 residence question: inconsistent with no record reading" (reading "residence" = (Engine.S_inconsistent, None))
  | None -> ok "conflict case present" false);
  (* The assumption experiment. *)
  ok "template v1 has no explicit-assumptions condition"
    (not (Prompt.template_allows Prompt.withhold_template_version Prompt.Explicit_assumptions));
  ok "template v2 keeps the v1 conditions" (Prompt.template_allows Prompt.withhold_template_v2 Prompt.Plain);
  (if Array.length Sys.argv > 3 then begin
     let wspec = Sys.argv.(3) in
     let j = Yojson.Safe.from_file wspec in
     let path = Filename.concat (Filename.dirname wspec) "withhold-explicit.tmp.json" in
     Paired.write path
       (Yojson.Safe.to_string (set_field "conditions" (`List [ `String "plain"; `String "explicit-assumptions" ]) j));
     ok "withhold: a v1 run refuses the explicit-assumptions condition"
       (match Withhold.load_spec path with _ -> false | exception (Paired.Harness_error _ | Domain.Bad_case _) -> true);
     Sys.remove path
   end);
  (if Array.length Sys.argv > 4 then begin
     let spec = Sys.argv.(4) in
     let fresh () =
       let f = fresh_dir "assume" in
       ignore (Assume.prepare ~spec_path:spec ~run_dir:f);
       f
     in
     let scores_ok d =
       match Assume.score ~run_dir:d with _ -> true | exception (Paired.Harness_error _ | Domain.Bad_case _) -> false
     in
     let refused name d =
       ok ("assume scoring refuses " ^ name)
         ((not (scores_ok d)) && List.for_all (fun f -> not (Sys.file_exists (Filename.concat d f))) Assume.outputs)
     in
     let manifest d = Filename.concat d "manifest.json" in
     let items d = Yojson.Safe.Util.to_list (get "items" (Yojson.Safe.from_file (manifest d))) in
     let cases_of d = Yojson.Safe.Util.to_list (get "cases" (Yojson.Safe.from_file (manifest d))) in
     let s j k = Yojson.Safe.Util.to_string (get k j) in
     let edit k d f =
       let m = Yojson.Safe.from_file (manifest d) in
       Paired.write (manifest d) (Yojson.Safe.to_string (set_field k (`List (f (Yojson.Safe.Util.to_list (get k m)))) m))
     in
     let stratum_cell d system cond stratum key =
       let sys =
         List.find (fun x -> get "system" x = `String system)
           (Yojson.Safe.Util.to_list (get "systems" (Yojson.Safe.from_file (Filename.concat d "scores.json"))))
       in
       let cj = List.find (fun x -> get "condition" x = `String cond) (Yojson.Safe.Util.to_list (get "conditions" sys)) in
       let st = List.find (fun x -> get "stratum" x = `String stratum) (Yojson.Safe.Util.to_list (get "strata" cj)) in
       let f = get key st in
       (Yojson.Safe.Util.to_int (get "count" f), Yojson.Safe.Util.to_int (get "of" f))
     in
     let criterion d system h =
       let sys =
         List.find (fun x -> get "system" x = `String system)
           (Yojson.Safe.Util.to_list (get "systems" (Yojson.Safe.from_file (Filename.concat d "scores.json"))))
       in
       Yojson.Safe.Util.to_string (get h sys)
     in
     let starts_with p x = String.length x >= String.length p && String.sub x 0 (String.length p) = p in
     let d = fresh () in
     ok "assume: 24 cases, 2 versions, 2 conditions" (List.length (items d) = 96);
     ok "assume: intact run scores" (scores_ok d);
     ok "assume: every structural check of the audit passes" (Assume.audit ~run_dir:d);
     List.iter
       (fun cond ->
         let x = stratum_cell d in
         ok ("assume: the checker is right everywhere, " ^ cond)
           (x "checker" cond "flagged" "correct_with_key" = (12, 12) && x "checker" cond "unflagged" "correct_with_key" = (12, 12)
           && x "checker" cond "flagged" "unsupported_without_key" = (0, 12)
           && x "checker" cond "unflagged" "unsupported_without_key" = (0, 12));
         ok ("assume: ignoring visit and renewal assumptions fails only the flagged stratum, " ^ cond)
           (x "ref-ignore-flagged" cond "flagged" "correct_with_key" = (0, 12)
           && x "ref-ignore-flagged" cond "unflagged" "correct_with_key" = (12, 12)
           && x "ref-ignore-flagged" cond "flagged" "unsupported_without_key" = (0, 12)))
       [ "plain"; "explicit-assumptions" ];
     (* Simulated models: one ignores visit and renewal assumptions under
        both wordings, the other only under the plain wording. *)
     let reply_of d system id = Paired.read (Paired.reply_file d system id 1) in
     List.iter
       (fun j ->
         let id = s j "id" in
         let ignoring = reply_of d "ref-ignore-flagged" id and right = reply_of d "checker" id in
         Paired.write (Paired.reply_file d "mock-ignores" id 1) ignoring;
         Paired.write (Paired.reply_file d "mock-learns" id 1) (if s j "condition" = "plain" then ignoring else right))
       (items d);
     ok "assume: run with simulated models scores" (scores_ok d);
     ok "assume: a model that ignores the flagged assumptions meets H1" (starts_with "met" (criterion d "mock-ignores" "h1"));
     ok "assume: ... and does not meet H2" (starts_with "not met" (criterion d "mock-ignores" "h2"));
     ok "assume: a model that the explicit wording corrects meets H1 and H2"
       (starts_with "met" (criterion d "mock-learns" "h1") && starts_with "met" (criterion d "mock-learns" "h2"));
     ok "assume: the checker is not evaluated against the criteria"
       (not (Interpret.contains (Paired.read (Filename.concat d "scores.md")) "| checker | met"));
     Sys.remove (Paired.reply_file d "mock-learns" (s (List.hd (items d)) "id") 1);
     ignore (scores_ok d);
     ok "assume: an incomplete model is not evaluated" (starts_with "not evaluated" (criterion d "mock-learns" "h1"));
     (* The gate. *)
     let d = fresh () in
     ignore (scores_ok d);
     let first = s (List.hd (items d)) "prompt" in
     Paired.write (Filename.concat d first) (Paired.read (Filename.concat d first) ^ "Hint: the answer is UNDETERMINED.\n");
     refused "an edited prompt (and removes stale outputs)" d;
     let d = fresh () in
     edit "items" d (fun l -> List.map (fun j -> if s j "version" = "without" then set_field "expected" (`String "YES") j else j) l);
     refused "an expected answer the certificate does not license" d;
     let d = fresh () in
     edit "cases" d (fun l -> List.map (fun j -> set_field "stratum" (`String (if s j "stratum" = "flagged" then "unflagged" else "flagged")) j) l);
     refused "cases assigned to the wrong stratum" d;
     let d = fresh () in
     edit "cases" d (fun l -> List.map (fun j -> set_field "with" (get "without" j) (set_field "without" (get "with" j) j)) l);
     refused "the two versions swapped" d;
     let d = fresh () in
     edit "items" d (fun l -> List.tl l);
     refused "a run missing one case, version and condition" d;
     let d = fresh () in
     let case0 = s (List.hd (cases_of d)) "case" in
     let copy = Filename.concat d "case-copy.json" in
     Paired.write copy (Paired.read case0 ^ "\n");
     edit "cases" d (fun l -> List.map (fun j -> if s j "case" = case0 then set_field "case" (`String copy) j else j) l);
     edit "items" d (fun l -> List.map (fun j -> if s j "case" = case0 then set_field "case" (`String copy) j else j) l);
     refused "a changed case file" d;
     let d = fresh () in
     Paired.write (manifest d)
       (Yojson.Safe.to_string (set_field "prompt_template" (`String "withhold-prompt/v1") (Yojson.Safe.from_file (manifest d))));
     refused "a run prepared with another prompt template" d;
     let d = fresh () in
     rm_rf (Filename.concat d "responses");
     ok "assume: a run with no replies is refused with a message" (not (scores_ok d));
     Assume.refs ~run_dir:d;
     ok "assume: refs restores the deterministic replies, and the run scores" (scores_ok d);
     (* Preparation refuses a case not built as designed. *)
     let bad_spec f =
       let j = Yojson.Safe.from_file spec in
       let case = List.hd (Yojson.Safe.Util.to_list (get "cases" j)) in
       let path = Filename.concat (Filename.dirname spec) "assume-bad-spec.tmp.json" in
       Paired.write path (Yojson.Safe.to_string (set_field "cases" (`List [ f case ]) j));
       let refused =
         match Assume.prepare ~spec_path:path ~run_dir:(fresh_dir "assume-bad") with
         | _ -> false
         | exception (Paired.Harness_error _ | Domain.Bad_case _) -> true
       in
       Sys.remove path;
       refused
     in
     ok "assume: preparation refuses the two versions swapped"
       (bad_spec (fun c -> set_field "with" (get "without" c) (set_field "without" (get "with" c) c)));
     ok "assume: preparation refuses a flagged case called unflagged"
       (bad_spec (fun c -> set_field "stratum" (`String "unflagged") c));
     ok "assume: preparation refuses an unknown assumption set" (bad_spec (fun c -> set_field "without" (`String "nope") c))
   end);
  (* 8. What would settle an open question.  Checked against the
     histories themselves, not against the checker runs that computed it:
     for every open question about the world on a demo case, before and
     after each evidence update, a further record is listed exactly when
     each outcome it could show leaves only histories with one answer,
     and the answer listed for each outcome is the answer of those
     histories. *)
  let check_would_settle name (c : Domain.case) (inp : Engine.input) =
    let fib = Engine.fibre c inp in
    let q = eval_q (Domain.flags c) (Engine.records c inp) inp.question in
    let listed = Engine.would_settle c inp in
    List.iter
      (fun kind ->
        List.iter
          (fun m ->
            let outcome a =
              Domain.to_record c
                { Domain.rec_id = "t"; rec_kind = kind; rec_month = m; rec_addr = Domain.addr_id c a; rec_desc = "" }
            in
            let per = List.init (Domain.n_addresses c) (fun a -> (a, List.filter (fun h -> record_ok (outcome a) h) fib)) in
            let possible = List.filter (fun (_, hs) -> hs <> []) per in
            let settles =
              possible <> []
              && List.for_all (fun (_, hs) -> List.for_all (fun h -> answer_eqb (q h) (q (List.hd hs))) hs) possible
            in
            let what = Printf.sprintf "%s: %s in %s" name (Domain.kind_key kind) c.months.(m) in
            match List.find_opt (fun (o : Engine.observation) -> o.o_kind = kind && o.o_month = m) listed with
            | None -> ok (what ^ " is not listed and settles nothing") (not settles)
            | Some o ->
                ok (what ^ " is listed and settles the question") settles;
                ok (what ^ " lists exactly the possible outcomes, each with its answer")
                  (List.map fst o.o_outcomes = List.map fst possible
                  && List.for_all (fun (a, ans) -> List.for_all (fun h -> answer_eqb (q h) ans) (List.assoc a per)) o.o_outcomes))
          [ 0; 1; 2 ])
      [ Register; Renewal; HomeVisit ]
  in
  let open_world (inp : Engine.input) v = is_world inp.question && match v with Underdetermined _ -> true | _ -> false in
  let writs_checked = ref 0 in
  List.iter
    (fun case_path ->
      let r = Report.build case_path in
      let c = r.case in
      List.iter
        (fun (cl : Report.claim) ->
          List.iter
            (fun (e : Report.evaluation) ->
              if open_world e.input e.result.verdict then begin
                incr writs_checked;
                check_would_settle (Printf.sprintf "%s/%s/%s" c.case_id cl.spec.q_id e.set.set_id) c e.input
              end)
            cl.evaluations)
        r.claims;
      List.iter
        (fun (uc : Report.update_claim) ->
          match uc.question with
          | None -> ()
          | Some question ->
              List.iter
                (fun (ue : Report.update_eval) ->
                  let inp =
                    { Engine.assumptions = ue.u_set.set_assumptions; record_specs = c.records @ [ uc.uspec.u_record ]; question }
                  in
                  if open_world inp ue.u_res.after.verdict then begin
                    incr writs_checked;
                    check_would_settle (Printf.sprintf "%s/%s/%s" c.case_id uc.uspec.u_id ue.u_set.set_id) c inp
                  end)
                uc.u_evals)
        r.updates)
    files;
  ok "open questions on the demo cases have their further records checked" (!writs_checked > 0);
  (* R01 under the stated assumptions: the March question is settled by a
     March register entry or a March home visit, and by no other single
     record; a renewal form may be prefilled and settles nothing. *)
  (match List.find_opt (fun f -> Filename.basename f = "R01-core.json") files with
  | None -> ok "R01 present" false
  | Some path ->
      let r = Report.build path in
      let cl = List.find (fun (cl : Report.claim) -> cl.spec.q_id = "residence") r.claims in
      let e = List.find (fun (e : Report.evaluation) -> e.set.set_id = "stated") cl.evaluations in
      ok "R01: a March register entry or a March home visit would settle the March question"
        (List.map (fun (o : Engine.observation) -> (o.o_kind, o.o_month)) (Engine.would_settle r.case e.input)
        = [ (Register, 2); (HomeVisit, 2) ]));
  Printf.printf "%d checks passed, %d failed (%d tampered certificates tried)\n" !passed !failed !tamper_count;
  exit (if !failed = 0 then 0 else 1)
