(* Ledger.v

   The declared model for the ledger reconciliation cases, the second
   instance of Answerability.v.  The design is fixed in
   experiments/LEDGER.md, and experiments/ledger_design_check.py
   enumerates the same model independently in Python.

   An account is followed for three months, named by the display layer.
   A history fixes the opening balance carried over from the earlier
   ledger (80, 100 or 120), whether a deposit of 20 and whether a
   withdrawal of 20 was made in each month, whether each month's
   statements were produced from the transactions (fresh) or repeat the
   carried-over balance (copied), and whether bank confirmations are
   reliable.  The order of transactions within a month is not recorded.

   The closing balance of a month is the opening balance, plus 20 for
   each deposit up to and including that month, less 20 for each
   withdrawal.  Balances are natural numbers; the lowest opening balance
   in the model, 80, exceeds the most that can be withdrawn, 60, so the
   subtraction never truncates on a history in the model.

   This file proves that the enumeration covers every history in the
   declared model (enum_complete) and lists nothing outside it
   (enum_sound), then instantiates the generic theorems of
   Answerability.v for the ledger checker, as Residency.v does for
   residency.  Answerability.v is not changed. *)

From Coq Require Import List Bool Arith Lia.
Import ListNotations.
Require Import CheckedAnswerability.Answerability.

(* ------------------------------------------------------------------ *)
(* Histories and the declared model                                    *)

Inductive month := M0 | M1 | M2.

Definition unit_amount : nat := 20.

