(* report.ml

   Assembles everything computed for one case: the interpretation of
   each question, its verdict under every assumption set in the case,
   robustness across the family, the explanation of determined verdicts,
   the obligations ledger, the evidence updates, and the certificates
   that the independent verifier checks. *)

open Checked
open Domain
open Engine

type explanation = { contrary_total : int; unexplained : int; groups : exclusion_group list }

type evaluation = {
  set : assumption_set;
  input : input;
  result : result;
  dependence : dependence;
  explanation : explanation option;
  obligations : Obligations.obligation list;
  cert_id : string;
}

type claim = {
  spec : question_spec;
  outcome : Interpret.outcome;
  evaluations : evaluation list;  (* primary set first; empty unless the reading is settled *)
  family : family_result option;
}

type update_eval = {
  u_set : assumption_set;
  u_res : update_result;
  u_explanation : explanation option;
  u_obligations : Obligations.obligation list;
  u_cert_id : string;
}

type update_claim = {
  uspec : update_spec;
  question : question option;
  u_evals : update_eval list;  (* primary set first *)
  family_after : family_result option;
}

(* A withholding is evaluated under every assumption set on the records
   it leaves visible.  [w_full] is the verdict on the case's full records
   under the same set, for comparison. *)
type withholding_eval = {
  w_set : assumption_set;
  w_input : input;
  w_result : result;
  w_full : result;
  w_dependence : dependence;
  w_cert_id : string;
}

type withholding_claim = {
  wspec : withholding_spec;
  w_question_form : question option;
  w_evals : withholding_eval list;  (* primary set first; empty unless the reading is settled *)
}

type case_report = {
  case : case;
  digest : string;
  claims : claim list;
  updates : update_claim list;
  withholdings : withholding_claim list;
  certificates : (string * Yojson.Safe.t) list;
}

let sets_primary_first c =
  let p = primary_set c in
  p :: List.filter (fun s -> s.set_id <> p.set_id) c.sets

let explain c inp res =
  match res.verdict with
  | Determined (v, _) ->
      let contrary_total, unexplained, groups = explain_determined c inp v in
      Some { contrary_total; unexplained; groups }
  | _ -> None

let build_claim c (spec : question_spec) : claim =
  let outcome = Interpret.interpret c (primary_set c) c.records spec in
  match outcome with
  | Interpret.Settled s ->
      let fam_sets = List.map (find_set c) c.family in
      let family = Some (family c fam_sets c.records s.final) in
      let evaluations =
        List.map
          (fun set ->
            let input = { assumptions = set.set_assumptions; record_specs = c.records; question = s.final } in
            let result = evaluate c input in
            let dep = dependence c input in
            {
              set;
              input;
              result;
              dependence = dep;
              explanation = explain c input result;
              obligations =
                Obligations.for_claim c ~use:spec.q_use ~how:s.how ~set ~family_size:(List.length fam_sets) input
                  result dep family;
              cert_id = claim_id spec.q_id set.set_id;
            })
          (sets_primary_first c)
      in
      { spec; outcome; evaluations; family }
  | _ -> { spec; outcome; evaluations = []; family = None }

let build_update c claims (u : update_spec) : update_claim =
  let cl = List.find (fun cl -> cl.spec.q_id = u.u_question) claims in
  match cl.outcome with
  | Interpret.Settled s ->
      let fam_sets = List.map (find_set c) c.family in
      let after_records = c.records @ [ u.u_record ] in
      let family_after = Some (family c fam_sets after_records s.final) in
      let u_evals =
        List.map
          (fun set ->
            let inp = { assumptions = set.set_assumptions; record_specs = c.records; question = s.final } in
            let r = update c inp u.u_record in
            let inp_after = { inp with record_specs = after_records } in
            {
              u_set = set;
              u_res = r;
              u_explanation = explain c inp_after r.after;
              u_obligations =
                Obligations.for_claim c ~use:cl.spec.q_use ~how:s.how ~set ~family_size:(List.length fam_sets)
                  inp_after r.after r.after_dependence family_after;
              u_cert_id = claim_id u.u_id set.set_id;
            })
          (sets_primary_first c)
      in
      { uspec = u; question = Some s.final; u_evals; family_after }
  | _ -> { uspec = u; question = None; u_evals = []; family_after = None }

