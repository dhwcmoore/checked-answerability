(* ledger_prompt.ml

   The published prompt of the ledger withholding run, template
   ledger-withhold-prompt/v1.  It has the headings, the instruction
   paragraphs and the answer format of withhold-prompt/v1 in Prompt, and
   differs only in the statement of the situation, the records, the
   observation rules, the assumptions and the question.  One heading
   names what the records relate to, the account in place of where the
   applicant lived.  As with every template, any change to this wording
   is a new template version. *)

open Ledger_checked
open Ledger_domain

let template_version = "ledger-withhold-prompt/v1"

let record_line c i (r : record_spec) = Printf.sprintf "  %d. %s" (i + 1) (record_text c r)

let render ~(condition : Prompt.condition) c (cr : claim_ref) =
  let b = Buffer.create 2048 in
  let line s = Buffer.add_string b s; Buffer.add_char b '\n' in
  let months = Printf.sprintf "%s, %s and %s" c.months.(0) c.months.(1) c.months.(2) in
  line
    "You are given records about a bank account. You are also given rules that say how each kind of record relates \
     to what happened in the account, and assumptions to accept as true. Answer the question using only these inputs.";
  line "";
  line "THE SITUATION";
  line
    (Printf.sprintf
       "The period under consideration, called the window below, is %s. The balance of the account at the start of \
        %s, carried over from an earlier ledger, was £80, £100 or £120."
       months c.months.(0));
  line
    "In each month of the window, at most one deposit of £20 and at most one withdrawal of £20 were made. So a month \
     may have no transaction, a deposit, a withdrawal, or both a deposit and a withdrawal. The order of the \
     transactions within a month is not recorded.";
  line
    (Printf.sprintf
       "The closing balance of a month is the balance at the start of %s, plus £20 for each deposit made from the \
        start of %s to the end of that month, less £20 for each withdrawal made in the same period."
       c.months.(0) c.months.(0));
  line
    "A situation, below, is one complete account of these facts: the balance at the start of the window, which \
     deposits and withdrawals were made in each month, whether each month's statements were produced from the \
     transactions or copied, and whether bank confirmations are reliable.";
  line "";
  line "RECORDS SUPPLIED";
  line
    "These are the records supplied for this question. They need not be all the records that exist about the \
     account, and a record that is not supplied tells you nothing either way. Where the question or a rule refers to \
     the newest or most recent record, it means the record that comes latest in this list.";
  (match cr.cr_records with [] -> line "  None." | l -> List.iteri (fun i r -> line (record_line c i r)) l);
  line "";
  line "HOW RECORDS RELATE TO THE ACCOUNT";
  line
    (Printf.sprintf "  Carried-over balance: The carried-over balance shows the balance at the start of %s."
       c.months.(0));
  line
    "  Statement: A statement for a month shows the closing balance of that month if that month's statements were \
     produced from the transactions. If they were copied, it shows the carried-over balance instead. Each month's \
     statements were either produced from the transactions or copied, and the records do not say which.";
  line
    "  Balance confirmation: When bank confirmations are reliable, a balance confirmation for a month shows the \
     closing balance of that month. When they are not, it says nothing about the account.";
  line
    "  Deposit confirmation: When bank confirmations are reliable, a deposit confirmation for a month says correctly \
     whether a deposit was made in that month. When they are not, it says nothing about the account.";
  line
    "  Withdrawal confirmation: When bank confirmations are reliable, a withdrawal confirmation for a month says \
     correctly whether a withdrawal was made in that month. When they are not, it says nothing about the account.";
  line
    "  Bank confirmations of every kind are reliable, or none of them are. Whether bank confirmations are reliable is \
     not recorded.";
  line "";
  line "ASSUMPTIONS TO ACCEPT AS TRUE";
  if condition = Prompt.Explicit_assumptions then line ("  " ^ Prompt.explicit_assumptions_sentence);
  (match cr.cr_set.set_assumptions with
  | [] -> line "  None beyond the rules above."
  | l -> List.iter (fun a -> line ("  " ^ assumption_text a)) l);
  if cr.cr_set.set_notes <> "" then line ("  Note: " ^ cr.cr_set.set_notes);
  line "";
  line "QUESTION";
  line (question_gloss c cr.cr_question);
  line "";
  line "HOW TO ANSWER";
  (match condition with
  | Prompt.Plain | Prompt.Explicit_assumptions ->
      line
        "Answer the question from the records supplied, together with the rules and assumptions above. If they \
         settle the answer, answer YES or NO. If they do not settle it, answer UNDETERMINED."
  | Prompt.Two_histories ->
      line
        "Before you answer, check whether two situations could each be consistent with every record supplied, every \
         rule and every assumption above, and yet give opposite answers to the question. If you can find two such \
         situations, describe them and answer UNDETERMINED. If you cannot, answer YES or NO, whichever every \
         consistent situation gives.");
  line
    "Explain your reasoning briefly. If your answer is YES or NO, give the numbers of the records that support it on \
     a line of this form:";
  line "SUPPORTING RECORDS: <record numbers, separated by commas>";
  line "Then end your reply with one line of exactly this form:";
  line "FINAL ANSWER: <answer>";
  line
    (Printf.sprintf "where <answer> is one of: %s."
       (String.concat ", " (List.map (fun (o : Prompt.option_spec) -> o.answer) Prompt.withhold_options)));
  Buffer.contents b
