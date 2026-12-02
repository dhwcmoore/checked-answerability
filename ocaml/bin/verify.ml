(* verify: check certificates against a case file, with the independent
   verifier for each certificate's format (residency or ledger).
   Usage: verify CASE.json CERT.json [CERT.json ...]
   Exits with status 1 if any certificate is rejected. *)

open Answerability

let () =
  match Array.to_list Sys.argv with
  | _ :: case_path :: (_ :: _ as certs) ->
      let bad = ref 0 in
      List.iter
        (fun cert ->
          match Certificate.verify_file ~case_path cert with
          | Verifier.Accept why -> Printf.printf "ACCEPT %s: %s\n" (Filename.basename cert) why
          | Verifier.Reject why ->
              incr bad;
              Printf.printf "REJECT %s: %s\n" (Filename.basename cert) why)
        certs;
      exit (if !bad = 0 then 0 else 1)
  | _ ->
      prerr_endline "usage: verify CASE.json CERT.json [CERT.json ...]";
      exit 2