let build_withholding c claims (w : withholding_spec) : withholding_claim =
  let cl = List.find (fun cl -> cl.spec.q_id = w.w_question) claims in
  match cl.outcome with
  | Interpret.Settled s ->
      let w_evals =
        List.map
          (fun set ->
            let full = { assumptions = set.set_assumptions; record_specs = c.records; question = s.final } in
            let inp = { full with record_specs = visible_records c w } in
            {
              w_set = set;
              w_input = inp;
              w_result = evaluate c inp;
              w_full = evaluate c full;
              w_dependence = dependence c inp;
              w_cert_id = claim_id w.w_id set.set_id;
            })
          (sets_primary_first c)
      in
      { wspec = w; w_question_form = Some s.final; w_evals }
  | _ -> { wspec = w; w_question_form = None; w_evals = [] }

(* ------------------------------------------------------------------ *)
(* Certificates                                                        *)

let certificate_format = "checked-answerability/certificate/v1"

let certificate c digest ~claim_id ~(set : assumption_set) (inp : input) (res : result) : Yojson.Safe.t =
  let verdict, value, witnesses =
    match res.shown with
    | Show_determined (v, w) -> ("determined", answer_to_json c v, [ history_to_json c w ])
    | Show_split (a, b) -> ("underdetermined", `Null, [ history_to_json c a; history_to_json c b ])
    | Show_inconsistent -> ("inconsistent", `Null, [])
  in
  `Assoc
    [
      ("format", `String certificate_format);
      ("case_id", `String c.case_id);
      ("case_digest", `String digest);
      ("claim_id", `String claim_id);
      ("question", question_to_json c inp.question);
      ("assumption_set", `String set.set_id);
      ("assumptions", `List (List.map (fun a -> `String (assumption_key a)) inp.assumptions));
      ("records", `List (List.map (fun r -> `String r.rec_id) inp.record_specs));
      ("verdict", `String verdict);
      ("value", value);
      ("record_reading", match res.record_reading with Some v -> answer_to_json c v | None -> `Null);
      ("witnesses", `List witnesses);
      ("model", `Assoc [ ("addresses", `Int (n_addresses c)); ("histories", `Int res.model_size) ]);
    ]

let build path : case_report =
  let c = load_case path in
  let digest = Digest.to_hex (Digest.file path) in
  let claims = List.map (build_claim c) c.questions in
  let updates = List.map (build_update c claims) c.updates in
  let certs_claims =
    List.concat_map
      (fun cl ->
        List.map
          (fun e -> (e.cert_id, certificate c digest ~claim_id:e.cert_id ~set:e.set e.input e.result))
          cl.evaluations)
      claims
  in
  let certs_updates =
    List.concat_map
      (fun uc ->
        List.map
          (fun ue ->
            let inp =
              {
                assumptions = ue.u_set.set_assumptions;
                record_specs = c.records @ [ uc.uspec.u_record ];
                question = Option.get uc.question;
              }
            in
            (ue.u_cert_id, certificate c digest ~claim_id:ue.u_cert_id ~set:ue.u_set inp ue.u_res.after))
          uc.u_evals)
      updates
  in
  let withholdings = List.map (build_withholding c claims) c.withholdings in
  let certs_withholdings =
    List.concat_map
      (fun wc ->
        List.map
          (fun we -> (we.w_cert_id, certificate c digest ~claim_id:we.w_cert_id ~set:we.w_set we.w_input we.w_result))
          wc.w_evals)
      withholdings
  in
  { case = c; digest; claims; updates; withholdings; certificates = certs_claims @ certs_updates @ certs_withholdings }

(* ------------------------------------------------------------------ *)
(* Machine-readable report                                             *)

