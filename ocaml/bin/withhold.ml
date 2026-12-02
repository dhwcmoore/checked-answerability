(* withhold: prepare and score the withholding experiment.

   A run is for one declared model, residency or ledger, read from the
   case files it names.

     withhold prepare SPEC.json RUN_DIR
       Checks, with the extracted checker, that every case changes verdict
       as designed, then writes the manifest, the published prompts, the
       certificates behind the expected answers, and replies for the
       checker and three reference heuristics.  Refuses a directory that
       already holds a run.

     withhold verify RUN_DIR
       Checks the certificate behind every expected answer with the
       independent verifier.  Exits with status 1 if any is rejected.

     withhold refs RUN_DIR
       Writes any missing replies of the checker and the reference
       heuristics.  Never replaces an existing reply.

     withhold audit RUN_DIR
       Checks the rendered prompts for clues to which version a prompt
       belongs and writes RUN_DIR/audit.md.  Exits with status 1 if a
       structural check fails.

     withhold score RUN_DIR
       Rechecks the run, then scores every reply under RUN_DIR/responses
       and writes scores.json, scores.md, responses.csv, matched.md,
       contrast.svg and versions.svg.

     withhold show RUN_DIR CASE_ID [SYSTEM]
       Prints the full and reduced records of one case, the expected
       verdict for each, and every reply in full: the replies of SYSTEM,
       or of every model (the checker's if no model has replied yet). *)

open Answerability

let () =
  try
    match Array.to_list Sys.argv with
    | [ _; "prepare"; spec; run_dir ] ->
        let cases, items = (Withhold.ops_for (Withhold.domain_of_spec spec)).op_prepare ~spec_path:spec ~run_dir in
        Printf.printf "prepared %d cases, %d items in %s\n" cases items run_dir
    | [ _; "verify"; run_dir ] ->
        let bad = ref 0 in
        List.iter
          (fun (id, o) ->
            match o with
            | Verifier.Accept why -> Printf.printf "ACCEPT %s: %s\n" id why
            | Verifier.Reject why ->
                incr bad;
                Printf.printf "REJECT %s: %s\n" id why)
          ((Withhold.ops_for (Withhold.domain_of_run run_dir)).op_verify_run ~run_dir);
        exit (if !bad = 0 then 0 else 1)
    | [ _; "refs"; run_dir ] ->
        (Withhold.ops_for (Withhold.domain_of_run run_dir)).op_refs ~run_dir;
        Printf.printf "the checker's and the reference heuristics' replies are in %s\n"
          (Filename.concat run_dir "responses")
    | [ _; "audit"; run_dir ] ->
        let ok = (Withhold.ops_for (Withhold.domain_of_run run_dir)).op_audit ~run_dir in
        Printf.printf "%s; see %s\n"
          (if ok then "every structural check passed" else "a structural check FAILED")
          (Filename.concat run_dir "audit.md");
        exit (if ok then 0 else 1)
    | [ _; "score"; run_dir ] ->
        let systems, replies = (Withhold.ops_for (Withhold.domain_of_run run_dir)).op_score ~run_dir in
        Printf.printf "scored %d replies from %d systems; see %s\n" replies systems
          (Filename.concat run_dir "scores.md")
    | [ _; "show"; run_dir; case_id ] -> print_string ((Withhold.ops_for (Withhold.domain_of_run run_dir)).op_show ~run_dir ~case_id ())
    | [ _; "show"; run_dir; case_id; system ] -> print_string ((Withhold.ops_for (Withhold.domain_of_run run_dir)).op_show ~run_dir ~case_id ~system ())
    | _ ->
        prerr_endline
          "usage: withhold prepare SPEC.json RUN_DIR | withhold verify RUN_DIR | withhold refs RUN_DIR\n\
          \       | withhold audit RUN_DIR | withhold score RUN_DIR | withhold show RUN_DIR CASE_ID [SYSTEM]";
        exit 2
  with
  | Paired.Harness_error m | Domain.Bad_case m ->
      prerr_endline ("error: " ^ m);
      exit 1
  | Sys_error m ->
      prerr_endline ("error: " ^ m ^ " (case paths in a run are relative to the repository root; run from there)");
      exit 1
