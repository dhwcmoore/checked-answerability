(* The ledger demo renders precomputed results of the extracted checker. *)
open Ledger_domain
open Ledger_checked

let p = Printf.sprintf
let esc = Render.esc

let verdict = function
  | Determined (value, _) -> ("det", answer_text value)
  | Underdetermined _ -> ("und", "Underdetermined")
  | Inconsistent -> ("inc", "Inconsistent")

let step_label = function
  | Step_question _ -> "Full records"
  | Step_withholding w -> w.w_label

let question_id = function
  | Step_question q -> q.q_id
  | Step_withholding w -> w.w_question

let items render values =
  String.concat "" (List.map (fun value -> p "<li>%s</li>" (esc (render value))) values)

let witness c cr h =
  let answer = eval_q (to_records cr.cr_records) cr.cr_question h in
  p {|<div class="card"><strong>Answer in this history: %s</strong><p>%s</p></div>|}
    (esc (answer_text answer)) (esc (history_brief c h))

let possible_confirmations c cr =
  let candidates =
    match cr.cr_question with
    | QWithdrawal m -> [ WithdrawalConf (m, true); WithdrawalConf (m, false) ]
    | QDeposit m -> [ DepositConf (m, true); DepositConf (m, false) ]
    | QClosing m -> List.init 9 (fun i -> BalanceConf (m, 20 * (i + 1)))
    | QLatestStatement | QLatestConfirmation -> []
  in
  let records = to_records cr.cr_records in
  List.filter_map
    (fun record ->
      match run cr.cr_set.set_assumptions (records @ [ record ]) cr.cr_question with
      | Determined (value, _) ->
          let spec = { rec_id = ""; rec_record = record; rec_desc = "" } in
          Some (p "%s The answer would be %s." (record_text c spec) (answer_text value))
      | Underdetermined _ | Inconsistent -> None)
    candidates

let result c cr result =
  let kind, label = verdict result in
  let details =
    match result with
    | Determined (_, h) ->
        "<p>Every compatible history gives this answer. One example is shown below.</p>" ^ witness c cr h
    | Inconsistent ->
        "<p>No history in the declared ledger model fits all the supplied records and assumptions.</p>"
    | Underdetermined (a, b) ->
        let candidates = possible_confirmations c cr in
        p {|<p>Both histories fit the supplied records and assumptions, and they give different answers.</p>
<div class="grid2">%s%s</div><h3>What would settle it?</h3>%s|}
          (witness c cr a) (witness c cr b)
          (match candidates with
           | [] -> "<p>None of the candidate bank confirmations checked here would settle this question.</p>"
           | _ -> p "<p>Each entry below is a separate possible addition to the supplied records.</p><ul>%s</ul>"
                    (items Fun.id candidates))
  in
  let assumptions =
    match cr.cr_set.set_assumptions with
    | [] -> "<p>No additional assumptions.</p>"
    | values -> p "<ul>%s</ul>" (items assumption_text values)
  in
  p {|<section data-claim="%s"><h2>%s</h2><span class="verdict %s">%s</span>
<div class="grid2"><div><h3>Records supplied</h3><ul>%s</ul></div>
<div><h3>Assumptions</h3>%s</div></div>%s
<p><a href="certificates/%s.json">Download the certificate for this verdict</a></p></section>|}
    (esc cr.cr_id) (esc (question_gloss c cr.cr_question)) kind (esc label)
    (items (record_text c) cr.cr_records) assumptions details (esc cr.cr_id)

let index_card c =
  p {|<div class="card"><h2><a href="%s/index.html">%s</a></h2><p>%s</p></div>|}
    (esc c.case_id) (esc c.title) (esc c.summary)

let case_page c evaluated =
  let option value label = p {|<option value="%s">%s</option>|} (esc value) (esc label) in
  let question_options =
    c.questions
    |> List.filter_map (fun q -> Option.map (fun _ -> option q.q_id q.q_text) q.q_form)
    |> String.concat ""
  in
  let assumption_options =
    List.map
      (fun s -> p {|<option value="%s"%s>%s</option>|} (esc s.set_id)
          (if s.set_id = c.primary then " selected" else "") (esc s.set_label))
      c.sets
    |> String.concat ""
  in
  let variants, panels =
    List.split
      (List.map
         (fun (cr, checked) ->
           (p {|<option value="%s" data-question="%s" data-assumption="%s">%s</option>|}
              (esc cr.cr_id) (esc (question_id cr.cr_step)) (esc cr.cr_set.set_id)
              (esc (step_label cr.cr_step)),
            result c cr checked))
         evaluated)
  in
  p {|<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title>
<style>%s
.controls[hidden]{display:none}.controls{display:grid;gap:12px}.controls label{display:grid;gap:4px;font-weight:600}
.controls select{font:inherit;width:100%%;padding:8px;color:var(--ink);background:var(--card);border:1px solid var(--line);border-radius:6px}
</style></head><body><main>
<p class="eyebrow"><a href="../index.html">All cases</a> / Ledger</p>
<h1>%s</h1><p class="lede">See how the answer changes when you withhold a record or change an assumption.</p>
<details><summary>Ledger rules</summary><p>The account opens at £80, £100 or £120. Each month can contain at most one £20 deposit and one £20 withdrawal. The closing balance includes all transactions up to that month.</p>
<p>A carried-over balance gives the opening balance. A current statement gives the closing balance for its month. A copied statement gives the opening balance. Bank confirmations constrain the history only when they are reliable.</p></details>
<div class="card controls" id="controls" hidden>
<label>Question<select id="question">%s</select></label>
<label>Assumption set<select id="assumption">%s</select></label>
<label>Records<select id="variant"></select></label>
</div><template id="variants">%s</template>
<div id="results" aria-live="polite">%s</div>
<script>
const question = document.getElementById('question');
const assumption = document.getElementById('assumption');
const variant = document.getElementById('variant');
const options = Array.from(document.getElementById('variants').content.querySelectorAll('option'));
const panels = document.querySelectorAll('[data-claim]');
function show() {
  panels.forEach(panel => { panel.hidden = panel.dataset.claim !== variant.value; });
}
function update() {
  const previous = variant.selectedOptions[0]?.text;
  const matches = options.filter(option =>
    option.dataset.question === question.value && option.dataset.assumption === assumption.value);
  variant.replaceChildren(...matches.map(option => option.cloneNode(true)));
  const same = Array.from(variant.options).find(option => option.text === previous);
  if (same) variant.value = same.value;
  show();
}
question.addEventListener('change', update);
assumption.addEventListener('change', update);
variant.addEventListener('change', show);
update();
document.getElementById('controls').hidden = false;
</script></main></body></html>|}
    (esc c.title) Render.css (esc c.title) question_options assumption_options
    (String.concat "" variants) (String.concat "" panels)