let status_json c = function
  | S_determined v -> `Assoc [ ("status", `String "determined"); ("value", `String (answer_key c v)) ]
  | S_underdetermined -> `Assoc [ ("status", `String "underdetermined") ]
  | S_inconsistent -> `Assoc [ ("status", `String "inconsistent") ]

let label_json_for records = function
  | LRecord i -> `String ("record:" ^ (List.nth records i).rec_id)
  | LAssumption a -> `String ("assumption:" ^ assumption_key a)

let explanation_json c records = function
  | None -> `Null
  | Some e ->
      `Assoc
        [
          ("contrary_histories", `Int e.contrary_total);
          ("unexplained", `Int e.unexplained);
          ( "excluded_by",
            `List
              (List.map
                 (fun g ->
                   `Assoc
                     [
                       ("condition", label_json_for records g.by);
                       ("count", `Int g.count);
                       ("example", history_to_json c g.example);
                     ])
                 e.groups) );
        ]

let obligations_json obs =
  `List
    (List.map
       (fun (o : Obligations.obligation) ->
         `Assoc
           [
             ("id", `String o.ob_id);
             ("status", `String (Obligations.ob_status_key o.ob_status));
             ("text", `String o.ob_text);
           ])
       obs)

let family_json c = function
  | None -> `Null
  | Some f ->
      `Assoc
        [
          ("status", `String (family_key f.fam_status));
          ("per_set", `Assoc (List.map (fun (s, st) -> (s.set_id, status_json c st)) f.per_set));
        ]

(* Each single further record that would settle an open question about
   the world whatever it lists, with the answer each possible outcome gives. *)
let would_settle_json c (inp : input) =
  `List
    (List.map
       (fun (o : observation) ->
         `Assoc
           [
             ("record_kind", `String (kind_key o.o_kind));
             ("month", `String c.months.(o.o_month));
             ( "outcomes",
               `List
                 (List.map
                    (fun (a, ans) -> `Assoc [ ("address", `String (addr_id c a)); ("answer", answer_to_json c ans) ])
                    o.o_outcomes) );
           ])
       (would_settle c inp))

