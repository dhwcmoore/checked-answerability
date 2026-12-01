
(** val negb : bool -> bool **)

let negb = function
| true -> false
| false -> true

(** val app : 'a1 list -> 'a1 list -> 'a1 list **)

let rec app l m =
  match l with
  | [] -> m
  | a :: l1 -> a :: (app l1 m)

(** val add : int -> int -> int **)

let rec add = (+)

(** val eqb : bool -> bool -> bool **)

let eqb b1 b2 =
  if b1 then b2 else if b2 then false else true

module Nat =
 struct
  (** val ltb : int -> int -> bool **)

  let ltb n m =
    (<=) (Stdlib.Int.succ n) m
 end

(** val nth : int -> 'a1 list -> 'a1 -> 'a1 **)

let rec nth n l default =
  (fun fO fS n -> if n=0 then fO () else fS (n-1))
    (fun _ -> match l with
              | [] -> default
              | x :: _ -> x)
    (fun m -> match l with
              | [] -> default
              | _ :: t -> nth m t default)
    n

(** val map : ('a1 -> 'a2) -> 'a1 list -> 'a2 list **)

let rec map f = function
| [] -> []
| a :: t -> (f a) :: (map f t)

(** val flat_map : ('a1 -> 'a2 list) -> 'a1 list -> 'a2 list **)

let rec flat_map f = function
| [] -> []
| x :: t -> app (f x) (flat_map f t)

(** val existsb : ('a1 -> bool) -> 'a1 list -> bool **)

let rec existsb f = function
| [] -> false
| a :: l0 -> (||) (f a) (existsb f l0)

(** val forallb : ('a1 -> bool) -> 'a1 list -> bool **)

let rec forallb f = function
| [] -> true
| a :: l0 -> (&&) (f a) (forallb f l0)

(** val filter : ('a1 -> bool) -> 'a1 list -> 'a1 list **)

let rec filter f = function
| [] -> []
| x :: l0 -> if f x then x :: (filter f l0) else filter f l0

(** val find : ('a1 -> bool) -> 'a1 list -> 'a1 option **)

let rec find f = function
| [] -> None
| x :: tl -> if f x then Some x else find f tl

(** val seq : int -> int -> int list **)

let rec seq start len =
  (fun fO fS n -> if n=0 then fO () else fS (n-1))
    (fun _ -> [])
    (fun len0 -> start :: (seq (Stdlib.Int.succ start) len0))
    len

type ('h, 'l) condition = { cond_label : 'l; cond_holds : ('h -> bool) }

(** val compat : ('a1, 'a2) condition list -> 'a1 -> bool **)

let compat cs h =
  forallb (fun c -> c.cond_holds h) cs

type ('h, 'v) verdict =
| Determined of 'v * 'h
| Underdetermined of 'h * 'h
| Inconsistent

(** val check :
    ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list -> ('a1 ->
    'a2) -> ('a1, 'a2) verdict **)

let check v_eqb enum0 cs q =
  match filter (compat cs) enum0 with
  | [] -> Inconsistent
  | h :: rest ->
    (match find (fun h' -> negb (v_eqb (q h') (q h))) rest with
     | Some h' -> Underdetermined (h, h')
     | None -> Determined ((q h), h))

(** val valid_member :
    ('a1 -> bool) -> ('a1, 'a2) condition list -> 'a1 -> bool **)

let valid_member in_model0 cs h =
  (&&) (in_model0 h) (compat cs h)

(** val valid_split :
    ('a2 -> 'a2 -> bool) -> ('a1 -> bool) -> ('a1, 'a3) condition list ->
    ('a1 -> 'a2) -> 'a1 -> 'a1 -> bool **)

let valid_split v_eqb in_model0 cs q h1 h2 =
  (&&) ((&&) (valid_member in_model0 cs h1) (valid_member in_model0 cs h2))
    (negb (v_eqb (q h1) (q h2)))

(** val first_violation : ('a1, 'a2) condition list -> 'a1 -> 'a2 option **)

let rec first_violation cs h =
  match cs with
  | [] -> None
  | c :: rest ->
    if c.cond_holds h then first_violation rest h else Some c.cond_label

(** val contrary :
    ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1 -> 'a2) -> 'a2 -> 'a1 list **)

let contrary v_eqb enum0 q v =
  filter (fun h -> negb (v_eqb (q h) v)) enum0

(** val exclusions :
    ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list -> ('a1 ->
    'a2) -> 'a2 -> ('a1 * 'a3 option) list **)

let exclusions v_eqb enum0 cs q v =
  map (fun h -> (h, (first_violation cs h))) (contrary v_eqb enum0 q v)

(** val contrary_in :
    ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list -> ('a1 ->
    'a2) -> 'a2 -> 'a1 list **)

let contrary_in v_eqb enum0 cs q v =
  filter (fun h -> (&&) (compat cs h) (negb (v_eqb (q h) v))) enum0

type 'v family_status =
| FamEmpty
| FamHasInconsistent
| FamHasUnderdetermined
| FamDivergent
| FamRobust of 'v

(** val is_inconsistent : ('a1, 'a2) verdict -> bool **)

let is_inconsistent = function
| Inconsistent -> true
| _ -> false

(** val is_underdetermined : ('a1, 'a2) verdict -> bool **)

let is_underdetermined = function
| Underdetermined (_, _) -> true
| _ -> false

(** val determined_as :
    ('a2 -> 'a2 -> bool) -> 'a2 -> ('a1, 'a2) verdict -> bool **)

let determined_as v_eqb v = function
| Determined (v', _) -> v_eqb v' v
| _ -> false

(** val all_determined_as :
    ('a2 -> 'a2 -> bool) -> 'a2 -> ('a1, 'a2) verdict list -> bool **)

let all_determined_as v_eqb v vds =
  forallb (determined_as v_eqb v) vds

(** val classify :
    ('a2 -> 'a2 -> bool) -> ('a1, 'a2) verdict list -> 'a2 family_status **)

let classify v_eqb vds = match vds with
| [] -> FamEmpty
| vd0 :: _ ->
  if existsb is_inconsistent vds
  then FamHasInconsistent
  else if existsb is_underdetermined vds
       then FamHasUnderdetermined
       else (match vd0 with
             | Determined (v, _) ->
               if all_determined_as v_eqb v vds
               then FamRobust v
               else FamDivergent
             | _ -> FamDivergent)

(** val family_check :
    ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list list ->
    ('a1 -> 'a2) -> ('a1, 'a2) verdict list * 'a2 family_status **)

let family_check v_eqb enum0 fam q =
  let vds = map (fun cs -> check v_eqb enum0 cs q) fam in
  (vds, (classify v_eqb vds))

type month =
| M0
| M1
| M2

type history = { prior : int; res0 : int; res1 : int; res2 : int;
                 fresh0 : bool; fresh1 : bool; fresh2 : bool;
                 visits_reliable : bool }

(** val res_at : history -> month -> int **)

let res_at h = function
| M0 -> h.res0
| M1 -> h.res1
| M2 -> h.res2

(** val fresh_at : history -> month -> bool **)

let fresh_at h = function
| M0 -> h.fresh0
| M1 -> h.fresh1
| M2 -> h.fresh2

(** val in_model : int -> history -> bool **)

let in_model n h =
  (&&)
    ((&&) ((&&) (Nat.ltb h.prior n) (Nat.ltb h.res0 n)) (Nat.ltb h.res1 n))
    (Nat.ltb h.res2 n)

(** val bools : bool list **)

let bools =
  true :: (false :: [])

(** val enum : int -> history list **)

let enum n =
  flat_map (fun p ->
    flat_map (fun r0 ->
      flat_map (fun r1 ->
        flat_map (fun r2 ->
          flat_map (fun f0 ->
            flat_map (fun f1 ->
              flat_map (fun f2 ->
                map (fun vr -> { prior = p; res0 = r0; res1 = r1; res2 = r2;
                  fresh0 = f0; fresh1 = f1; fresh2 = f2; visits_reliable =
                  vr }) bools) bools) bools) bools) (seq 0 n)) (seq 0 n))
      (seq 0 n)) (seq 0 n)

type kind =
| Register
| Renewal
| HomeVisit

type record = { r_kind : kind; r_month : month; r_addr : int }

(** val record_ok : record -> history -> bool **)

let record_ok r h =
  match r.r_kind with
  | Register -> (=) (res_at h r.r_month) r.r_addr
  | Renewal ->
    (=) (if fresh_at h r.r_month then res_at h r.r_month else h.prior)
      r.r_addr
  | HomeVisit ->
    (||) (negb h.visits_reliable) ((=) (res_at h r.r_month) r.r_addr)

type assumption =
| RenewalsCurrent
| VisitsFindResidence
| AtMostOneMove
| NoMove
| MovedInWindow
| PriorMatchesFirst

(** val moves : history -> int **)

let moves h =
  add (if (=) h.res0 h.res1 then 0 else Stdlib.Int.succ 0)
    (if (=) h.res1 h.res2 then 0 else Stdlib.Int.succ 0)

(** val assumption_holds : assumption -> history -> bool **)

let assumption_holds a h =
  match a with
  | RenewalsCurrent -> (&&) ((&&) h.fresh0 h.fresh1) h.fresh2
  | VisitsFindResidence -> h.visits_reliable
  | AtMostOneMove -> (<=) (moves h) (Stdlib.Int.succ 0)
  | NoMove -> (=) (moves h) 0
  | MovedInWindow -> negb ((=) (moves h) 0)
  | PriorMatchesFirst -> (=) h.prior h.res0

type answer =
| AAddr of int
| ABool of bool
| ANone

(** val answer_eqb : answer -> answer -> bool **)

let answer_eqb x y =
  match x with
  | AAddr a -> (match y with
                | AAddr b -> (=) a b
                | _ -> false)
  | ABool a -> (match y with
                | ABool b -> eqb a b
                | _ -> false)
  | ANone -> (match y with
              | ANone -> true
              | _ -> false)

type question =
| QNewestListed
| QLatestOfKind of kind
| QRuleSelects
| QResidence of month
| QOutside of month
| QMoved

(** val kind_eqb : kind -> kind -> bool **)

let kind_eqb a b =
  match a with
  | Register -> (match b with
                 | Register -> true
                 | _ -> false)
  | Renewal -> (match b with
                | Renewal -> true
                | _ -> false)
  | HomeVisit -> (match b with
                  | HomeVisit -> true
                  | _ -> false)

(** val last_opt : 'a1 list -> 'a1 option **)

let rec last_opt = function
| [] -> None
| x :: rest -> (match rest with
                | [] -> Some x
                | _ :: _ -> last_opt rest)

(** val newest_listed : record list -> answer **)

let newest_listed e =
  match last_opt e with
  | Some r -> AAddr r.r_addr
  | None -> ANone

(** val is_application : record -> bool **)

let is_application r =
  match r.r_kind with
  | HomeVisit -> false
  | _ -> true

(** val rule_select : record list -> answer **)

let rule_select e =
  newest_listed (filter is_application e)

(** val inside : bool list -> int -> bool **)

let inside flags a =
  nth a flags false

(** val eval_q : bool list -> record list -> question -> history -> answer **)

let eval_q flags e q h =
  match q with
  | QNewestListed -> newest_listed e
  | QLatestOfKind k -> newest_listed (filter (fun r -> kind_eqb r.r_kind k) e)
  | QRuleSelects -> rule_select e
  | QResidence m -> AAddr (res_at h m)
  | QOutside m -> ABool (negb (inside flags (res_at h m)))
  | QMoved -> ABool (negb ((=) (moves h) 0))

(** val is_world : question -> bool **)

let is_world = function
| QNewestListed -> false
| QLatestOfKind _ -> false
| QRuleSelects -> false
| _ -> true

(** val read_records : record list -> question -> answer option **)

let read_records e = function
| QNewestListed -> Some (newest_listed e)
| QLatestOfKind k ->
  Some (newest_listed (filter (fun r -> kind_eqb r.r_kind k) e))
| QRuleSelects -> Some (rule_select e)
| _ -> None

type label =
| LRecord of int
| LAssumption of assumption

(** val record_conditions_from :
    int -> record list -> (history, label) condition list **)

let rec record_conditions_from i = function
| [] -> []
| r :: rest ->
  { cond_label = (LRecord i); cond_holds =
    (record_ok r) } :: (record_conditions_from (Stdlib.Int.succ i) rest)

(** val assumption_conditions :
    assumption list -> (history, label) condition list **)

let assumption_conditions a =
  map (fun a0 -> { cond_label = (LAssumption a0); cond_holds =
    (assumption_holds a0) }) a

(** val case_conditions :
    assumption list -> record list -> (history, label) condition list **)

let case_conditions a e =
  app (record_conditions_from 0 e) (assumption_conditions a)

(** val run :
    int -> bool list -> assumption list -> record list -> question ->
    (history, answer) verdict **)

let run n flags a e q =
  check answer_eqb (enum n) (case_conditions a e) (eval_q flags e q)

(** val run_family :
    int -> bool list -> assumption list list -> record list -> question ->
    (history, answer) verdict list * answer family_status **)

let run_family n flags fam e q =
  family_check answer_eqb (enum n) (map (fun a -> case_conditions a e) fam)
    (eval_q flags e q)

(** val run_exclusions :
    int -> bool list -> assumption list -> record list -> question -> answer
    -> (history * label option) list **)

let run_exclusions n flags a e q v =
  exclusions answer_eqb (enum n) (case_conditions a e) (eval_q flags e q) v

(** val contrary_before :
    int -> bool list -> assumption list -> record list -> question -> answer
    -> history list **)

let contrary_before n flags a e q v =
  contrary_in answer_eqb (enum n) (case_conditions a e) (eval_q flags e q) v

(** val check_split :
    int -> bool list -> assumption list -> record list -> question -> history
    -> history -> bool **)

let check_split n flags a e q h1 h2 =
  valid_split answer_eqb (in_model n) (case_conditions a e)
    (eval_q flags e q) h1 h2

(** val check_member :
    int -> assumption list -> record list -> history -> bool **)

let check_member n a e h =
  valid_member (in_model n) (case_conditions a e) h
