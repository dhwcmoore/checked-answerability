(* answer: run the checker on case files and write reports, certificates
   and the demo screens.
   Usage: answer [-o OUTDIR] [--check] CASE.json [CASE.json ...]
   With --check, compare against the expectations recorded in each case
   file and exit with status 1 on any mismatch. *)

open Answerability

let rec mkdir_p d =
  if not (Sys.file_exists d) then begin
    mkdir_p (Filename.dirname d);
    Sys.mkdir d 0o755
  end

let write path s =
  let oc = open_out path in
  output_string oc s;
  close_out oc

let () =
  let out = ref "out" and check = ref false and cases = ref [] in
  Arg.parse
    [ ("-o", Arg.Set_string out, "DIR output directory (default: out)"); ("--check", Arg.Set check, " check expectations") ]
    (fun f -> cases := !cases @ [ f ])
    "answer [-o OUTDIR] [--check] CASE.json ...";
  let failures = ref 0 and checked = ref 0 in
  let reports =
    List.map
      (fun path ->
        let r = Report.build path in
        let dir = Filename.concat !out r.case.case_id in
        mkdir_p (Filename.concat dir "certificates");
        write (Filename.concat dir "report.json") (Yojson.Safe.pretty_to_string (Report.to_json r));
        List.iter
          (fun (id, j) -> write (Filename.concat (Filename.concat dir "certificates") (id ^ ".json")) (Yojson.Safe.pretty_to_string j))
          r.certificates;
        write (Filename.concat dir "index.html") (Render.case_page r);
        if !check then begin
          let fails, n = Report.expectation_failures r in
          checked := !checked + n;
          failures := !failures + List.length fails;
          List.iter (fun f -> Printf.printf "FAIL %s\n" f) fails
        end;
        Printf.printf "%s: %d claims, %d updates, %d certificates\n" r.case.case_id (List.length r.claims)
          (List.length r.updates) (List.length r.certificates);
        r)
      !cases
  in
  write (Filename.concat !out "index.html") (Render.index_page reports);
  if !check then begin
    Printf.printf "%d expectations checked, %d failed\n" !checked !failures;
    exit (if !failures = 0 then 0 else 1)
  end