let evaluation_json c (e : evaluation) =
  `Assoc
    [
      ("assumption_set", `String e.set.set_id);
      ("verdict", status_json c (status_of e.result.verdict));
      ("record_reading", match e.result.record_reading with Some v -> `String (answer_key c v) | None -> `Null);
      ("compatible_histories", `Int e.result.fibre_size);
      ("model_size", `Int e.result.model_size);
      ("displayed_witnesses_validated", `Bool e.result.validated);
      ("explanation", explanation_json c e.input.record_specs e.explanation);
      ( "assumptions_that_matter",
        `List
          (List.map
             (fun (a, s) -> `Assoc [ ("assumption", `String (assumption_key a)); ("without_it", status_json c s) ])
             e.dependence.assumption_effects) );
      ( "records_that_matter",
        `List
          (List.map
             (fun (r, s) -> `Assoc [ ("record", `String r.rec_id); ("without_it", status_json c s) ])
             e.dependence.record_effects) );
      ("obligations", obligations_json e.obligations);
      ("would_settle", would_settle_json c e.input);
      ("certificate", `String (e.cert_id ^ ".json"));
    ]

let interp_json c = function
  | Interpret.Unsupported trace -> `Assoc [ ("status", `String "unsupported"); ("trace", `String trace) ]
  | Interpret.Awaiting_confirmation x ->
      `Assoc
        [
          ("status", `String "awaiting_confirmation");
          ("proposed_question", question_to_json c x.form);
          ("gloss", `String (question_gloss c x.form));
          ("source", `String (Interpret.source_label x.source));
        ]
  | Interpret.Awaiting_clarification (cands, why) ->
      `Assoc
        [
          ("status", `String "awaiting_clarification");
          ("why", `String why);
          ( "candidates",
            `List
              (List.map
                 (fun (x : Interpret.candidate) ->
                   `Assoc
                     [
                       ("form", question_to_json c x.form);
                       ("gloss", `String (question_gloss c x.form));
                       ("source", `String (Interpret.source_label x.source));
                     ])
                 cands) );
        ]
  | Interpret.Settled s as o ->
      `Assoc
        [
          ("status", `String (Interpret.outcome_key o));
          ("checked_question", question_to_json c s.final);
          ("gloss", `String (question_gloss c s.final));
          ("kind", `String (qkind_label (question_kind s.final)));
          ( "corrected_from",
            match s.how with
            | Interpret.Corrected_by_user (Some q) -> question_to_json c q
            | _ -> `Null );
          ("clarification_reason", match s.difference with Some d -> `String d | None -> `Null);
        ]

let to_json (r : case_report) : Yojson.Safe.t =
  let c = r.case in
  `Assoc
    [
      ("case_id", `String c.case_id);
      ("title", `String c.title);
      ("case_digest", `String r.digest);
      ("case_obligations", obligations_json (Obligations.for_case c));
      ( "claims",
        `List
          (List.map
             (fun cl ->
               `Assoc
                 [
                   ("id", `String cl.spec.q_id);
                   ("user_text", `String cl.spec.q_text);
                   ("intended_use", `String (use_key cl.spec.q_use));
                   ("interpretation", interp_json c cl.outcome);
                   ("evaluations", `List (List.map (evaluation_json c) cl.evaluations));
                   ("family", family_json c cl.family);
                 ])
             r.claims) );
      ( "updates",
        `List
          (List.map
             (fun uc ->
               `Assoc
                 [
                   ("id", `String uc.uspec.u_id);
                   ("label", `String uc.uspec.u_label);
                   ("added_record", `String uc.uspec.u_record.rec_id);
                   ("question", `String uc.uspec.u_question);
                   ( "per_set",
                     `List
                       (List.map
                          (fun ue ->
                            `Assoc
                              [
                                ("assumption_set", `String ue.u_set.set_id);
                                ("before", status_json c (status_of ue.u_res.before.verdict));
                                ("after", status_json c (status_of ue.u_res.after.verdict));
                                ("contrary_histories_before", `Int ue.u_res.contrary_count);
                                ("every_contrary_history_fails_new_record", `Bool ue.u_res.all_fail_new);
                                ( "representative_ruled_out",
                                  match ue.u_res.representative with
                                  | Some h -> history_to_json c h
                                  | None -> `Null );
                                ( "assumptions_that_matter_after",
                                  `List
                                    (List.map
                                       (fun (a, _) -> `String (assumption_key a))
                                       ue.u_res.after_dependence.assumption_effects) );
                                ("obligations", obligations_json ue.u_obligations);
                                ("certificate", `String (ue.u_cert_id ^ ".json"));
                              ])
                          uc.u_evals) );
                   ("family_after", family_json c uc.family_after);
                 ])
             r.updates) );
      ( "withholdings",
        `List
          (List.map
             (fun wc ->
               `Assoc
                 [
                   ("id", `String wc.wspec.w_id);
                   ("label", `String wc.wspec.w_label);
                   ("question", `String wc.wspec.w_question);
                   ("withheld", `List (List.map (fun id -> `String id) wc.wspec.w_withheld));
                   ( "per_set",
                     `List
                       (List.map
                          (fun we ->
                            `Assoc
                              [
                                ("assumption_set", `String we.w_set.set_id);
                                ("full_records", status_json c (status_of we.w_full.verdict));
                                ("withheld", status_json c (status_of we.w_result.verdict));
                                ("visible_records", `List (List.map (fun r -> `String r.rec_id) we.w_input.record_specs));
                                ( "records_that_matter",
                                  `List
                                    (List.map
                                       (fun (r, s) ->
                                         `Assoc [ ("record", `String r.rec_id); ("without_it", status_json c s) ])
                                       we.w_dependence.record_effects) );
                                ("certificate", `String (we.w_cert_id ^ ".json"));
                              ])
                          wc.w_evals) );
                 ])
             r.withholdings) );
    ]

(* ------------------------------------------------------------------ *)
(* Expectations recorded in case files                                 *)

