(* answer: run the checker on case files and write reports, certificates
   and the demo screens.
   Usage: answer [-o OUTDIR] [--check] [--ledger-case CASE.json] CASE.json [CASE.json ...]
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

let write_certificates dir certificates =
  let cert_dir = Filename.concat dir "certificates" in
  mkdir_p cert_dir;
  List.iter
    (fun (id, json) ->
      write (Filename.concat cert_dir (id ^ ".json")) (Yojson.Safe.pretty_to_string json))
    certificates

let ledger_page ~out ~check ~checked ~failures path =
  let open Ledger_domain in
  let c = load_case path in
  let dir = Filename.concat out c.case_id in
  let evaluated = List.map (fun cr -> (cr, Ledger_report.run_claim cr)) (claims c) in
  let digest = Digest.to_hex (Digest.file path) in
  write_certificates dir
    (List.map (fun (cr, _) -> (cr.cr_id, Ledger_report.certificate c digest cr)) evaluated);
  if check then
    List.iter
      (fun (cr, verdict) ->
        let primary, alternatives =
          match cr.cr_step with
          | Step_question q -> (q.q_expect, q.q_expect_sets)
          | Step_withholding w -> (w.w_expect, w.w_expect_sets)
        in
        let expected =
          if cr.cr_set.set_id = c.primary then primary
          else List.assoc_opt cr.cr_set.set_id alternatives
        in
        Option.iter
          (fun e ->
            incr checked;
            let status, value =
              match verdict with
              | Ledger_checked.Determined (v, _) -> ("determined", Some (answer_key v))
              | Ledger_checked.Underdetermined _ -> ("underdetermined", None)
              | Ledger_checked.Inconsistent -> ("inconsistent", None)
            in
            if e.e_status <> status || e.e_value <> value then begin
              incr failures;
              Printf.printf "FAIL %s: %s did not match its expected verdict\n" c.case_id cr.cr_id
            end)
          expected)
      evaluated;
  write (Filename.concat dir "index.html") (Ledger_render.case_page c evaluated);
  Printf.printf "%s: %d certificates\n" c.case_id (List.length evaluated);
  Ledger_render.index_card c

let () =
  let out = ref "out" and check = ref false and cases = ref [] and ledger_cases = ref [] in
  Arg.parse
    [ ("-o", Arg.Set_string out, "DIR output directory (default: out)"); ("--check", Arg.Set check, " check expectations");
      ("--ledger-case", Arg.String (fun path -> ledger_cases := path :: !ledger_cases), "CASE.json render a ledger case") ]
    (fun f -> cases := !cases @ [ f ])
    "answer [-o OUTDIR] [--check] [--ledger-case CASE.json] CASE.json ...";
  let failures = ref 0 and checked = ref 0 in
  let reports =
    List.map
      (fun path ->
        let r = Report.build path in
        let dir = Filename.concat !out r.case.case_id in
        write_certificates dir r.certificates;
        write (Filename.concat dir "report.json") (Yojson.Safe.pretty_to_string (Report.to_json r));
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
  let ledger_cards = List.rev_map (ledger_page ~out:!out ~check:!check ~checked ~failures) !ledger_cases in
  write (Filename.concat !out "index.html") (Render.index_page ~ledger_cards reports);
  if !check then begin
    Printf.printf "%d expectations checked, %d failed\n" !checked !failures;
    exit (if !failures = 0 then 0 else 1)
  end
