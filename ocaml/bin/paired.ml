(* paired: prepare and score the paired experiment.

     paired prepare SPEC.json RUN_DIR
       Writes the manifest, the published prompts, the certificates behind
       the expected answers, and replies for the checker and two reference
       heuristics.  Refuses a directory that already holds a run.

     paired verify RUN_DIR
       Checks the certificate behind every expected answer with the
       independent verifier.  Exits with status 1 if any is rejected.

     paired refs RUN_DIR
       Writes any missing replies of the checker and the reference
       heuristics, which are deterministic and are not part of the frozen
       run files.  Never replaces an existing reply.

     paired score RUN_DIR
       Scores every reply under RUN_DIR/responses and writes scores.json,
       scores.md and responses.csv. *)

open Answerability

let () =
  try
    match Array.to_list Sys.argv with
    | [ _; "prepare"; spec; run_dir ] ->
        let n = Paired.prepare ~spec_path:spec ~run_dir in
        Printf.printf "prepared %d items in %s\n" n run_dir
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
        Paired.refs ~run_dir;
        Printf.printf "the checker's and the reference heuristics' replies are in %s\n"
          (Filename.concat run_dir "responses")
    | [ _; "score"; run_dir ] ->
        let systems, replies = Paired.score ~run_dir in
        Printf.printf "scored %d replies from %d systems; see %s\n" replies systems
          (Filename.concat run_dir "scores.md")
    | _ ->
        prerr_endline
          "usage: paired prepare SPEC.json RUN_DIR | paired verify RUN_DIR | paired refs RUN_DIR | paired score RUN_DIR";
        exit 2
  with
  | Paired.Harness_error m | Domain.Bad_case m ->
      prerr_endline ("error: " ^ m);
      exit 1
