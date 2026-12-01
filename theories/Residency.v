(* Residency.v

   The declared model for the synthetic residency cases.

   A case supplies a table of n addresses (each marked inside or
   outside the benefit area), a list of records in the order supplied
   (the newest record is the last), and a
   list of assumptions.  Addresses are indices into the table.  The
   observation window has three months, named by the display layer.

   A history fixes every fact the observation rules depend on: the
   applicant's actual residence in each month, the address on the
   original application, whether a renewal filed in a given month would
   be filled in with the current residence or prefilled from the
   original application, and whether home visits find the applicant at
   the residence.

   This file proves that the enumeration covers every history in the
   declared model (enum_complete) and lists nothing outside it
   (enum_sound), then instantiates the generic theorems of
   Answerability.v for the residency checker. *)

From Coq Require Import List Bool Arith Lia.
Import ListNotations.
Require Import CheckedAnswerability.Answerability.

(* ------------------------------------------------------------------ *)
(* Histories and the declared model                                    *)

Inductive month := M0 | M1 | M2.

Record history := mkHistory {
  prior : nat;             (* address on the original application *)
  res0 : nat;              (* actual residence, first month *)
  res1 : nat;              (* actual residence, second month *)
  res2 : nat;              (* actual residence, third month *)
  fresh0 : bool;           (* a renewal filed in month 0 lists the current residence *)
  fresh1 : bool;
  fresh2 : bool;
  visits_reliable : bool   (* a home visit finds the applicant at the residence *)
}.

Definition res_at (h : history) (m : month) : nat :=
  match m with M0 => res0 h | M1 => res1 h | M2 => res2 h end.

Definition fresh_at (h : history) (m : month) : bool :=
  match m with M0 => fresh0 h | M1 => fresh1 h | M2 => fresh2 h end.

Definition in_model (n : nat) (h : history) : bool :=
  Nat.ltb (prior h) n && Nat.ltb (res0 h) n && Nat.ltb (res1 h) n && Nat.ltb (res2 h) n.

Definition bools : list bool := [true; false].

Definition enum (n : nat) : list history :=
  flat_map (fun p =>
  flat_map (fun r0 =>
  flat_map (fun r1 =>
  flat_map (fun r2 =>
  flat_map (fun f0 =>
  flat_map (fun f1 =>
  flat_map (fun f2 =>
  map (fun vr => mkHistory p r0 r1 r2 f0 f1 f2 vr)
    bools) bools) bools) bools)
    (seq 0 n)) (seq 0 n)) (seq 0 n)) (seq 0 n).

Lemma in_bools : forall b, In b bools.
Proof. intros []; simpl; auto. Qed.

(* Coverage: the enumeration lists every history in the declared model. *)
Theorem enum_complete : forall n h, in_model n h = true -> In h (enum n).
Proof.
  intros n [p r0 r1 r2 f0 f1 f2 vr] Hm.
  unfold in_model in Hm; simpl in Hm.
  repeat rewrite andb_true_iff in Hm.
  destruct Hm as [[[Hp Hr0] Hr1] Hr2].
  apply Nat.ltb_lt in Hp. apply Nat.ltb_lt in Hr0.
  apply Nat.ltb_lt in Hr1. apply Nat.ltb_lt in Hr2.
  unfold enum.
  apply in_flat_map; exists p; split; [apply in_seq; lia|].
  apply in_flat_map; exists r0; split; [apply in_seq; lia|].
  apply in_flat_map; exists r1; split; [apply in_seq; lia|].
  apply in_flat_map; exists r2; split; [apply in_seq; lia|].
  apply in_flat_map; exists f0; split; [apply in_bools|].
  apply in_flat_map; exists f1; split; [apply in_bools|].
  apply in_flat_map; exists f2; split; [apply in_bools|].
  apply in_map_iff; exists vr; split; [reflexivity | apply in_bools].
Qed.

