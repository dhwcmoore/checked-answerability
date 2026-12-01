(* assume: prepare and score the assumption experiment.

     assume prepare SPEC.json RUN_DIR
       Checks, with the extracted checker, that every case is built as
       designed (a definite answer with the key assumption, underdetermined
       with a filler of the same kind in its place, the answer depending on
       the key alone), then writes the manifest, the published prompts, the
       certificates behind the expected answers, and replies for the
       checker and three reference heuristics.  Refuses a directory that
       already holds a run.

     assume verify RUN_DIR
       Checks the certificate behind every expected answer with the
       independent verifier.  Exits with status 1 if any is rejected.

     assume refs RUN_DIR
       Writes any missing replies of the checker and the reference
       heuristics.  Never replaces an existing reply.

     assume audit RUN_DIR
       Checks that the two versions of a case differ only in the key
       assumption line and the two conditions only in the sentence about
       assumptions, and writes RUN_DIR/audit.md.  Exits with status 1 if a
       structural check fails.

     assume score RUN_DIR
       Rechecks the run, then scores every reply under RUN_DIR/responses,
       evaluates the registered criteria, and writes scores.json, scores.md,
       responses.csv, matched.md and assume.svg.

     assume show RUN_DIR CASE_ID [SYSTEM]
       Prints the records of one case, both assumption sets with the
       expected verdict for each, and every reply in full: the replies of
       SYSTEM, or of every model (the checker's if no model has replied
       yet). *)

open Answerability

let () =
  try
    match Array.to_list Sys.argv with
    | [ _; "prepare"; spec; run_dir ] ->
        let cases, items = Assume.prepare ~spec_path:spec ~run_dir in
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
          (Paired.verify_run ~run_dir);
        exit (if !bad = 0 then 0 else 1)
    | [ _; "refs"; run_dir ] ->
        Assume.refs ~run_dir;
        Printf.printf "the checker's and the reference heuristics' replies are in %s\n"
          (Filename.concat run_dir "responses")
    | [ _; "audit"; run_dir ] ->
        let ok = Assume.audit ~run_dir in
        Printf.printf "%s; see %s\n"
          (if ok then "every structural check passed" else "a structural check FAILED")
          (Filename.concat run_dir "audit.md");
        exit (if ok then 0 else 1)
    | [ _; "score"; run_dir ] ->
        let systems, replies = Assume.score ~run_dir in
        Printf.printf "scored %d replies from %d systems; see %s\n" replies systems
          (Filename.concat run_dir "scores.md")
    | [ _; "show"; run_dir; case_id ] -> print_string (Assume.show ~run_dir ~case_id ())
    | [ _; "show"; run_dir; case_id; system ] -> print_string (Assume.show ~run_dir ~case_id ~system ())
    | _ ->
        prerr_endline
          "usage: assume prepare SPEC.json RUN_DIR | assume verify RUN_DIR | assume refs RUN_DIR\n\
          \       | assume audit RUN_DIR | assume score RUN_DIR | assume show RUN_DIR CASE_ID [SYSTEM]";
        exit 2
  with
  | Paired.Harness_error m | Domain.Bad_case m ->
      prerr_endline ("error: " ^ m);
      exit 1
  | Sys_error m ->
      prerr_endline ("error: " ^ m ^ " (case paths in a run are relative to the repository root; run from there)");
      exit 1