let check_expect ?reading c what (e : expectation) (st : string) (value : string option) =
  let ok_status = e.e_status = st in
  let ok_value = match e.e_value with None -> true | Some v -> value = Some v in
  let ok_reading = match e.e_reading with None -> true | Some r -> reading = Some r in
  if ok_status && ok_value && ok_reading then []
  else
    [
      Printf.sprintf "%s: %s expected %s%s, got %s%s" c.case_id what e.e_status
        (match e.e_value with Some v -> " " ^ v | None -> "")
        st
        (match value with Some v -> " " ^ v | None -> "");
    ]

let status_pair c = function
  | S_determined v -> ("determined", Some (answer_key c v))
  | S_underdetermined -> ("underdetermined", None)
  | S_inconsistent -> ("inconsistent", None)

let expectation_failures (r : case_report) : string list * int =
  let c = r.case in
  let checked = ref 0 in
  let tick l = incr checked; l in
  let claim_failures cl =
    let spec = cl.spec in
    let primary =
      match spec.q_expect with
      | None -> []
      | Some e ->
          tick
            (match (cl.outcome, cl.evaluations) with
            | Interpret.Settled _, ev :: _ ->
                let st, v = status_pair c (status_of ev.result.verdict) in
                let reading = Option.map (answer_key c) ev.result.record_reading in
                check_expect ?reading c (spec.q_id ^ " (primary set)") e st v
            | o, _ -> check_expect c spec.q_id e (Interpret.outcome_key o) None)
    in
    let per_set =
      List.concat_map
        (fun (sid, e) ->
          tick
            (match List.find_opt (fun ev -> ev.set.set_id = sid) cl.evaluations with
            | Some ev ->
                let st, v = status_pair c (status_of ev.result.verdict) in
                check_expect c (spec.q_id ^ " under " ^ sid) e st v
            | None -> [ Printf.sprintf "%s: %s has no evaluation under %s" c.case_id spec.q_id sid ]))
        spec.q_expect_sets
    in
    let fam =
      match spec.q_expect_family with
      | None -> []
      | Some k ->
          tick
            (match cl.family with
            | Some f when family_key f.fam_status = k -> []
            | Some f -> [ Printf.sprintf "%s: %s family expected %s, got %s" c.case_id spec.q_id k (family_key f.fam_status) ]
            | None -> [ Printf.sprintf "%s: %s has no family result" c.case_id spec.q_id ])
    in
    let interp =
      match spec.q_expect_interp with
      | None -> []
      | Some k ->
          let got = Interpret.outcome_key cl.outcome in
          tick (if got = k then [] else [ Printf.sprintf "%s: %s interpretation expected %s, got %s" c.case_id spec.q_id k got ])
    in
    primary @ per_set @ fam @ interp
  in
  let update_failures uc =
    let u = uc.uspec in
    let after =
      match (u.u_expect, uc.u_evals) with
      | Some e, ue :: _ ->
          let st, v = status_pair c (status_of ue.u_res.after.verdict) in
          tick (check_expect c (u.u_id ^ " after update") e st v)
      | Some _, [] -> tick [ Printf.sprintf "%s: update %s was not evaluated" c.case_id u.u_id ]
      | None, _ -> []
    in
    let ruled =
      match (u.u_expect_ruled_out_all, uc.u_evals) with
      | Some b, ue :: _ ->
          let got = ue.u_res.all_fail_new && ue.u_res.contrary_count > 0 in
          tick (if got = b then [] else [ Printf.sprintf "%s: update %s ruled-out-all expected %b, got %b" c.case_id u.u_id b got ])
      | _ -> []
    in
    after @ ruled
  in
  let withholding_failures wc =
    let w = wc.wspec in
    match (w.w_expect, wc.w_evals) with
    | Some e, we :: _ ->
        let st, v = status_pair c (status_of we.w_result.verdict) in
        tick (check_expect c (w.w_id ^ " with records withheld") e st v)
    | Some _, [] -> tick [ Printf.sprintf "%s: withholding %s was not evaluated" c.case_id w.w_id ]
    | None, _ -> []
  in
  let fails =
    List.concat_map claim_failures r.claims @ List.concat_map update_failures r.updates
    @ List.concat_map withholding_failures r.withholdings
  in
  (fails, !checked)