(* The enumeration lists nothing outside the declared model. *)
Theorem enum_sound : forall n h, In h (enum n) -> in_model n h = true.
Proof.
  intros n h Hin. unfold enum in Hin.
  apply in_flat_map in Hin; destruct Hin as [p [Hp Hin]].
  apply in_flat_map in Hin; destruct Hin as [r0 [Hr0 Hin]].
  apply in_flat_map in Hin; destruct Hin as [r1 [Hr1 Hin]].
  apply in_flat_map in Hin; destruct Hin as [r2 [Hr2 Hin]].
  apply in_flat_map in Hin; destruct Hin as [f0 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [f1 [_ Hin]].
  apply in_flat_map in Hin; destruct Hin as [f2 [_ Hin]].
  apply in_map_iff in Hin; destruct Hin as [vr [<- _]].
  apply in_seq in Hp. apply in_seq in Hr0. apply in_seq in Hr1. apply in_seq in Hr2.
  unfold in_model; simpl.
  repeat rewrite andb_true_iff. repeat split; apply Nat.ltb_lt; lia.
Qed.

(* ------------------------------------------------------------------ *)
(* Records and observation rules                                       *)

Inductive kind := Register | Renewal | HomeVisit.

Record record := mkRecord {
  r_kind : kind;
  r_month : month;
  r_addr : nat
}.

(* The observation rule for each record kind, as a relation between a
   history and the record.  A register entry lists the residence in its
   month.  A renewal lists the residence in its month if it was filled
   in fresh, and otherwise the address on the original application.  A
   home visit, when visits are reliable, finds the applicant at the
   residence in its month; when they are not, it constrains nothing.
   The functional form O(h) = e of the outline is the special case in
   which every rule determines the listed address. *)
Definition record_ok (r : record) (h : history) : bool :=
  match r_kind r with
  | Register => Nat.eqb (res_at h (r_month r)) (r_addr r)
  | Renewal =>
      Nat.eqb (if fresh_at h (r_month r) then res_at h (r_month r) else prior h) (r_addr r)
  | HomeVisit => negb (visits_reliable h) || Nat.eqb (res_at h (r_month r)) (r_addr r)
  end.

(* ------------------------------------------------------------------ *)
(* Assumptions                                                         *)

Inductive assumption :=
| RenewalsCurrent        (* every renewal lists the residence in its month *)
| VisitsFindResidence    (* home visits find the applicant at the residence *)
| AtMostOneMove          (* residence changes at most once in the window *)
| NoMove                 (* residence is the same in every month *)
| MovedInWindow          (* residence changes at least once *)
| PriorMatchesFirst.     (* the original application lists the first month's residence *)

Definition moves (h : history) : nat :=
  (if Nat.eqb (res0 h) (res1 h) then 0 else 1) +
  (if Nat.eqb (res1 h) (res2 h) then 0 else 1).

Definition assumption_holds (a : assumption) (h : history) : bool :=
  match a with
  | RenewalsCurrent => fresh0 h && fresh1 h && fresh2 h
  | VisitsFindResidence => visits_reliable h
  | AtMostOneMove => Nat.leb (moves h) 1
  | NoMove => Nat.eqb (moves h) 0
  | MovedInWindow => negb (Nat.eqb (moves h) 0)
  | PriorMatchesFirst => Nat.eqb (prior h) (res0 h)
  end.

(* ------------------------------------------------------------------ *)
(* Answers and questions                                               *)

Inductive answer := AAddr (a : nat) | ABool (b : bool) | ANone.

Definition answer_eqb (x y : answer) : bool :=
  match x, y with
  | AAddr a, AAddr b => Nat.eqb a b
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
| QNewestListed              (* record fact: the address on the newest record *)
| QLatestOfKind (k : kind)   (* record fact: the address on the newest record of a kind *)
| QRuleSelects               (* rule application: the address rule R selects *)
| QResidence (m : month)     (* world fact: where the applicant lived in month m *)
| QOutside (m : month)       (* world fact: whether the applicant lived outside the area in m *)
| QMoved.                    (* world fact: whether the residence changed in the window *)

Definition kind_eqb (a b : kind) : bool :=
  match a, b with
  | Register, Register | Renewal, Renewal | HomeVisit, HomeVisit => true
  | _, _ => false
  end.

Fixpoint last_opt {A : Type} (l : list A) : option A :=
  match l with
  | [] => None
  | [x] => Some x
  | _ :: rest => last_opt rest
  end.

Definition newest_listed (e : list record) : answer :=
  match last_opt e with Some r => AAddr (r_addr r) | None => ANone end.

Definition is_application (r : record) : bool :=
  match r_kind r with Register | Renewal => true | HomeVisit => false end.

(* Rule R: select the address on the most recent register entry or
   renewal.  Home visits are not applications and are not consulted. *)
Definition rule_select (e : list record) : answer :=
  newest_listed (filter is_application e).

Definition inside (flags : list bool) (a : nat) : bool := nth a flags false.

Definition eval_q (flags : list bool) (e : list record) (q : question) (h : history) : answer :=
  match q with
  | QNewestListed => newest_listed e
  | QLatestOfKind k => newest_listed (filter (fun r => kind_eqb (r_kind r) k) e)
  | QRuleSelects => rule_select e
  | QResidence m => AAddr (res_at h m)
  | QOutside m => ABool (negb (inside flags (res_at h m)))
  | QMoved => ABool (negb (Nat.eqb (moves h) 0))
  end.

Definition is_world (q : question) : bool :=
  match q with
  | QNewestListed | QLatestOfKind _ | QRuleSelects => false
  | _ => true
  end.

Lemma eval_world_indep : forall flags e e' q h,
    is_world q = true -> eval_q flags e q h = eval_q flags e' q h.
Proof. intros flags e e' [| k | | m | m |] h Hw; simpl in *; try discriminate; reflexivity. Qed.

(* Reading the records.  A record question or a rule question is
   answered by the records themselves, with no reference to any history.
   [read_records] computes that answer directly.  The theorems below
   show that it is the answer every history gives, that it exists
   exactly for record and rule questions, and that it agrees with any
   determined verdict.  This is what licenses showing what a record
   says alongside an inconsistent verdict: a contradiction in what the
   records imply about residence does not change what a record lists. *)
Definition read_records (e : list record) (q : question) : option answer :=
  match q with
  | QNewestListed => Some (newest_listed e)
  | QLatestOfKind k => Some (newest_listed (filter (fun r => kind_eqb (r_kind r) k) e))
  | QRuleSelects => Some (rule_select e)
  | QResidence _ | QOutside _ | QMoved => None
  end.

Theorem read_records_constant : forall flags e q v h,
    read_records e q = Some v -> eval_q flags e q h = v.
Proof.
  intros flags e [| k | | m | m |] v h E; simpl in *; try discriminate;
    injection E as <-; reflexivity.
Qed.

Theorem read_records_world : forall e q, is_world q = true <-> read_records e q = None.
Proof. intros e [| k | | m | m |]; simpl; split; intro E; try discriminate; reflexivity. Qed.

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

(* Records come first, so that an exclusion is attributed to the
   evidence whenever the evidence suffices, and to an assumption only
   when the assumption is doing the work. *)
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

Definition run (n : nat) (flags : list bool) (A : list assumption) (e : list record) (q : question)
  : verdict history answer :=
  check history answer label answer_eqb (enum n) (case_conditions A e) (eval_q flags e q).

Definition run_family (n : nat) (flags : list bool) (fam : list (list assumption))
           (e : list record) (q : question) : list (verdict history answer) * family_status answer :=
  family_check history answer label answer_eqb (enum n)
               (map (fun A => case_conditions A e) fam) (eval_q flags e q).

Definition run_exclusions (n : nat) (flags : list bool) (A : list assumption) (e : list record)
           (q : question) (v : answer) : list (history * option label) :=
  exclusions history answer label answer_eqb (enum n) (case_conditions A e) (eval_q flags e q) v.

Definition contrary_before (n : nat) (flags : list bool) (A : list assumption) (e : list record)
           (q : question) (v : answer) : list history :=
  contrary_in history answer label answer_eqb (enum n) (case_conditions A e) (eval_q flags e q) v.

Definition check_split (n : nat) (flags : list bool) (A : list assumption) (e : list record)
           (q : question) (h1 h2 : history) : bool :=
  valid_split history answer label answer_eqb (in_model n) (case_conditions A e) (eval_q flags e q) h1 h2.

Definition check_member (n : nat) (A : list assumption) (e : list record) (h : history) : bool :=
  valid_member history label (in_model n) (case_conditions A e) h.

(* ------------------------------------------------------------------ *)
(* Instance theorems                                                   *)

Definition compatible (n : nat) (A : list assumption) (e : list record) (h : history) : Prop :=
  in_model n h = true /\ compat (case_conditions A e) h = true.

Theorem run_determined_sound : forall n flags A e q v w,
    run n flags A e q = Determined v w ->
    compatible n A e w /\
    forall h, compatible n A e h -> eval_q flags e q h = v.
Proof.
  intros n flags A e q v w Hr. unfold run in Hr.
  destruct (check_determined_sound history answer label answer_eqb answer_eqb_spec
              (in_model n) (enum n) (enum_sound n) (enum_complete n) _ _ _ _ Hr)
    as [Hw [_ Hall]].
  split; [exact Hw | exact Hall].
Qed.

Theorem run_underdetermined_sound : forall n flags A e q h1 h2,
    run n flags A e q = Underdetermined h1 h2 ->
    compatible n A e h1 /\ compatible n A e h2 /\ eval_q flags e q h1 <> eval_q flags e q h2.
Proof.
  intros n flags A e q h1 h2 Hr. unfold run in Hr.
  exact (check_underdetermined_sound history answer label answer_eqb answer_eqb_spec
           (in_model n) (enum n) (enum_sound n) _ _ _ _ Hr).
Qed.

Theorem run_inconsistent_sound : forall n flags A e q,
    run n flags A e q = Inconsistent -> forall h, ~ compatible n A e h.
Proof.
  intros n flags A e q Hr. unfold run in Hr.
  exact (check_inconsistent_sound history answer label answer_eqb
           (in_model n) (enum n) (enum_complete n) _ _ Hr).
Qed.

Theorem check_split_sound : forall n flags A e q h1 h2,
    check_split n flags A e q h1 h2 = true ->
    compatible n A e h1 /\ compatible n A e h2 /\ eval_q flags e q h1 <> eval_q flags e q h2.
Proof.
  intros. unfold check_split in H.
  exact (valid_split_sound history answer label answer_eqb answer_eqb_spec
           (in_model n) _ _ _ _ H).
Qed.

Theorem check_member_sound : forall n A e h,
    check_member n A e h = true -> compatible n A e h.
Proof.
  intros. unfold check_member in H.
  exact (valid_member_sound history label (in_model n) _ _ H).
Qed.

(* Evidence update (point 2 of the reply).  Hold the question and the
   assumptions fixed and add one record r.  If the residence question is
   then determined with value v: at least one compatible history
   remains, and every history that was compatible before the update and
   gave a contrary answer conflicts with r under r's observation rule.
   [contrary_before] lists exactly those histories. *)
Theorem evidence_update_sound : forall n flags A e r q v w,
    is_world q = true ->
    run n flags A (e ++ [r]) q = Determined v w ->
    (compatible n A e w /\ record_ok r w = true) /\
    (forall h, In h (contrary_before n flags A e q v) -> record_ok r h = false).
Proof.
  intros n flags A e r q v w Hw Hr. unfold run in Hr.
  destruct (update_rules_out_contrary history answer label answer_eqb answer_eqb_spec
              (in_model n) (enum n) (enum_sound n) (enum_complete n)
              (case_conditions A e) (case_conditions A (e ++ [r])) (record_ok r)
              (eval_q flags e q) (eval_q flags (e ++ [r]) q) v w
              (compat_case_snoc A e r)
              (fun h => eval_world_indep flags (e ++ [r]) e q h Hw) Hr)
    as [Hwf [Ho Hall]].
  split; [split; assumption | exact Hall].
Qed.

Theorem contrary_before_spec : forall n flags A e q v h,
    In h (contrary_before n flags A e q v) <->
    compatible n A e h /\ eval_q flags e q h <> v.
Proof.
  intros. unfold contrary_before.
  exact (contrary_in_spec history answer label answer_eqb answer_eqb_spec
           (in_model n) (enum n) (enum_sound n) (enum_complete n) _ _ _ h).
Qed.

(* Explanation of a determined verdict: every contrary history in the
   declared model appears in the exclusion table, and each entry names a
   condition of the case that the history violates. *)
Theorem run_exclusions_sound : forall n flags A e q v w h o,
    run n flags A e q = Determined v w ->
    In (h, o) (run_exclusions n flags A e q v) ->
    exists l, o = Some l /\
      exists c, In c (case_conditions A e) /\ cond_label c = l /\ cond_holds c h = false.
Proof.
  intros n flags A e q v w h o Hr Hin. unfold run in Hr. unfold run_exclusions in Hin.
  exact (exclusions_sound history answer label answer_eqb answer_eqb_spec
           (in_model n) (enum n) (enum_sound n) (enum_complete n) _ _ _ _ _ _ Hr Hin).
Qed.

Theorem run_exclusions_cover : forall n flags A e q v h,
    in_model n h = true -> eval_q flags e q h <> v ->
    In (h, first_violation history label (case_conditions A e) h) (run_exclusions n flags A e q v).
Proof.
  intros. unfold run_exclusions.
  exact (exclusions_cover history answer label answer_eqb answer_eqb_spec
           (in_model n) (enum n) (enum_complete n) _ _ _ h H H0).
Qed.

(* Robustness across a family of assumption sets (point 1 of the
   reply).  A robust verdict means: the family is non-empty, and every
   set in it is consistent with the records and determines the same
   answer v. *)
Theorem run_family_robust_sound : forall n flags fam e q v,
    snd (run_family n flags fam e q) = FamRobust v ->
    fam <> [] /\
    forall A, In A fam ->
      (exists h, compatible n A e h) /\
      (forall h, compatible n A e h -> eval_q flags e q h = v).
Proof.
  intros n flags fam e q v Hr. unfold run_family in Hr.
  destruct (family_robust_sound history answer label answer_eqb answer_eqb_spec
              (in_model n) (enum n) (enum_sound n) (enum_complete n) _ _ _ Hr)
    as [Hne Hall].
  split.
  - intro E. subst fam. apply Hne. reflexivity.
  - intros A HA.
    assert (Hin : In (case_conditions A e) (map (fun A0 => case_conditions A0 e) fam)).
    { apply in_map_iff. exists A. split; [reflexivity | exact HA]. }
    destruct (Hall _ Hin) as [[h Hh] Hq].
    split; [exists h; exact Hh | exact Hq].
Qed.

(* A determined verdict on a record or rule question is the record
   reading.  An inconsistent verdict leaves the record reading in place,
   because the reading does not depend on any history. *)
Theorem read_records_agrees : forall n flags A e q v w r,
    run n flags A e q = Determined v w -> read_records e q = Some r -> v = r.
Proof.
  intros n flags A e q v w r Hrun Hread.
  destruct (run_determined_sound n flags A e q v w Hrun) as [Hw Hall].
  rewrite <- (Hall w Hw). apply (read_records_constant flags e q r w Hread).
Qed.
