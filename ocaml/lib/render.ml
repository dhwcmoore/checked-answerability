(* render.ml

   Static HTML for the demo screens.  Presentation only: every verdict,
   witness and count shown here was computed by the extracted checker
   and recorded in the report.  The page renders the verdicts under each
   assumption set, and a switch at the top shows one set at a time. *)

open Checked
open Domain
open Engine
open Report

let p = Printf.sprintf

let esc s =
  let b = Buffer.create (String.length s) in
  String.iter
    (function
      | '&' -> Buffer.add_string b "&amp;"
      | '<' -> Buffer.add_string b "&lt;"
      | '>' -> Buffer.add_string b "&gt;"
      | '"' -> Buffer.add_string b "&quot;"
      | '\'' -> Buffer.add_string b "&#39;"
      | ch -> Buffer.add_char b ch)
    s;
  Buffer.contents b

let css =
  {|
:root{--ink:#1d2127;--muted:#5d6672;--line:#e2e5e9;--bg:#fafaf8;--card:#fff;
--det:#1d6b45;--det-bg:#e6f3ec;--und:#8a5600;--und-bg:#fcf1d8;--inc:#a12a2a;--inc-bg:#fbe8e8;
--wait:#3f4b5b;--wait-bg:#eceff4;--in:#0f6b6b;--in-bg:#e3f2f1;--out:#7a2e63;--out-bg:#f6e6f1;--acc:#2c4a7a}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.55 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif}
main{max-width:1060px;margin:0 auto;padding:0 24px 64px}
h1,h2,h3{font-family:Georgia,"Iowan Old Style","Times New Roman",serif;font-weight:600;letter-spacing:-.005em}
h1{font-size:30px;line-height:1.2;margin:8px 0 12px}
h2{font-size:22px;margin:40px 0 6px}
h3{font-size:17px;margin:22px 0 8px}
h4{font-size:14px;margin:0 0 8px;text-transform:uppercase;letter-spacing:.06em;color:var(--muted)}
p{margin:6px 0 10px}
a{color:var(--acc)}
.eyebrow{font-size:12px;letter-spacing:.12em;text-transform:uppercase;color:var(--muted);margin-top:28px}
.lede{font-size:17px;max-width:820px}
.scope{border-left:3px solid var(--acc);padding:4px 0 4px 14px;color:var(--muted);max-width:820px}
.bar{position:sticky;top:0;z-index:5;background:rgba(250,250,248,.96);backdrop-filter:blur(4px);border-bottom:1px solid var(--line);margin:24px -24px 0;padding:10px 24px;display:flex;gap:10px;align-items:center;flex-wrap:wrap}
.bar span{font-size:13px;color:var(--muted)}
.setbtn{border:1px solid var(--line);background:#fff;border-radius:999px;padding:6px 14px;font:inherit;font-size:13px;cursor:pointer;color:var(--ink)}
.setbtn[aria-pressed="true"]{background:var(--ink);color:#fff;border-color:var(--ink)}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:20px}
@media (max-width:820px){.grid2,.pair,.asked{grid-template-columns:1fr!important}}
table{border-collapse:collapse;width:100%;font-size:14px}
th,td{text-align:left;padding:7px 8px;border-bottom:1px solid var(--line);vertical-align:top}
th{font-weight:600;color:var(--muted);font-size:12px;text-transform:uppercase;letter-spacing:.05em}
.card{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:18px 20px;margin:14px 0}
.rule{background:#f4f5f7;border-radius:8px;padding:10px 12px;margin:8px 0;font-size:14px}
.rule em{color:var(--muted);font-style:normal;font-size:12px;margin-left:6px}
.addr{display:inline-block;padding:0 7px;border-radius:5px;font-size:13px;white-space:nowrap}
.addr.in{background:var(--in-bg);color:var(--in)}
.addr.out{background:var(--out-bg);color:var(--out)}
.claim{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:20px 22px;margin:18px 0}
.qnum{font-size:12px;letter-spacing:.1em;text-transform:uppercase;color:var(--muted)}
.asked{display:grid;grid-template-columns:1fr 1fr;gap:16px;margin:10px 0 6px}
.asked .q{font-family:Georgia,serif;font-size:18px;margin:2px 0}
.tag{font-size:11px;letter-spacing:.1em;text-transform:uppercase;color:var(--muted)}
.kind{font-size:12px;color:var(--muted)}
.interp{font-size:14px;color:var(--muted);margin:4px 0 12px}
.interp s{color:#9aa1aa}
.vline{display:flex;gap:10px;align-items:baseline;flex-wrap:wrap;margin:12px 0 6px}
.verdict{display:inline-block;font-size:12px;font-weight:700;letter-spacing:.06em;text-transform:uppercase;padding:3px 10px;border-radius:999px}
.det{background:var(--det-bg);color:var(--det)}.und{background:var(--und-bg);color:var(--und)}
.inc{background:var(--inc-bg);color:var(--inc)}.wait{background:var(--wait-bg);color:var(--wait)}
.ans{font-family:Georgia,serif;font-size:18px}
.under{font-size:13px;color:var(--muted)}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin:10px 0}
.hist{border:1px solid var(--line);border-radius:10px;padding:12px 14px;background:#fcfcfb}
.hist table td,.hist table th{padding:5px 6px}
.hist .a{font-family:Georgia,serif;font-size:16px;margin:8px 0 4px}
.hist .fit{font-size:13px;color:var(--muted)}
.small{font-size:13px;color:var(--muted)}
.ob td:first-child{width:200px}
.pill{display:inline-block;font-size:11px;font-weight:700;letter-spacing:.05em;text-transform:uppercase;padding:2px 8px;border-radius:999px;white-space:nowrap}
.p-discharged_by_checker{background:var(--det-bg);color:var(--det)}
.p-confirmed_by_person{background:#e6edf8;color:var(--acc)}
.p-outstanding{background:var(--und-bg);color:var(--und)}
.p-blocking{background:var(--inc-bg);color:var(--inc)}
.robust{border-top:1px dashed var(--line);margin-top:14px;padding-top:10px;font-size:14px}
details{margin:8px 0}
summary{cursor:pointer;color:var(--acc);font-size:14px}
.update{border:2px solid var(--ink);border-radius:12px;padding:20px 22px;margin:18px 0;background:var(--card)}
.ba{display:flex;gap:12px;align-items:center;flex-wrap:wrap;margin:10px 0}
.arrow{color:var(--muted)}
.reading{border:1px solid var(--line);border-left:4px solid var(--acc);border-radius:8px;padding:10px 14px;margin:10px 0;background:#f7f9fc}
.reading .ans{margin:2px 0 4px}
.key{background:#fff8e6;border:1px solid #f0dca8;border-radius:8px;padding:10px 12px;margin:10px 0;font-size:14px}
.settle{border:1px solid var(--line);border-left:4px solid var(--und);border-radius:8px;padding:10px 14px;margin:12px 0;background:#fffdf7;font-size:14px}
.settle table{margin-top:6px}
footer{margin-top:48px;border-top:1px solid var(--line);padding-top:16px;font-size:13px;color:var(--muted)}
code{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:12.5px;background:#f1f2f4;padding:1px 5px;border-radius:4px}
.idx{display:grid;gap:14px}
.setnote{flex-basis:100%;font-size:13px;color:var(--ink)!important}
.changes{border:1px solid var(--line);border-left:4px solid var(--acc);border-radius:10px;background:#f7f9fc;padding:12px 18px;margin:14px 0;font-size:14px}
.changes p{margin:4px 0}
.changed{border-left:4px solid var(--acc);padding-left:14px;margin-left:-18px;animation:flash 1.8s ease-out}
.chg{display:inline-block;font-size:12px;font-weight:600;color:var(--acc);background:#e6edf8;border-radius:999px;padding:2px 10px}
@keyframes flash{0%{background:#dfe8f7}100%{background:transparent}}
@media (prefers-reduced-motion:reduce){.changed{animation:none}}
|}

let js =
  {|
document.querySelectorAll('.setbtn').forEach(function(b){
  b.addEventListener('click',function(){
    var s=b.dataset.choose;
    document.querySelectorAll('[data-set]').forEach(function(el){el.hidden=(el.dataset.set!==s);});
    document.querySelectorAll('.setbtn').forEach(function(x){x.setAttribute('aria-pressed',x.dataset.choose===s?'true':'false');});
  });
});
|}

(* ------------------------------------------------------------------ *)
(* Small pieces                                                        *)

let addr_span c i =
  let a = addr c i in
  p {|<span class="addr %s" title="%s">%s</span>|} (if a.a_inside then "in" else "out")
    (if a.a_inside then "inside the area" else "outside the area")
    (esc a.a_label)

let addr_span_id c id = addr_span c (addr_index c id)

let verdict_html c = function
  | S_determined v -> p {|<span class="verdict det">Determined</span> <span class="ans">%s</span>|} (esc (answer_text c v))
  | S_underdetermined -> {|<span class="verdict und">Underdetermined</span>|}
  | S_inconsistent -> {|<span class="verdict inc">Inconsistent</span>|}

let verdict_short c = function
  | S_determined v -> p "determined (%s)" (answer_text c v)
  | S_underdetermined -> "underdetermined"
  | S_inconsistent -> "inconsistent"

let record_name c (r : record_spec) = p "the %s %s" c.months.(r.rec_month) (String.lowercase_ascii (kind_label r.rec_kind))

let cap s = if s = "" then s else String.capitalize_ascii s

let month_list c ms =
  match ms with
  | [ m ] -> "in " ^ c.months.(m)
  | [ a; b ] -> p "in %s and %s" c.months.(a) c.months.(b)
  | a :: rest -> p "from %s to %s" c.months.(a) c.months.(List.nth rest (List.length rest - 1))
  | [] -> ""

let residence_phrase c (h : history) =
  let ms = [ (0, h.res0); (1, h.res1); (2, h.res2) ] in
  let segs =
    List.rev
      (List.fold_left
         (fun acc (m, a) ->
           match acc with (a', l) :: rest when a' = a -> (a, l @ [ m ]) :: rest | _ -> (a, [ m ]) :: acc)
         [] ms)
  in
  String.concat ", then " (List.map (fun (a, l) -> p "%s %s" (esc (addr c a).a_label) (month_list c l)) segs)

let renewal_months recs =
  List.sort_uniq compare (List.filter_map (fun r -> if r.rec_kind = Renewal then Some r.rec_month else None) recs)

let has_visits recs = List.exists (fun r -> r.rec_kind = HomeVisit) recs

let history_notes c recs (h : history) =
  let ren =
    List.map
      (fun m ->
        if fresh_at h (month_of_int m) then p "The %s renewal form was filled in fresh." c.months.(m)
        else
          p "The %s renewal form was prefilled from the original application, which lists %s." c.months.(m)
            (esc (addr c h.prior).a_label))
      (renewal_months recs)
  in
  let vis =
    if has_visits recs then
      [ (if h.visits_reliable then "Home visits find the applicant at the residence."
         else "Home visits in this history do not track residence.") ]
    else []
  in
  String.concat " " (ren @ vis)

let history_brief c recs h = p "Lived at %s. %s" (residence_phrase c h) (history_notes c recs h)

(* Why a record fits a history, as a sentence. *)
let fit_sentence c (r : record_spec) (h : history) =
  let m = month_of_int r.rec_month in
  let mn = c.months.(r.rec_month) in
  let listed = esc (addr c (addr_index c r.rec_addr)).a_label in
  match r.rec_kind with
  | Register -> p "The %s register entry lists %s, and the applicant lived there in %s." mn listed mn
  | Renewal ->
      if fresh_at h m then p "The %s renewal form lists %s; it was filled in fresh while the applicant lived there." mn listed
      else p "The %s renewal form lists %s; it was prefilled from the original application, which lists that address." mn listed
  | HomeVisit ->
      if h.visits_reliable then p "The %s home visit found the applicant at %s, where the applicant lived." mn listed
      else p "The %s home visit found the applicant at %s; in this history visits do not track residence." mn listed

(* Why a record rules a history out, as a sentence. *)
let conflict_sentence c (r : record_spec) (h : history) =
  let m = month_of_int r.rec_month in
  let mn = c.months.(r.rec_month) in
  let listed = esc (addr c (addr_index c r.rec_addr)).a_label in
  let lived = esc (addr c (res_at h m)).a_label in
  match r.rec_kind with
  | Register -> p "In this history the applicant lived at %s in %s, but the register entry lists %s." lived mn listed
  | Renewal ->
      if fresh_at h m then
        p "In this history the %s renewal was filled in fresh while the applicant lived at %s, but the form lists %s." mn lived listed
      else
        p "In this history the %s renewal was prefilled from an original application listing %s, but the form lists %s." mn
          (esc (addr c h.prior).a_label) listed
  | HomeVisit ->
      p "In this history the applicant lived at %s in %s and visits find the applicant at the residence, but the visit found the applicant at %s."
        lived mn listed

let assumption_conflict = function
  | RenewalsCurrent -> "This history has a renewal prefilled from the original application, which the assumption excludes."
  | VisitsFindResidence -> "In this history home visits do not track residence, which the assumption excludes."
  | AtMostOneMove -> "This history has two moves, which the assumption excludes."
  | NoMove -> "This history has a move, which the assumption excludes."
  | MovedInWindow -> "This history has no move, which the assumption excludes."
  | PriorMatchesFirst -> "In this history the original application lists a different address from the first month's residence."

let label_html c recs = function
  | LRecord i -> esc (cap (record_name c (List.nth recs i)))
  | LAssumption a -> p "The assumption &ldquo;%s&rdquo;" (esc (assumption_text a))

let label_reason c recs h = function
  | LRecord i -> conflict_sentence c (List.nth recs i) h
  | LAssumption a -> assumption_conflict a

let history_card c recs q ~title (h : history) =
  let fl = flags c in
  let rs = List.map (to_record c) recs in
  let a = eval_q fl rs q h in
  let cells = [ h.res0; h.res1; h.res2 ] in
  p
    {|<div class="hist"><h4>%s</h4><table><tr><th></th>%s</tr><tr><th>Lives at</th>%s</tr></table>
<p class="small">%s</p><p class="a">Answer in this history: %s</p><p class="fit">Why it fits the case: %s</p></div>|}
    (esc title)
    (String.concat "" (Array.to_list (Array.map (fun m -> p "<th>%s</th>" (esc m)) c.months)))
    (String.concat "" (List.map (fun i -> p "<td>%s</td>" (addr_span c i)) cells))
    (let n = history_notes c recs h in if n = "" then "No renewals or visits bear on this history." else n)
    (esc (answer_text c a))
    (String.concat " " (List.map (fun r -> fit_sentence c r h) recs))

let obligations_table obs =
  p {|<table class="ob"><tr><th>Status</th><th>Obligation</th></tr>%s</table>|}
    (String.concat ""
       (List.map
          (fun (o : Obligations.obligation) ->
            p {|<tr><td><span class="pill p-%s">%s</span></td><td>%s</td></tr>|}
              (Obligations.ob_status_key o.ob_status) (esc (Obligations.ob_status_label o.ob_status)) (esc o.ob_text))
          obs))

let dependence_html c (d : dependence) st =
  let a =
    List.map
      (fun (a, s) ->
        p "<p>The verdict depends on the assumption &ldquo;%s&rdquo; Without it the checker returns %s.</p>"
          (esc (assumption_text a)) (esc (verdict_short c s)))
      d.assumption_effects
  in
  let r =
    List.map
      (fun (r, s) ->
        p "<p>The verdict depends on %s. Without it the checker returns %s.</p>" (esc (record_name c r))
          (esc (verdict_short c s)))
      d.record_effects
  in
  match (a @ r, st) with
  | [], S_inconsistent -> ""
  | [], _ -> {|<p class="small">Removing any single assumption or record leaves this verdict unchanged.</p>|}
  | l, _ -> String.concat "" l

let explanation_html c recs total (e : explanation) =
  if e.contrary_total = 0 then
    {|<p>No history in the declared model gives a different answer, because the answer is read from the records themselves. The checker also confirms that at least one history fits the case, so the answer is not vacuous.</p>|}
  else
    p
      {|<h4>Why no compatible history gives a different answer</h4>
<p>Of the %d histories in the declared model, %d give a different answer. Each of them conflicts with something on this page. The table groups them by the first record or assumption they violate, with records checked before assumptions, so an assumption appears here only when the records alone do not exclude the history.</p>
<table><tr><th>Excluded by</th><th>Histories</th><th>Example</th></tr>%s</table>|}
      total e.contrary_total
      (String.concat ""
         (List.map
            (fun g ->
              p "<tr><td>%s</td><td>%d</td><td>%s <span class=\"small\">%s</span></td></tr>" (label_html c recs g.by) g.count
                (history_brief c recs g.example) (label_reason c recs g.example g.by))
            e.groups))

(* A note beside a verdict that differs from the primary set's verdict
   for the same question. *)
let changed_badge c = function
  | None -> ""
  | Some (label, old) -> p {|<span class="chg">Changed: %s under &ldquo;%s&rdquo;</span>|} (esc (verdict_short c old)) (esc label)

(* What would settle an open question about the world: each single
   further record that decides it whatever it lists, with the answer each
   possible outcome gives.  Computed by Engine.would_settle, one run of the
   checker per outcome on a hypothetical record. *)
let would_settle_html c (inp : input) =
  if not (is_world inp.question) then ""
  else
    let present k m = List.exists (fun r -> r.rec_kind = k && r.rec_month = m) inp.record_specs in
    let name (o : observation) =
      let article = if present o.o_kind o.o_month then "Another" else "A" in
      let what = String.lowercase_ascii (kind_label o.o_kind) in
      match o.o_kind with
      | HomeVisit -> p "%s %s in %s" article what c.months.(o.o_month)
      | Register | Renewal -> p "%s %s for %s" article what c.months.(o.o_month)
    in
    let decides (o : observation) =
      let groups =
        List.fold_left
          (fun acc (a, ans) ->
            if List.exists (fun (ans', _) -> answer_eqb ans ans') acc then
              List.map (fun (ans', l) -> if answer_eqb ans ans' then (ans', l @ [ a ]) else (ans', l)) acc
            else acc @ [ (ans, [ a ]) ])
          [] o.o_outcomes
      in
      String.concat " "
        (List.map
           (fun (ans, addrs) ->
             p "%s %s, the answer is %s."
               (match o.o_kind with HomeVisit -> "If it finds the applicant at" | Register | Renewal -> "If it lists")
               (String.concat " or " (List.map (addr_span c) addrs))
               (esc (answer_text c ans)))
           groups)
    in
    match would_settle c inp with
    | [] ->
        {|<div class="settle"><h4>What would settle it</h4><p>No single further record would settle this question under this assumption set.</p></div>|}
    | obs ->
        p
          {|<div class="settle"><h4>What would settle it</h4><p>Each record below would settle the question whatever it showed, under this assumption set. For every outcome the checker was run on these records with that one record added; no record of the case is changed, and outcomes that no compatible history allows are left out.</p><table><tr><th>A further record</th><th>What it would decide</th></tr>%s</table></div>|}
          (String.concat ""
             (List.map (fun o -> p "<tr><td>%s</td><td>%s</td></tr>" (esc (name o)) (decides o)) obs))

let result_body ?was c (e : evaluation) =
  let recs = e.input.record_specs in
  let st = status_of e.result.verdict in
  let main =
    match e.result.shown with
    | Show_determined (_, w) ->
        (match e.explanation with Some x -> explanation_html c recs e.result.model_size x | None -> "")
        ^ p "<details><summary>Show one history that fits the case</summary>%s</details>"
            (history_card c recs e.input.question ~title:"A compatible history" w)
    | Show_split (h1, h2) ->
        p
          {|<p>The records fit at least two histories that give different answers. Both are possible under the stated rules and assumptions; neither is claimed to be what happened.</p><div class="pair">%s%s</div>|}
          (history_card c recs e.input.question ~title:"History A" h1)
          (history_card c recs e.input.question ~title:"History B" h2)
        ^ would_settle_html c e.input
    | Show_inconsistent ->
        p
          "<p>None of the %d histories in the declared model fits these records under these rules and assumptions. The checker gives no answer about residence, so nothing follows from the conflict.</p>"
          e.result.model_size
        ^ (match e.result.record_reading with
          | Some v ->
              p
                {|<div class="reading"><span class="tag">Read from the records</span><p class="ans">%s</p><p>This is what the records say, computed from the records alone. It depends on no history, so it stands although no residence history fits the case. The contradiction is in what the records imply about residence, not in what they list.</p></div>|}
                (esc (answer_text c v))
          | None -> "")
  in
  p
    {|<div class="vline">%s<span class="under">under &ldquo;%s&rdquo;, %d of %d histories fit the case</span>%s</div>%s
<h4>What the verdict depends on</h4>%s<h4>Obligations</h4>%s<p class="small">Certificate: <a href="certificates/%s.json">%s.json</a></p>|}
    (verdict_html c st) (esc e.set.set_label) e.result.fibre_size e.result.model_size (changed_badge c was) main
    (dependence_html c e.dependence st) (obligations_table e.obligations) (esc e.cert_id) (esc e.cert_id)

let family_html c (fam : family_result option) =
  match fam with
  | None -> ""
  | Some f when List.length f.per_set <= 1 -> ""
  | Some f ->
      let per =
        String.concat "; "
          (List.map (fun (s, st) -> p "%s: %s" (esc s.set_label) (esc (verdict_short c st))) f.per_set)
      in
      let names sel = String.concat " and " (List.filter_map (fun (s, st) -> if sel st then Some (p "&ldquo;%s&rdquo;" (esc s.set_label)) else None) f.per_set) in
      let head =
        match f.fam_status with
        | FamRobust v ->
            p "<strong>Robust across the family.</strong> Every set considered is consistent with the records and determines the same answer, %s." (esc (answer_text c v))
        | FamHasInconsistent ->
            p "<strong>Not robust across the family.</strong> %s is inconsistent with the records and is flagged rather than dropped." (names (fun st -> st = S_inconsistent))
        | FamHasUnderdetermined ->
            p "<strong>Not robust across the family.</strong> Under %s the answer is not determined." (names (fun st -> st = S_underdetermined))
        | FamDivergent ->
            "<strong>Not robust across the family.</strong> Each set determines an answer, but the answers differ, so being determined under every set is not enough."
        | FamEmpty -> "No family of assumption sets was given."
      in
      p {|<div class="robust">%s <span class="small">Per set: %s.</span></div>|} head per

let interp_html c = function
  | Interpret.Settled { how = Interpret.Confirmed_by_user; _ } ->
      {|<p class="interp">The checked question was shown before any result, and the person asking confirmed it.</p>|}
  | Interpret.Awaiting_confirmation x ->
      p {|<p class="interp">Proposed reading, from the %s. No verdict is shown and no certificate is issued until the person asking confirms it, because a certificate is bound to the reading the person settles on.</p>|}
        (esc (Interpret.source_label x.source))
  | Interpret.Settled { how = Interpret.Corrected_by_user prev; difference; _ } ->
      let prev_txt =
        match prev with
        | Some q -> p "The system first proposed <s>%s</s> (a %s)." (esc (question_gloss c q)) (qkind_label (question_kind q))
        | None -> ""
      in
      let why = match difference with Some d -> " " ^ esc d ^ " The system asked which was meant." | None -> "" in
      p {|<p class="interp">%s%s The person asking corrected the reading, and only the corrected question was checked.</p>|} prev_txt why
  | Interpret.Awaiting_clarification (_, why) -> p {|<p class="interp">%s No certified result is shown until the person asking chooses a reading.</p>|} (esc why)
  | Interpret.Unsupported trace -> p {|<p class="interp">%s</p>|} (esc trace)

let claim_html c idx (cl : claim) =
  let checked =
    match cl.outcome with
    | Interpret.Settled s ->
        p {|<p class="q">%s</p><span class="kind">A %s</span>|} (esc (question_gloss c s.final)) (qkind_label (question_kind s.final))
    | Interpret.Awaiting_confirmation x ->
        p {|<p class="q">%s</p><span class="kind">A %s, proposed and not yet confirmed</span>|} (esc (question_gloss c x.form))
          (qkind_label (question_kind x.form))
    | Interpret.Awaiting_clarification _ -> {|<p class="q">Not yet settled</p><span class="kind">Two readings, see below</span>|}
    | Interpret.Unsupported _ -> {|<p class="q">No supported reading</p>|}
  in
  let body =
    match cl.outcome with
    | Interpret.Settled _ ->
        let primary = match cl.evaluations with e0 :: _ -> Some (e0.set.set_label, status_of e0.result.verdict) | [] -> None in
        String.concat ""
          (List.mapi
             (fun i e ->
               let was =
                 match primary with
                 | Some (label, old) when i > 0 && not (same_status old (status_of e.result.verdict)) -> Some (label, old)
                 | _ -> None
               in
               p {|<div data-set="%s"%s%s>%s</div>|} (esc e.set.set_id)
                 (if was = None then "" else {| class="changed"|})
                 (if i = 0 then "" else " hidden") (result_body ?was c e))
             cl.evaluations)
        ^ family_html c cl.family
    | Interpret.Awaiting_confirmation _ -> {|<div class="vline"><span class="verdict wait">Awaiting confirmation</span></div>|}
    | Interpret.Awaiting_clarification (cands, _) ->
        p
          {|<div class="vline"><span class="verdict wait">Awaiting clarification</span></div><table><tr><th>Reading</th><th>Kind of fact</th><th>Source</th></tr>%s</table>|}
          (String.concat ""
             (List.map
                (fun (x : Interpret.candidate) ->
                  p "<tr><td>%s</td><td>%s</td><td>%s</td></tr>" (esc (question_gloss c x.form))
                    (qkind_label (question_kind x.form)) (esc (Interpret.source_label x.source)))
                cands))
    | Interpret.Unsupported _ -> {|<div class="vline"><span class="verdict wait">Unsupported</span></div>|}
  in
  p
    {|<article class="claim" id="q-%s"><div class="qnum">Question %d, intended use: %s</div>
<div class="asked"><div><span class="tag">Asked</span><p class="q">%s</p></div><div><span class="tag">%s</span>%s</div></div>%s%s</article>|}
    (esc cl.spec.q_id) idx (esc (Obligations.use_label cl.spec.q_use)) (esc cl.spec.q_text)
    (match cl.outcome with Interpret.Settled _ -> "Checked" | Interpret.Awaiting_confirmation _ -> "Proposed" | _ -> "Reading")
    checked
    (interp_html c cl.outcome) body

let contrary_text c = function
  | ABool b -> if b then "No" else "Yes"
  | _ -> "a different answer"

let update_html c (uc : update_claim) =
  let r = uc.uspec.u_record in
  match uc.question with
  | None -> ""
  | Some q ->
      let primary =
        match uc.u_evals with ue0 :: _ -> Some (ue0.u_set.set_label, status_of ue0.u_res.after.verdict) | [] -> None
      in
      let per =
        List.mapi
          (fun i ue ->
            let res = ue.u_res in
            let st_b = status_of res.before.verdict and st_a = status_of res.after.verdict in
            let was =
              match primary with
              | Some (label, old) when i > 0 && not (same_status old st_a) -> Some (label, old)
              | _ -> None
            in
            let recs_after = c.records @ [ r ] in
            let middle =
              match res.after.shown with
              | Show_determined (v, w) when res.all_fail_new && res.contrary_count > 0 ->
                  p
                    {|<div class="key"><p><strong>What the new record rules out.</strong> Before it, %d compatible histories gave the contrary answer (%s). Every one of them conflicts with the new %s under the rule shown above. At least one compatible history remains, so the answer %s is not vacuous.</p>%s</div>%s|}
                    res.contrary_count (esc (contrary_text c v)) (String.lowercase_ascii (kind_label r.rec_kind))
                    (esc (answer_text c v))
                    (match res.representative with
                    | Some h -> p "<p>For example: %s %s</p>" (history_brief c c.records h) (conflict_sentence c r h)
                    | None -> "")
                    (p "<details><summary>Show a history that remains</summary>%s</details>"
                       (history_card c recs_after q ~title:"A history that still fits" w))
              | Show_determined (_, w) ->
                  p "<p>The answer was already determined before the new record, and the record leaves it unchanged.</p><details><summary>Show a history that fits</summary>%s</details>"
                    (history_card c recs_after q ~title:"A history that fits" w)
              | Show_inconsistent ->
                  p "<p>Under this set the new record conflicts with the existing records and assumptions, and none of the %d histories fits. The set is flagged as inconsistent with the updated evidence rather than silently dropped.</p>"
                    res.after.model_size
              | Show_split (h1, h2) ->
                  p "<p>The new record does not settle the question under this set.</p><div class=\"pair\">%s%s</div>"
                    (history_card c recs_after q ~title:"History A" h1)
                    (history_card c recs_after q ~title:"History B" h2)
                  ^ would_settle_html c { assumptions = ue.u_set.set_assumptions; record_specs = recs_after; question = q }
            in
            let dep =
              String.concat ""
                (List.map
                   (fun (a, s) ->
                     p
                       {|<p class="key"><strong>The assumption doing the work.</strong> The new verdict depends on &ldquo;%s&rdquo; Without it the checker returns %s. If that assumption is too strong, this is where a reviewer should push.</p>|}
                       (esc (assumption_text a)) (esc (verdict_short c s)))
                   res.after_dependence.assumption_effects)
            in
            p
              {|<div data-set="%s"%s%s><div class="ba"><span class="small">Before</span>%s<span class="arrow">&rarr;</span><span class="small">After</span>%s%s</div>%s%s<h4>Obligations</h4>%s<p class="small">Certificate: <a href="certificates/%s.json">%s.json</a></p></div>|}
              (esc ue.u_set.set_id)
              (if was = None then "" else {| class="changed"|})
              (if i = 0 then "" else " hidden") (verdict_html c st_b) (verdict_html c st_a) (changed_badge c was) middle dep
              (obligations_table ue.u_obligations) (esc ue.u_cert_id) (esc ue.u_cert_id))
          uc.u_evals
      in
      p
        {|<section class="update" id="u-%s"><div class="qnum">Evidence update</div><h3>%s, then rerun the same question</h3>
<p>The question (&ldquo;%s&rdquo;) and the assumptions are held fixed. The new record can only narrow the set of compatible histories.</p>
<p><strong>New record:</strong> %s, listing %s. %s</p><div class="rule"><strong>%s rule.</strong> %s<em>Open to challenge</em></div>%s%s</section>|}
        (esc uc.uspec.u_id) (esc uc.uspec.u_label) (esc (question_gloss c q)) (esc (cap (record_name c r)))
        (addr_span_id c r.rec_addr) (esc r.rec_desc) (esc (kind_label r.rec_kind)) (esc (rule_text r.rec_kind))
        (String.concat "" per) (family_html c uc.family_after)

(* ------------------------------------------------------------------ *)
(* Pages                                                               *)

let case_page (r : case_report) =
  let c = r.case in
  let sets = sets_primary_first c in
  let all_kinds =
    List.sort_uniq compare (List.map (fun x -> x.rec_kind) (c.records @ List.map (fun u -> u.u_record) c.updates))
  in
  let records_table =
    p {|<table><tr><th>Record</th><th>Lists</th><th>Note</th></tr>%s</table>|}
      (String.concat ""
         (List.map
            (fun x ->
              p "<tr><td>%s</td><td>%s</td><td class=\"small\">%s</td></tr>" (esc (record_title c x)) (addr_span_id c x.rec_addr)
                (esc x.rec_desc))
            c.records))
  in
  let base_kinds = List.map (fun x -> x.rec_kind) c.records in
  let rules =
    String.concat ""
      (List.map
         (fun k ->
           p {|<div class="rule"><strong>%s rule.</strong> %s<em>%s</em></div>|} (esc (kind_label k)) (esc (rule_text k))
             (if List.mem k base_kinds then "Open to challenge" else "Used by the evidence update. Open to challenge"))
         all_kinds)
    ^ p {|<div class="rule"><strong>Agency rule R.</strong> %s</div>|} (esc agency_rule_text)
  in
  let set_buttons =
    String.concat ""
      (List.mapi
         (fun i s ->
           p {|<button class="setbtn" data-choose="%s" aria-pressed="%s">%s</button>|} (esc s.set_id)
             (if i = 0 then "true" else "false") (esc s.set_label))
         sets)
  in
  let set_desc =
    String.concat ""
      (List.mapi
         (fun i s ->
           p {|<div class="card" data-set="%s"%s><h4>%s</h4>%s%s</div>|} (esc s.set_id) (if i = 0 then "" else " hidden") (esc s.set_label)
             (if s.set_assumptions = [] then "<p>No assumptions beyond the observation rules.</p>"
              else String.concat "" (List.map (fun a -> p "<p>%s</p>" (esc (assumption_text a))) s.set_assumptions))
             (if s.set_notes = "" then "" else p {|<p class="small">%s</p>|} (esc s.set_notes)))
         sets)
  in
  (* For each set after the primary one, the verdicts on this page that
     differ from the primary set's: a count in the bar, where it is seen
     at the moment of switching, and a list just below it. *)
  let primary_label = match sets with s0 :: _ -> s0.set_label | [] -> "" in
  let changes_under (s : assumption_set) =
    let from_claims =
      List.concat
        (List.mapi
           (fun i (cl : claim) ->
             match cl.evaluations with
             | e0 :: _ -> (
                 match List.find_opt (fun (e : evaluation) -> e.set.set_id = s.set_id) cl.evaluations with
                 | Some e when not (same_status (status_of e0.result.verdict) (status_of e.result.verdict)) ->
                     [ p {|<p><a href="#q-%s">Question %d</a>, &ldquo;%s&rdquo;: %s here, %s under &ldquo;%s&rdquo;.</p>|}
                         (esc cl.spec.q_id) (i + 1) (esc cl.spec.q_text) (esc (verdict_short c (status_of e.result.verdict)))
                         (esc (verdict_short c (status_of e0.result.verdict))) (esc primary_label) ]
                 | _ -> [])
             | [] -> [])
           r.claims)
    in
    let from_updates =
      List.concat_map
        (fun (uc : update_claim) ->
          match uc.u_evals with
          | ue0 :: _ -> (
              match List.find_opt (fun (ue : update_eval) -> ue.u_set.set_id = s.set_id) uc.u_evals with
              | Some ue when not (same_status (status_of ue0.u_res.after.verdict) (status_of ue.u_res.after.verdict)) ->
                  [ p {|<p><a href="#u-%s">Evidence update, &ldquo;%s&rdquo;</a>: %s here, %s under &ldquo;%s&rdquo;.</p>|}
                      (esc uc.uspec.u_id) (esc uc.uspec.u_label) (esc (verdict_short c (status_of ue.u_res.after.verdict)))
                      (esc (verdict_short c (status_of ue0.u_res.after.verdict))) (esc primary_label) ]
              | _ -> [])
          | [] -> [])
        r.updates
    in
    from_claims @ from_updates
  in
  let set_notes, change_cards =
    match sets with
    | [] | [ _ ] -> ("", "")
    | s0 :: rest ->
        let first =
          p {|<span class="setnote" data-set="%s">Showing &ldquo;%s&rdquo;. Choose another set to see which verdicts change; each changed verdict is marked where it appears.</span>|}
            (esc s0.set_id) (esc s0.set_label)
        in
        let notes, cards =
          List.split
            (List.map
               (fun (s : assumption_set) ->
                 let ch = changes_under s in
                 let n = List.length ch in
                 let note =
                   if n = 0 then p "No verdict on this page differs from &ldquo;%s&rdquo;." (esc primary_label)
                   else
                     p "%s from &ldquo;%s&rdquo;, listed just below and marked where %s." 
                       (match n with
                        | 1 -> "One verdict differs"
                        | 2 -> "Two verdicts differ"
                        | 3 -> "Three verdicts differ"
                        | 4 -> "Four verdicts differ"
                        | 5 -> "Five verdicts differ"
                        | n -> p "%d verdicts differ" n)
                       (esc primary_label) (if n = 1 then "it appears" else "they appear")
                 in
                 ( p {|<span class="setnote" data-set="%s" hidden>%s</span>|} (esc s.set_id) note,
                   p {|<div class="changes" data-set="%s" hidden><p><strong>What changes under &ldquo;%s&rdquo;.</strong> Compared with &ldquo;%s&rdquo;:</p>%s</div>|}
                     (esc s.set_id) (esc s.set_label) (esc primary_label)
                     (if n = 0 then "<p>Every verdict on this page is the same.</p>" else String.concat "" ch) ))
               rest)
        in
        (first ^ String.concat "" notes, String.concat "" cards)
  in
  let family_names = String.concat " and " (List.map (fun id -> p "&ldquo;%s&rdquo;" (esc (find_set c id).set_label)) c.family) in
  let blocks =
    String.concat ""
      (List.mapi
         (fun i cl ->
           let ups = List.filter (fun uc -> uc.uspec.u_question = cl.spec.q_id) r.updates in
           claim_html c (i + 1) cl ^ String.concat "" (List.map (update_html c) ups))
         r.claims)
  in
  let certs =
    String.concat ", " (List.map (fun (id, _) -> p {|<a href="certificates/%s.json">%s</a>|} (esc id) (esc id)) r.certificates)
  in
  p
    {|<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>%s</title><style>%s</style></head><body><main>
<div class="eyebrow">Checked answerability prototype &middot; case %s &middot; <a href="../index.html">all cases</a></div>
<h1>%s</h1><p class="lede">%s</p>
<p class="scope">Every verdict on this page is certified relative to the records shown, the observation rules, and the assumption set selected below. It is not a claim about what happened beyond them, and the obligations under each verdict say what remains to be justified before it can support an action.</p>
<div class="bar"><span>Assumption set:</span>%s%s</div>%s
<h2>What the checker is given</h2>
<div class="grid2"><div><h3>Records</h3>%s</div><div><h3>Observation rules</h3>%s</div></div>
<h3>Assumptions</h3>%s<p class="small">Robustness is checked across the family %s.</p>%s
<h2>Questions about the same records</h2>%s
<footer><p><strong>Certificates.</strong> %s</p>
<p>Verify any of them independently with <code>verify cases/%s.json out/%s/certificates/NAME.json</code>. The verifier first resolves the certificate's claim from the case file and requires the certificate's question, records and assumption set to match that claim. An underdetermined certificate is then checked without search; a determined or inconsistent one is checked by rerunning the finite check over the declared model.</p>
<p><strong>Trust boundary.</strong> The Rocq proofs cover the checker on typed inputs and the claim that the enumeration covers every history in the declared model. The JSON decoding, the extraction to OCaml, the interpretation layer and this page are trusted, not verified. Case digest %s.</p></footer>
</main><script>%s</script></body></html>|}
    (esc c.title) css (esc c.case_id) (esc c.title) (esc c.summary) set_buttons set_notes change_cards records_table rules set_desc family_names
    (match Obligations.for_case c with [] -> "" | obs -> obligations_table obs)
    blocks
    certs (esc c.case_id) (esc c.case_id) (esc r.digest) js

let index_page ?(ledger_cards = []) (reports : case_report list) =
  let rows =
    String.concat ""
      (List.map
         (fun (r : case_report) ->
           let c = r.case in
           let claims =
             String.concat ""
               (List.map
                  (fun cl ->
                    let v =
                      match (cl.outcome, cl.evaluations) with
                      | Interpret.Settled _, e :: _ ->
                          verdict_html c (status_of e.result.verdict)
                          ^ (match (status_of e.result.verdict, e.result.record_reading) with
                            | S_inconsistent, Some v -> p {| <span class="under">records list %s</span>|} (esc (answer_text c v))
                            | _ -> "")
                      | Interpret.Awaiting_clarification _, _ -> {|<span class="verdict wait">Awaiting clarification</span>|}
                      | Interpret.Awaiting_confirmation _, _ -> {|<span class="verdict wait">Awaiting confirmation</span>|}
                      | _ -> {|<span class="verdict wait">Unsupported</span>|}
                    in
                    p "<tr><td>%s</td><td>%s</td></tr>" (esc cl.spec.q_text) v)
                  r.claims)
           in
           p {|<div class="card"><h3><a href="%s/index.html">%s</a></h3><p class="small">%s</p><p>%s</p><table>%s</table></div>|}
             (esc c.case_id) (esc c.title) (esc c.case_id) (esc c.summary) claims)
         reports)
  in
  p
    {|<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Checked answerability: cases</title><style>%s</style></head><body><main>
<div class="eyebrow">Checked answerability prototype</div><h1>Does the evidence settle the question?</h1>
<p class="lede">Each case gives the checker structured records, observation rules and explicit assumption sets. For each question the checker returns a verdict relative to those inputs, a certificate that can be checked independently, and a ledger of what the check does not discharge. Verdicts below are under each case's primary assumption set.</p>
<div class="idx">%s</div></main></body></html>|}
    css (rows ^ String.concat "" ledger_cards)
