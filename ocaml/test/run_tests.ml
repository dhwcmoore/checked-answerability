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

   Usage: run_tests CASES_DIR [EXPERIMENT_SPEC] *)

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

let () =
  let dir = if Array.length Sys.argv > 1 then Sys.argv.(1) else "cases" in
  let files =
    Sys.readdir dir |> Array.to_list |> List.filter (fun f -> Filename.check_suffix f ".json") |> List.sort compare
    |> List.map (Filename.concat dir)
  in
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
    files;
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
     refused "a run prepared with another prompt template" d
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
  Printf.printf "%d checks passed, %d failed (%d tampered certificates tried)\n" !passed !failed !tamper_count;
  exit (if !failed = 0 then 0 else 1)
