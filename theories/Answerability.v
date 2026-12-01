(* Answerability.v

   A generic finite answerability checker and its metatheory.

   A declared model is given by a decidable membership test [in_model]
   and an enumeration [enum].  The hypotheses [enum_sound] and
   [enum_complete] say that the enumeration lists exactly the histories
   in the declared model.  Every soundness and completeness theorem in
   this file is relative to those two hypotheses.  The residency
   instance in Residency.v discharges them by proof, which is the
   coverage obligation for the prototype.

   A case is a list of labelled conditions.  Assumptions and
   observation rules are both conditions.  A history is compatible with
   the case when every condition holds of it, and the fibre of the case
   is the set of compatible histories in the declared model.  The
   outline writes this set as H_{A,e}.

   The checker certifies answers relative to the records, the
   observation rules and the stated assumptions.  Nothing here says
   that the assumptions are the right ones; that is a boundary
   obligation reported by the presentation layer. *)

From Coq Require Import List Bool.
Import ListNotations.

Section Answerability.

  Variable H : Type.   (* histories *)
  Variable V : Type.   (* answer values *)
  Variable L : Type.   (* condition labels *)

  Variable V_eqb : V -> V -> bool.
  Hypothesis V_eqb_spec : forall x y, V_eqb x y = true <-> x = y.

  Variable in_model : H -> bool.
  Variable enum : list H.
  Hypothesis enum_sound : forall h, In h enum -> in_model h = true.
  Hypothesis enum_complete : forall h, in_model h = true -> In h enum.

  Record condition := mkCondition {
    cond_label : L;
    cond_holds : H -> bool
  }.

  Definition compat (cs : list condition) (h : H) : bool :=
    forallb (fun c => cond_holds c h) cs.

  Definition fibre (cs : list condition) (h : H) : Prop :=
    in_model h = true /\ compat cs h = true.

  (* Semantic statuses, stated without reference to the checker. *)

  Definition determined_sem (cs : list condition) (q : H -> V) (v : V) : Prop :=
    (exists h, fibre cs h) /\ (forall h, fibre cs h -> q h = v).

  Definition underdetermined_sem (cs : list condition) (q : H -> V) : Prop :=
    exists h1 h2, fibre cs h1 /\ fibre cs h2 /\ q h1 <> q h2.

  Definition inconsistent_sem (cs : list condition) : Prop :=
    forall h, ~ fibre cs h.

  Inductive verdict :=
  | Determined (v : V) (witness : H)
  | Underdetermined (h1 h2 : H)
  | Inconsistent.

  (* The checker: filter the declared enumeration by the case, then
     look for a compatible history whose answer differs from the
     first one found. *)
  Definition check (cs : list condition) (q : H -> V) : verdict :=
    match filter (compat cs) enum with
    | [] => Inconsistent
    | h :: rest =>
        match find (fun h' => negb (V_eqb (q h') (q h))) rest with
        | Some h' => Underdetermined h h'
        | None => Determined (q h) h
        end
    end.

  (* Basic lemmas. *)

  Lemma V_eqb_refl : forall x, V_eqb x x = true.
  Proof. intro x. apply V_eqb_spec. reflexivity. Qed.

  Lemma V_eqb_false : forall x y, V_eqb x y = false -> x <> y.
  Proof. intros x y E Exy. subst. rewrite V_eqb_refl in E. discriminate. Qed.

  Lemma find_none_local : forall (f : H -> bool) l,
      find f l = None -> forall x, In x l -> f x = false.
  Proof.
    intros f l. induction l as [|a l IH]; simpl; intros E x Hx.
    - contradiction.
    - destruct (f a) eqn:Fa; [discriminate|].
      destruct Hx as [<- | Hx]; [exact Fa | apply IH; assumption].
  Qed.

  Lemma find_some_local : forall (f : H -> bool) l x,
      find f l = Some x -> In x l /\ f x = true.
  Proof.
    intros f l. induction l as [|a l IH]; simpl; intros x E.
    - discriminate.
    - destruct (f a) eqn:Fa.
      + injection E as <-. split; [left; reflexivity | exact Fa].
      + destruct (IH x E) as [Hin Hf]. split; [right; exact Hin | exact Hf].
  Qed.

  Lemma in_filter_fibre : forall cs h, In h (filter (compat cs) enum) -> fibre cs h.
  Proof.
    intros cs h Hin. apply filter_In in Hin. destruct Hin as [Hin Hc].
    split; [apply enum_sound; exact Hin | exact Hc].
  Qed.

  Lemma fibre_in_filter : forall cs h, fibre cs h -> In h (filter (compat cs) enum).
  Proof.
    intros cs h [Hm Hc]. apply filter_In.
    split; [apply enum_complete; exact Hm | exact Hc].
  Qed.

  Lemma compat_app : forall cs1 cs2 h,
      compat (cs1 ++ cs2) h = compat cs1 h && compat cs2 h.
  Proof. intros. unfold compat. apply forallb_app. Qed.

  (* Soundness of each checker status. *)

  Theorem check_determined_sound :
    forall cs q v w,
      check cs q = Determined v w ->
      fibre cs w /\ q w = v /\ (forall h, fibre cs h -> q h = v).
  Proof.
    intros cs q v w Hc. unfold check in Hc.
    destruct (filter (compat cs) enum) as [| h0 rest] eqn:Ef; [discriminate|].
    destruct (find (fun h' => negb (V_eqb (q h') (q h0))) rest) as [h'|] eqn:Ed;
      [discriminate|].
    injection Hc as Ev Ew. subst v w.
    assert (Hin0 : In h0 (filter (compat cs) enum)) by (rewrite Ef; left; reflexivity).
    split; [apply in_filter_fibre; exact Hin0|].
    split; [reflexivity|].
    intros h Hf. apply fibre_in_filter in Hf. rewrite Ef in Hf.
    destruct Hf as [Heq | Hin].
    - subst. reflexivity.
    - pose proof (find_none_local _ _ Ed h Hin) as Hn. simpl in Hn.
      apply negb_false_iff in Hn. apply V_eqb_spec. exact Hn.
  Qed.

  Theorem check_underdetermined_sound :
    forall cs q h1 h2,
      check cs q = Underdetermined h1 h2 ->
      fibre cs h1 /\ fibre cs h2 /\ q h1 <> q h2.
  Proof.
    intros cs q h1 h2 Hc. unfold check in Hc.
    destruct (filter (compat cs) enum) as [| h0 rest] eqn:Ef; [discriminate|].
    destruct (find (fun h' => negb (V_eqb (q h') (q h0))) rest) as [h'|] eqn:Ed;
      [|discriminate].
    injection Hc as E1 E2. subst h1 h2.
    apply find_some_local in Ed. destruct Ed as [Hin Hneq].
    apply negb_true_iff in Hneq.
    split; [apply in_filter_fibre; rewrite Ef; left; reflexivity|].
    split; [apply in_filter_fibre; rewrite Ef; right; exact Hin|].
    intro E. rewrite E in Hneq. rewrite V_eqb_refl in Hneq. discriminate.
  Qed.

  Theorem check_inconsistent_sound :
    forall cs q, check cs q = Inconsistent -> inconsistent_sem cs.
  Proof.
    intros cs q Hc h Hf. unfold check in Hc.
    destruct (filter (compat cs) enum) as [| h0 rest] eqn:Ef.
    - apply fibre_in_filter in Hf. rewrite Ef in Hf. contradiction.
    - destruct (find _ rest); discriminate.
  Qed.

  (* Completeness: the checker returns the status that holds. *)

  Theorem check_complete_determined :
    forall cs q v, determined_sem cs q v -> exists w, check cs q = Determined v w.
  Proof.
    intros cs q v [[h Hh] Hall].
    destruct (check cs q) as [v' w | h1 h2 | ] eqn:Ec.
    - apply check_determined_sound in Ec. destruct Ec as [Hw [Hqw _]].
      exists w. rewrite <- Hqw, (Hall w Hw). reflexivity.
    - apply check_underdetermined_sound in Ec. destruct Ec as [H1 [H2 Hne]].
      exfalso. apply Hne. rewrite (Hall h1 H1), (Hall h2 H2). reflexivity.
    - apply check_inconsistent_sound in Ec. exfalso. exact (Ec h Hh).
  Qed.

  Theorem check_complete_underdetermined :
    forall cs q, underdetermined_sem cs q -> exists h1 h2, check cs q = Underdetermined h1 h2.
  Proof.
    intros cs q [h1 [h2 [H1 [H2 Hne]]]].
    destruct (check cs q) as [v w | g1 g2 | ] eqn:Ec.
    - apply check_determined_sound in Ec. destruct Ec as [_ [_ Hall]].
      exfalso. apply Hne. rewrite (Hall h1 H1), (Hall h2 H2). reflexivity.
    - exists g1, g2. reflexivity.
    - apply check_inconsistent_sound in Ec. exfalso. exact (Ec h1 H1).
  Qed.

  Theorem check_complete_inconsistent :
    forall cs q, inconsistent_sem cs -> check cs q = Inconsistent.
  Proof.
    intros cs q Hi.
    destruct (check cs q) as [v w | g1 g2 | ] eqn:Ec.
    - apply check_determined_sound in Ec. destruct Ec as [Hw _]. exfalso. exact (Hi w Hw).
    - apply check_underdetermined_sound in Ec. destruct Ec as [H1 _].
      exfalso. exact (Hi g1 H1).
    - reflexivity.
  Qed.

  (* Witness validation without search.  The verifier uses these to
     check a supplied pair of histories for an underdetermined verdict. *)

  Definition valid_member (cs : list condition) (h : H) : bool :=
    in_model h && compat cs h.

  Definition valid_split (cs : list condition) (q : H -> V) (h1 h2 : H) : bool :=
    valid_member cs h1 && valid_member cs h2 && negb (V_eqb (q h1) (q h2)).

  Theorem valid_member_sound : forall cs h, valid_member cs h = true -> fibre cs h.
  Proof.
    intros cs h E. unfold valid_member in E. apply andb_true_iff in E. exact E.
  Qed.

  Theorem valid_split_sound : forall cs q h1 h2,
      valid_split cs q h1 h2 = true -> fibre cs h1 /\ fibre cs h2 /\ q h1 <> q h2.
  Proof.
    intros cs q h1 h2 E. unfold valid_split, valid_member in E.
    repeat rewrite andb_true_iff in E.
    destruct E as [[[Hm1 Hc1] [Hm2 Hc2]] Hq].
    apply negb_true_iff in Hq.
    split; [split; assumption|]. split; [split; assumption|].
    apply V_eqb_false. exact Hq.
  Qed.

  (* Explaining a determined verdict.  For every history in the
     declared model whose answer differs from v, report the first
     condition it violates.  If the verdict is determined, every such
     history violates some condition, and the table covers all of
     them. *)

  Fixpoint first_violation (cs : list condition) (h : H) : option L :=
    match cs with
    | [] => None
    | c :: rest => if cond_holds c h then first_violation rest h else Some (cond_label c)
    end.

  Lemma first_violation_none_iff : forall cs h,
      first_violation cs h = None <-> compat cs h = true.
  Proof.
    unfold compat. induction cs as [|c rest IH]; intro h; simpl.
    - split; intros; reflexivity.
    - destruct (cond_holds c h); simpl.
      + apply IH.
      + split; intro E; discriminate.
  Qed.

  Lemma first_violation_some : forall cs h l,
      first_violation cs h = Some l ->
      exists c, In c cs /\ cond_label c = l /\ cond_holds c h = false.
  Proof.
    induction cs as [|c rest IH]; intros h l E; simpl in E.
    - discriminate.
    - destruct (cond_holds c h) eqn:Hc.
      + destruct (IH h l E) as [c' [Hin [Hl Hf]]].
        exists c'. split; [right; exact Hin | split; assumption].
      + injection E as <-. exists c.
        split; [left; reflexivity | split; [reflexivity | exact Hc]].
  Qed.

  Definition contrary (q : H -> V) (v : V) : list H :=
    filter (fun h => negb (V_eqb (q h) v)) enum.

  Definition exclusions (cs : list condition) (q : H -> V) (v : V) : list (H * option L) :=
    map (fun h => (h, first_violation cs h)) (contrary q v).

  Theorem exclusions_cover : forall cs q v h,
      in_model h = true -> q h <> v -> In (h, first_violation cs h) (exclusions cs q v).
  Proof.
    intros cs q v h Hm Hne. unfold exclusions, contrary.
    apply in_map_iff. exists h. split; [reflexivity|].
    apply filter_In. split; [apply enum_complete; exact Hm|].
    apply negb_true_iff. destruct (V_eqb (q h) v) eqn:E; [|reflexivity].
    apply V_eqb_spec in E. contradiction.
  Qed.

  Theorem exclusions_sound : forall cs q v w h o,
      check cs q = Determined v w ->
      In (h, o) (exclusions cs q v) ->
      exists l, o = Some l /\
        exists c, In c cs /\ cond_label c = l /\ cond_holds c h = false.
  Proof.
    intros cs q v w h o Hc Hin.
    unfold exclusions in Hin. apply in_map_iff in Hin.
    destruct Hin as [h' [Eq Hin]].
    injection Eq as E1 E2. subst h'. subst o.
    unfold contrary in Hin. apply filter_In in Hin. destruct Hin as [Hen Hq].
    apply negb_true_iff in Hq.
    destruct (first_violation cs h) as [l|] eqn:Fv.
    - exists l. split; [reflexivity|]. apply first_violation_some. exact Fv.
    - exfalso. apply first_violation_none_iff in Fv.
      apply check_determined_sound in Hc. destruct Hc as [_ [_ Hall]].
      assert (Hf : fibre cs h) by (split; [apply enum_sound; exact Hen | exact Fv]).
      rewrite (Hall h Hf) in Hq. rewrite V_eqb_refl in Hq. discriminate.
  Qed.

  (* Evidence update.  The base case cs is extended by one new
     observation o, giving cs'.  If the extended case is determined
     with value v, then at least one compatible history remains, and
     every history that was compatible with the base case and gave a
     contrary answer conflicts with the new observation.  The list
     [contrary_in cs q v] enumerates exactly those contrary
     histories. *)

  Definition contrary_in (cs : list condition) (q : H -> V) (v : V) : list H :=
    filter (fun h => compat cs h && negb (V_eqb (q h) v)) enum.

  Theorem contrary_in_spec : forall cs q v h,
      In h (contrary_in cs q v) <-> fibre cs h /\ q h <> v.
  Proof.
    intros cs q v h. unfold contrary_in. rewrite filter_In. split.
    - intros [Hen Hb]. apply andb_true_iff in Hb. destruct Hb as [Hc Hq].
      apply negb_true_iff in Hq. split.
      + split; [apply enum_sound; exact Hen | exact Hc].
      + apply V_eqb_false. exact Hq.
    - intros [[Hm Hc] Hne]. split; [apply enum_complete; exact Hm|].
      apply andb_true_iff. split; [exact Hc|]. apply negb_true_iff.
      destruct (V_eqb (q h) v) eqn:E; [|reflexivity].
      apply V_eqb_spec in E. contradiction.
  Qed.

  Theorem update_rules_out_contrary :
    forall cs cs' (o : H -> bool) q q' v w,
      (forall h, compat cs' h = compat cs h && o h) ->
      (forall h, q' h = q h) ->
      check cs' q' = Determined v w ->
      fibre cs w /\ o w = true /\
      (forall h, In h (contrary_in cs q v) -> o h = false).
  Proof.
    intros cs cs' o q q' v w Hsplit Hq Hc.
    apply check_determined_sound in Hc. destruct Hc as [[Hm Hw] [_ Hall]].
    rewrite Hsplit in Hw. apply andb_true_iff in Hw. destruct Hw as [Hwc Hwo].
    split; [split; assumption|]. split; [exact Hwo|].
    intros h Hin. apply contrary_in_spec in Hin. destruct Hin as [[Hhm Hhc] Hne].
    destruct (o h) eqn:Eo; [|reflexivity].
    exfalso. apply Hne. rewrite <- Hq. apply Hall. split; [exact Hhm|].
    rewrite Hsplit, Hhc, Eo. reflexivity.
  Qed.

  (* Robustness across a finite family of assumption sets.  The family
     must be non-empty, every set must be consistent with the evidence,
     every set must determine the answer, and the answers must agree.
     Any failure is reported, with the per-set verdicts, so that an
     inconsistent set is flagged rather than silently dropped. *)

  Inductive family_status :=
  | FamEmpty
  | FamHasInconsistent
  | FamHasUnderdetermined
  | FamDivergent
  | FamRobust (v : V).

  Definition is_inconsistent (vd : verdict) : bool :=
    match vd with Inconsistent => true | _ => false end.

  Definition is_underdetermined (vd : verdict) : bool :=
    match vd with Underdetermined _ _ => true | _ => false end.

  Definition determined_as (v : V) (vd : verdict) : bool :=
    match vd with Determined v' _ => V_eqb v' v | _ => false end.

  Definition all_determined_as (v : V) (vds : list verdict) : bool :=
    forallb (determined_as v) vds.

  Definition classify (vds : list verdict) : family_status :=
    match vds with
    | [] => FamEmpty
    | vd0 :: _ =>
        if existsb is_inconsistent vds then FamHasInconsistent
        else if existsb is_underdetermined vds then FamHasUnderdetermined
        else match vd0 with
             | Determined v _ => if all_determined_as v vds then FamRobust v else FamDivergent
             | _ => FamDivergent
             end
    end.

  Definition family_check (fam : list (list condition)) (q : H -> V)
    : list verdict * family_status :=
    let vds := map (fun cs => check cs q) fam in (vds, classify vds).

  Definition robust_sem (fam : list (list condition)) (q : H -> V) (v : V) : Prop :=
    fam <> [] /\ forall cs, In cs fam -> determined_sem cs q v.

  Lemma family_check_status : forall fam q,
      snd (family_check fam q) = classify (map (fun cs => check cs q) fam).
  Proof. reflexivity. Qed.

  Lemma classify_robust : forall vds v,
      classify vds = FamRobust v ->
      vds <> [] /\ forall vd, In vd vds -> exists w, vd = Determined v w.
  Proof.
    intros vds v E. destruct vds as [|vd0 rest]; [discriminate|].
    split; [discriminate|].
    unfold classify in E. cbv beta iota in E.
    destruct (existsb is_inconsistent (vd0 :: rest)); [discriminate|].
    destruct (existsb is_underdetermined (vd0 :: rest)); [discriminate|].
    destruct vd0 as [v0 w0 | g1 g2 |]; cbv beta iota in E; [|discriminate|discriminate].
    destruct (all_determined_as v0 (Determined v0 w0 :: rest)) eqn:F; [|discriminate].
    injection E as E. subst v0.
    unfold all_determined_as in F. rewrite forallb_forall in F.
    intros vd Hin. specialize (F vd Hin).
    destruct vd as [v' w' | |]; simpl in F; try discriminate.
    apply V_eqb_spec in F. subst v'. exists w'. reflexivity.
  Qed.

  Lemma classify_all_determined : forall vds v,
      vds <> [] ->
      (forall vd, In vd vds -> exists w, vd = Determined v w) ->
      classify vds = FamRobust v.
  Proof.
    intros vds v Hne Hall.
    destruct vds as [|vd0 rest]; [exfalso; apply Hne; reflexivity|].
    unfold classify; cbv beta iota.
    assert (Hi : existsb is_inconsistent (vd0 :: rest) = false).
    { apply not_true_iff_false. intro Hx. apply existsb_exists in Hx.
      destruct Hx as [x [Hx Hxi]]. destruct (Hall x Hx) as [w ->].
      simpl in Hxi. discriminate. }
    rewrite Hi.
    assert (Hu : existsb is_underdetermined (vd0 :: rest) = false).
    { apply not_true_iff_false. intro Hx. apply existsb_exists in Hx.
      destruct Hx as [x [Hx Hxi]]. destruct (Hall x Hx) as [w ->].
      simpl in Hxi. discriminate. }
    rewrite Hu.
    assert (Ha : all_determined_as v (vd0 :: rest) = true).
    { unfold all_determined_as. apply forallb_forall. intros x Hx.
      destruct (Hall x Hx) as [w ->]. simpl. apply V_eqb_refl. }
    destruct (Hall vd0 (or_introl eq_refl)) as [w0 E0].
    rewrite E0 in Ha |- *. cbv beta iota. rewrite Ha. reflexivity.
  Qed.

  Lemma all_det_map : forall fam q v,
      (forall cs, In cs fam -> exists w, check cs q = Determined v w) ->
      forall vd, In vd (map (fun cs => check cs q) fam) -> exists w, vd = Determined v w.
  Proof.
    intros fam q v Hd vd Hin. apply in_map_iff in Hin.
    destruct Hin as [cs [<- Hin]]. apply Hd. exact Hin.
  Qed.

  Theorem family_robust_sound : forall fam q v,
      snd (family_check fam q) = FamRobust v -> robust_sem fam q v.
  Proof.
    intros fam q v E. rewrite family_check_status in E.
    apply classify_robust in E. destruct E as [Hne Hall].
    split.
    - intro Hf. subst fam. apply Hne. reflexivity.
    - intros cs Hin.
      assert (Hm : In (check cs q) (map (fun cs => check cs q) fam)).
      { apply in_map_iff. exists cs. split; [reflexivity | exact Hin]. }
      destruct (Hall _ Hm) as [w Hw].
      apply check_determined_sound in Hw. destruct Hw as [Hwf [_ Hq]].
      split; [exists w; exact Hwf | exact Hq].
  Qed.

  Theorem family_robust_complete : forall fam q v,
      robust_sem fam q v -> snd (family_check fam q) = FamRobust v.
  Proof.
    intros fam q v [Hne Hall]. rewrite family_check_status.
    apply classify_all_determined.
    - destruct fam as [|cs0 rest]; [exfalso; apply Hne; reflexivity|].
      simpl. discriminate.
    - apply all_det_map. intros cs Hin.
      apply check_complete_determined. apply Hall. exact Hin.
  Qed.

End Answerability.

Arguments mkCondition {H L}.
Arguments cond_label {H L}.
Arguments cond_holds {H L}.
Arguments compat {H L}.
Arguments fibre {H L}.
Arguments Determined {H V}.
Arguments Underdetermined {H V}.
Arguments Inconsistent {H V}.
Arguments FamEmpty {V}.
Arguments FamHasInconsistent {V}.
Arguments FamHasUnderdetermined {V}.
Arguments FamDivergent {V}.
Arguments FamRobust {V}.