Record history := mkHistory {
  opening : nat;           (* balance carried over at the start of the first month *)
  dep0 : bool;             (* a deposit of 20 was made in the first month *)
  dep1 : bool;
  dep2 : bool;
  wd0 : bool;              (* a withdrawal of 20 was made in the first month *)
  wd1 : bool;
  wd2 : bool;
  fresh0 : bool;           (* the first month's statements show its closing balance *)
  fresh1 : bool;
  fresh2 : bool;
  reliable : bool          (* bank confirmations are accurate *)
}.

Definition dep_at (h : history) (m : month) : bool :=
  match m with M0 => dep0 h | M1 => dep1 h | M2 => dep2 h end.

Definition wd_at (h : history) (m : month) : bool :=
  match m with M0 => wd0 h | M1 => wd1 h | M2 => wd2 h end.

Definition fresh_at (h : history) (m : month) : bool :=
  match m with M0 => fresh0 h | M1 => fresh1 h | M2 => fresh2 h end.

Definition b2n (b : bool) : nat := if b then 1 else 0.

(* The number of deposits, and of withdrawals, up to and including m. *)
Definition deposits_to (h : history) (m : month) : nat :=
  match m with
  | M0 => b2n (dep0 h)
  | M1 => b2n (dep0 h) + b2n (dep1 h)
  | M2 => b2n (dep0 h) + b2n (dep1 h) + b2n (dep2 h)
  end.

Definition withdrawals_to (h : history) (m : month) : nat :=
  match m with
  | M0 => b2n (wd0 h)
  | M1 => b2n (wd0 h) + b2n (wd1 h)
  | M2 => b2n (wd0 h) + b2n (wd1 h) + b2n (wd2 h)
  end.

Definition closing (h : history) (m : month) : nat :=
  opening h + unit_amount * deposits_to h m - unit_amount * withdrawals_to h m.

Definition openings : list nat := [80; 100; 120].

Definition in_model (h : history) : bool :=
  Nat.eqb (opening h) 80 || Nat.eqb (opening h) 100 || Nat.eqb (opening h) 120.

Definition true_first : list bool := [true; false].
Definition none_first : list bool := [false; true].

(* The order of the design note: the opening balance, then reliable
   confirmations before unreliable ones, then the deposits and the
   withdrawals (none before made, the first month varying slowest), then
   freshness (fresh before copied).  The checker reports the first pair
   of differing histories that this order meets, so the order decides
   which witnesses a certificate names. *)
Definition enum : list history :=
  flat_map (fun o =>
  flat_map (fun rel =>
  flat_map (fun d0 =>
  flat_map (fun d1 =>
  flat_map (fun d2 =>
  flat_map (fun w0 =>
  flat_map (fun w1 =>
  flat_map (fun w2 =>
  flat_map (fun f0 =>
  flat_map (fun f1 =>
  map (fun f2 => mkHistory o d0 d1 d2 w0 w1 w2 f0 f1 f2 rel)
    true_first) true_first) true_first)
    none_first) none_first) none_first)
    none_first) none_first) none_first)
    true_first) openings.

Lemma in_true_first : forall b, In b true_first.
Proof. intros []; simpl; auto. Qed.

Lemma in_none_first : forall b, In b none_first.
Proof. intros []; simpl; auto. Qed.

(* Coverage: the enumeration lists every history in the declared model. *)
Theorem enum_complete : forall h, in_model h = true -> In h enum.
Proof.
  intros [o d0 d1 d2 w0 w1 w2 f0 f1 f2 rel] Hm.
  unfold in_model in Hm; simpl in Hm.
  assert (Ho : In o openings).
  { repeat rewrite orb_true_iff in Hm.
    destruct Hm as [[E | E] | E]; apply Nat.eqb_eq in E; subst; simpl; auto. }
  unfold enum.
  apply in_flat_map; exists o; split; [exact Ho|].
  apply in_flat_map; exists rel; split; [apply in_true_first|].
  apply in_flat_map; exists d0; split; [apply in_none_first|].
  apply in_flat_map; exists d1; split; [apply in_none_first|].
  apply in_flat_map; exists d2; split; [apply in_none_first|].
  apply in_flat_map; exists w0; split; [apply in_none_first|].
  apply in_flat_map; exists w1; split; [apply in_none_first|].
  apply in_flat_map; exists w2; split; [apply in_none_first|].
  apply in_flat_map; exists f0; split; [apply in_true_first|].
  apply in_flat_map; exists f1; split; [apply in_true_first|].
  apply in_map_iff; exists f2; split; [reflexivity | apply in_true_first].
Qed.

(* The enumeration lists nothing outside the declared model. *)
Theorem enum_sound : forall h, In h enum -> in_model h = true.
Proof.
  intros h Hin. unfold enum in Hin.
  apply in_flat_map in Hin; destruct Hin as [o [Ho Hin]].
  apply in_flat_map in Hin; destruct Hin as [rel [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [d0 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [d1 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [d2 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [w0 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [w1 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [w2 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [f0 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [f1 [_ Hin]].
  apply in_map_iff in Hin; destruct Hin as [f2 [<- _]].
  unfold in_model; simpl.
  simpl in Ho. destruct Ho as [<- | [<- | [<- | []]]]; reflexivity.
Qed.

(* No closing balance of a history in the model is reached by a
   truncated subtraction: the withdrawals never exceed the opening
   balance plus the deposits. *)
Theorem closing_exact : forall h m,
    in_model h = true ->
    closing h m + unit_amount * withdrawals_to h m = opening h + unit_amount * deposits_to h m.
Proof.
  intros h m Hm. unfold closing.
  assert (Hw : withdrawals_to h m <= 3).
  { destruct m; unfold withdrawals_to, b2n;
      destruct (wd0 h), (wd1 h), (wd2 h); simpl; lia. }
  assert (Ho : 80 <= opening h).
  { unfold in_model in Hm. repeat rewrite orb_true_iff in Hm.
    destruct Hm as [[E | E] | E]; apply Nat.eqb_eq in E; lia. }
  unfold unit_amount. lia.
Qed.

(* ------------------------------------------------------------------ *)
(* Records and observation rules                                       *)

Inductive record :=
| Carried (b : nat)                       (* balance carried over from the earlier ledger *)
| Statement (m : month) (b : nat)         (* a statement for month m shows balance b *)
| BalanceConf (m : month) (b : nat)       (* the bank confirms the closing balance of m is b *)
| DepositConf (m : month) (made : bool)   (* the bank confirms a deposit was, or was not, made in m *)
| WithdrawalConf (m : month) (made : bool).

(* The observation rule for each record, as a relation between a
   history and the record.  The carried-over record shows the opening
   balance.  A statement shows the closing balance of its month if that
   month's statements are fresh, and the carried-over balance if they are
   copied.  A bank confirmation, when confirmations are reliable, is
   accurate; when they are not, it constrains nothing. *)
Definition record_ok (r : record) (h : history) : bool :=
  match r with
  | Carried b => Nat.eqb (opening h) b
  | Statement m b => Nat.eqb (if fresh_at h m then closing h m else opening h) b
  | BalanceConf m b => negb (reliable h) || Nat.eqb (closing h m) b
  | DepositConf m x => negb (reliable h) || Bool.eqb (dep_at h m) x
  | WithdrawalConf m x => negb (reliable h) || Bool.eqb (wd_at h m) x
  end.

(* ------------------------------------------------------------------ *)
(* Assumptions                                                         *)

Inductive assumption :=
| StatementsCurrent      (* every statement shows the closing balance of its month *)
| ConfirmationsReliable  (* bank confirmations are accurate *)
| OneTransactionAMonth.  (* at most one transaction, a deposit or a withdrawal, in each month *)

Definition assumption_holds (a : assumption) (h : history) : bool :=
  match a with
  | StatementsCurrent => fresh0 h && fresh1 h && fresh2 h
  | ConfirmationsReliable => reliable h
  | OneTransactionAMonth =>
      negb (dep0 h && wd0 h) && negb (dep1 h && wd1 h) && negb (dep2 h && wd2 h)
  end.

(* ------------------------------------------------------------------ *)
(* Answers and questions                                               *)

Inductive answer := AAmount (b : nat) | ABool (b : bool) | ANone.

Definition answer_eqb (x y : answer) : bool :=
  match x, y with
  | AAmount a, AAmount b => Nat.eqb a b
  | ABool a, ABool b => Bool.eqb a b
  | ANone, ANone => true
  | _, _ => false
  end.

Lemma answer_eqb_spec : forall x y, answer_eqb x y = true <-> x = y.
Proof.
  intros x y. split.
  - destruct x as [a|a|], y as [b|b|]; simpl; intro E; try discriminate.
    + apply Nat.eqb_eq in E. subst. reflexivity.
    + apply Bool.eqb_prop in E. subst. reflexivity.
    + reflexivity.
  - intros ->. destruct y as [b|b|]; simpl.
    + apply Nat.eqb_refl.
    + apply Bool.eqb_reflx.
    + reflexivity.
Qed.

Inductive question :=
| QLatestStatement          (* record fact: the balance on the most recent statement *)
| QLatestConfirmation       (* record fact: the balance on the most recent balance confirmation *)
| QClosing (m : month)      (* world fact: the closing balance of m *)
| QDeposit (m : month)      (* world fact: whether a deposit was made in m *)
| QWithdrawal (m : month).  (* world fact: whether a withdrawal was made in m *)

Fixpoint last_opt {A : Type} (l : list A) : option A :=
  match l with
  | [] => None
  | [x] => Some x
  | _ :: rest => last_opt rest
  end.

Definition statement_amount (r : record) : option nat :=
  match r with Statement _ b => Some b | _ => None end.

Definition confirmation_amount (r : record) : option nat :=
  match r with BalanceConf _ b => Some b | _ => None end.

(* The amount on the last record that shows one of the given kind. *)
Definition latest_amount (sel : record -> option nat) (e : list record) : answer :=
  match last_opt (flat_map (fun r => match sel r with Some b => [b] | None => [] end) e) with
  | Some b => AAmount b
  | None => ANone
  end.

Definition eval_q (e : list record) (q : question) (h : history) : answer :=
  match q with
  | QLatestStatement => latest_amount statement_amount e
  | QLatestConfirmation => latest_amount confirmation_amount e
  | QClosing m => AAmount (closing h m)
  | QDeposit m => ABool (dep_at h m)
  | QWithdrawal m => ABool (wd_at h m)
  end.

Definition is_world (q : question) : bool :=
  match q with
  | QLatestStatement | QLatestConfirmation => false
  | _ => true
  end.

Lemma eval_world_indep : forall e e' q h,
    is_world q = true -> eval_q e q h = eval_q e' q h.
Proof. intros e e' [| | m | m | m] h Hw; simpl in *; try discriminate; reflexivity. Qed.

(* Reading the records.  A record question is answered by the records
   themselves, with no reference to any history, exactly as in
   Residency.v. *)
Definition read_records (e : list record) (q : question) : option answer :=
  match q with
  | QLatestStatement => Some (latest_amount statement_amount e)
  | QLatestConfirmation => Some (latest_amount confirmation_amount e)
  | QClosing _ | QDeposit _ | QWithdrawal _ => None
  end.

Theorem read_records_constant : forall e q v h,
    read_records e q = Some v -> eval_q e q h = v.
Proof.
  intros e [| | m | m | m] v h E; simpl in *; try discriminate;
    injection E as <-; reflexivity.
Qed.

Theorem read_records_world : forall e q, is_world q = true <-> read_records e q = None.
Proof. intros e [| | m | m | m]; simpl; split; intro E; try discriminate; reflexivity. Qed.

(* ------------------------------------------------------------------ *)
(* Cases                                                               *)

Inductive label := LRecord (i : nat) | LAssumption (a : assumption).

Fixpoint record_conditions_from (i : nat) (e : list record) : list (condition history label) :=
  match e with
  | [] => []
  | r :: rest => mkCondition (LRecord i) (record_ok r) :: record_conditions_from (S i) rest
  end.

Definition assumption_conditions (A : list assumption) : list (condition history label) :=
  map (fun a => mkCondition (LAssumption a) (assumption_holds a)) A.

(* Records come first, as in Residency.v. *)
Definition case_conditions (A : list assumption) (e : list record) : list (condition history label) :=
  record_conditions_from 0 e ++ assumption_conditions A.

Lemma compat_record_conditions : forall e i h,
    compat (record_conditions_from i e) h = forallb (fun r => record_ok r h) e.
Proof.
  unfold compat. induction e as [|r rest IH]; intros i h; simpl.
  - reflexivity.
  - rewrite IH. reflexivity.
Qed.

Lemma compat_assumptions : forall A h,
    compat (assumption_conditions A) h = forallb (fun a => assumption_holds a h) A.
Proof.
  unfold compat, assumption_conditions. induction A as [|a rest IH]; intro h; simpl.
  - reflexivity.
  - rewrite IH. reflexivity.
Qed.

Lemma compat_case : forall A e h,
    compat (case_conditions A e) h =
    forallb (fun r => record_ok r h) e && forallb (fun a => assumption_holds a h) A.
Proof.
  intros. unfold case_conditions.
  rewrite compat_app, compat_record_conditions, compat_assumptions. reflexivity.
Qed.

Lemma compat_case_snoc : forall A e r h,
    compat (case_conditions A (e ++ [r])) h = compat (case_conditions A e) h && record_ok r h.
Proof.
  intros. rewrite !compat_case. rewrite forallb_app. simpl.
  destruct (forallb (fun r0 => record_ok r0 h) e), (record_ok r h),
           (forallb (fun a => assumption_holds a h) A); reflexivity.
Qed.

(* ------------------------------------------------------------------ *)
(* The extracted entry points                                          *)

Definition run (A : list assumption) (e : list record) (q : question) : verdict history answer :=
  check history answer label answer_eqb enum (case_conditions A e) (eval_q e q).

Definition run_family (fam : list (list assumption)) (e : list record) (q : question)
  : list (verdict history answer) * family_status answer :=
  family_check history answer label answer_eqb enum (map (fun A => case_conditions A e) fam) (eval_q e q).

Definition run_exclusions (A : list assumption) (e : list record) (q : question) (v : answer)
  : list (history * option label) :=
  exclusions history answer label answer_eqb enum (case_conditions A e) (eval_q e q) v.

Definition contrary_before (A : list assumption) (e : list record) (q : question) (v : answer)
  : list history :=
  contrary_in history answer label answer_eqb enum (case_conditions A e) (eval_q e q) v.

Definition check_split (A : list assumption) (e : list record) (q : question) (h1 h2 : history) : bool :=
  valid_split history answer label answer_eqb in_model (case_conditions A e) (eval_q e q) h1 h2.

Definition check_member (A : list assumption) (e : list record) (h : history) : bool :=
  valid_member history label in_model (case_conditions A e) h.

(* ------------------------------------------------------------------ *)
(* Instance theorems                                                   *)

Definition compatible (A : list assumption) (e : list record) (h : history) : Prop :=
  in_model h = true /\ compat (case_conditions A e) h = true.

Theorem run_determined_sound : forall A e q v w,
    run A e q = Determined v w ->
    compatible A e w /\ forall h, compatible A e h -> eval_q e q h = v.
Proof.
  intros A e q v w Hr. unfold run in Hr.
  destruct (check_determined_sound history answer label answer_eqb answer_eqb_spec
              in_model enum enum_sound enum_complete _ _ _ _ Hr)
    as [Hw [_ Hall]].
  split; [exact Hw | exact Hall].
Qed.

Theorem run_underdetermined_sound : forall A e q h1 h2,
    run A e q = Underdetermined h1 h2 ->
    compatible A e h1 /\ compatible A e h2 /\ eval_q e q h1 <> eval_q e q h2.
Proof.
  intros A e q h1 h2 Hr. unfold run in Hr.
  exact (check_underdetermined_sound history answer label answer_eqb answer_eqb_spec
           in_model enum enum_sound _ _ _ _ Hr).
Qed.

Theorem run_inconsistent_sound : forall A e q,
    run A e q = Inconsistent -> forall h, ~ compatible A e h.
Proof.
  intros A e q Hr. unfold run in Hr.
  exact (check_inconsistent_sound history answer label answer_eqb
           in_model enum enum_complete _ _ Hr).
Qed.

Theorem check_split_sound : forall A e q h1 h2,
    check_split A e q h1 h2 = true ->
    compatible A e h1 /\ compatible A e h2 /\ eval_q e q h1 <> eval_q e q h2.
Proof.
  intros. unfold check_split in H.
  exact (valid_split_sound history answer label answer_eqb answer_eqb_spec in_model _ _ _ _ H).
Qed.

Theorem check_member_sound : forall A e h,
    check_member A e h = true -> compatible A e h.
Proof.
  intros. unfold check_member in H.
  exact (valid_member_sound history label in_model _ _ H).
Qed.

(* Evidence update: hold the question and the assumptions fixed and add
   one record r.  If a world question is then determined with value v,
   every history that was compatible before and gave a contrary answer
   conflicts with r. *)
Theorem evidence_update_sound : forall A e r q v w,
    is_world q = true ->
    run A (e ++ [r]) q = Determined v w ->
    (compatible A e w /\ record_ok r w = true) /\
    (forall h, In h (contrary_before A e q v) -> record_ok r h = false).
Proof.
  intros A e r q v w Hw Hr. unfold run in Hr.
  destruct (update_rules_out_contrary history answer label answer_eqb answer_eqb_spec
              in_model enum enum_sound enum_complete
              (case_conditions A e) (case_conditions A (e ++ [r])) (record_ok r)
              (eval_q e q) (eval_q (e ++ [r]) q) v w
              (compat_case_snoc A e r)
              (fun h => eval_world_indep (e ++ [r]) e q h Hw) Hr)
    as [Hwf [Ho Hall]].
  split; [split; assumption | exact Hall].
Qed.

Theorem contrary_before_spec : forall A e q v h,
    In h (contrary_before A e q v) <-> compatible A e h /\ eval_q e q h <> v.
Proof.
  intros. unfold contrary_before.
  exact (contrary_in_spec history answer label answer_eqb answer_eqb_spec
           in_model enum enum_sound enum_complete _ _ _ h).
Qed.

Theorem run_exclusions_sound : forall A e q v w h o,
    run A e q = Determined v w ->
    In (h, o) (run_exclusions A e q v) ->
    exists l, o = Some l /\
      exists c, In c (case_conditions A e) /\ cond_label c = l /\ cond_holds c h = false.
Proof.
  intros A e q v w h o Hr Hin. unfold run in Hr. unfold run_exclusions in Hin.
  exact (exclusions_sound history answer label answer_eqb answer_eqb_spec
           in_model enum enum_sound enum_complete _ _ _ _ _ _ Hr Hin).
Qed.

Theorem run_exclusions_cover : forall A e q v h,
    in_model h = true -> eval_q e q h <> v ->
    In (h, first_violation history label (case_conditions A e) h) (run_exclusions A e q v).
Proof.
  intros. unfold run_exclusions.
  exact (exclusions_cover history answer label answer_eqb answer_eqb_spec
           in_model enum enum_complete _ _ _ h H H0).
Qed.

Theorem run_family_robust_sound : forall fam e q v,
    snd (run_family fam e q) = FamRobust v ->
    fam <> [] /\
    forall A, In A fam ->
      (exists h, compatible A e h) /\ (forall h, compatible A e h -> eval_q e q h = v).
Proof.
  intros fam e q v Hr. unfold run_family in Hr.
  destruct (family_robust_sound history answer label answer_eqb answer_eqb_spec
              in_model enum enum_sound enum_complete _ _ _ Hr)
    as [Hne Hall].
  split.
  - intro E. subst fam. apply Hne. reflexivity.
  - intros A HA.
    assert (Hin : In (case_conditions A e) (map (fun A0 => case_conditions A0 e) fam)).
    { apply in_map_iff. exists A. split; [reflexivity | exact HA]. }
    destruct (Hall _ Hin) as [[h Hh] Hq].
    split; [exists h; exact Hh | exact Hq].
Qed.

Theorem read_records_agrees : forall A e q v w r,
    run A e q = Determined v w -> read_records e q = Some r -> v = r.
Proof.
  intros A e q v w r Hrun Hread.
  destruct (run_determined_sound A e q v w Hrun) as [Hw Hall].
  rewrite <- (Hall w Hw). apply (read_records_constant e q r w Hread).
Qed.

(* ------------------------------------------------------------------ *)
(* The design note's first case, checked in Rocq                       *)

(* L01: the carried-over balance of 100, a January balance confirmation
   of 100 and a January withdrawal confirmation, under reliable
   confirmations.  These close by computation over the 3,072 histories.
   The OCaml test suite checks the other eleven cases against the note
   through the extracted checker. *)

Definition H_a := mkHistory 100 false false false false false false true true true true.
Definition H_b := mkHistory 100 true false false true false false true true true true.
Definition H_c := mkHistory 100 false false false false false false true true true false.

Definition l01_car := Carried 100.
Definition l01_bal := BalanceConf M0 100.
Definition l01_wd := WithdrawalConf M0 true.

Example model_size : length enum = 3072.
Proof. vm_compute. reflexivity. Qed.

Example l01_full : run [ConfirmationsReliable] [l01_car; l01_bal; l01_wd] (QWithdrawal M0)
                   = Determined (ABool true) H_b.
Proof. vm_compute. reflexivity. Qed.

Example l01_decisive_withheld : run [ConfirmationsReliable] [l01_car; l01_bal] (QWithdrawal M0)
                                = Underdetermined H_a H_b.
Proof. vm_compute. reflexivity. Qed.

Example l01_reliability_dropped : run [] [l01_car; l01_bal; l01_wd] (QWithdrawal M0)
                                  = Underdetermined H_b H_c.
Proof. vm_compute. reflexivity. Qed.
