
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

(** val mul : int -> int -> int **)

let rec mul = ( * )

(** val sub : int -> int -> int **)

let rec sub = fun n m -> Stdlib.max 0 (n-m)

(** val eqb : bool -> bool -> bool **)

let eqb b1 b2 =
  if b1 then b2 else if b2 then false else true

module Nat =
 struct
 end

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

(** val unit_amount : int **)

let unit_amount =
  Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    0)))))))))))))))))))

type history = { opening : int; dep0 : bool; dep1 : bool; dep2 : bool;
                 wd0 : bool; wd1 : bool; wd2 : bool; fresh0 : bool;
                 fresh1 : bool; fresh2 : bool; reliable : bool }

(** val dep_at : history -> month -> bool **)

let dep_at h = function
| M0 -> h.dep0
| M1 -> h.dep1
| M2 -> h.dep2

(** val wd_at : history -> month -> bool **)

let wd_at h = function
| M0 -> h.wd0
| M1 -> h.wd1
| M2 -> h.wd2

(** val fresh_at : history -> month -> bool **)

let fresh_at h = function
| M0 -> h.fresh0
| M1 -> h.fresh1
| M2 -> h.fresh2

(** val b2n : bool -> int **)

let b2n = function
| true -> Stdlib.Int.succ 0
| false -> 0

(** val deposits_to : history -> month -> int **)

let deposits_to h = function
| M0 -> b2n h.dep0
| M1 -> add (b2n h.dep0) (b2n h.dep1)
| M2 -> add (add (b2n h.dep0) (b2n h.dep1)) (b2n h.dep2)

(** val withdrawals_to : history -> month -> int **)

let withdrawals_to h = function
| M0 -> b2n h.wd0
| M1 -> add (b2n h.wd0) (b2n h.wd1)
| M2 -> add (add (b2n h.wd0) (b2n h.wd1)) (b2n h.wd2)

(** val closing : history -> month -> int **)

let closing h m =
  sub (add h.opening (mul unit_amount (deposits_to h m)))
    (mul unit_amount (withdrawals_to h m))

(** val openings : int list **)

let openings =
  (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    0)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))) :: ((Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    0)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))) :: ((Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
    0)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))) :: []))

(** val in_model : history -> bool **)

let in_model h =
  (||)
    ((||)
      ((=) h.opening (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ
        0)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))
      ((=) h.opening (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
        (Stdlib.Int.succ
        0))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))
    ((=) h.opening (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ (Stdlib.Int.succ
      (Stdlib.Int.succ
      0)))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))

(** val true_first : bool list **)

let true_first =
  true :: (false :: [])

(** val none_first : bool list **)

let none_first =
  false :: (true :: [])

(** val enum : history list **)

let enum =
  flat_map (fun o ->
    flat_map (fun rel ->
      flat_map (fun d0 ->
        flat_map (fun d1 ->
          flat_map (fun d2 ->
            flat_map (fun w0 ->
              flat_map (fun w1 ->
                flat_map (fun w2 ->
                  flat_map (fun f0 ->
                    flat_map (fun f1 ->
                      map (fun f2 -> { opening = o; dep0 = d0; dep1 = d1;
                        dep2 = d2; wd0 = w0; wd1 = w1; wd2 = w2; fresh0 = f0;
                        fresh1 = f1; fresh2 = f2; reliable = rel }) true_first)
                      true_first) true_first) none_first) none_first)
              none_first) none_first) none_first) none_first) true_first)
    openings

type record =
| Carried of int
| Statement of month * int
| BalanceConf of month * int
| DepositConf of month * bool
| WithdrawalConf of month * bool

(** val record_ok : record -> history -> bool **)

let record_ok r h =
  match r with
  | Carried b -> (=) h.opening b
  | Statement (m, b) ->
    (=) (if fresh_at h m then closing h m else h.opening) b
  | BalanceConf (m, b) -> (||) (negb h.reliable) ((=) (closing h m) b)
  | DepositConf (m, x) -> (||) (negb h.reliable) (eqb (dep_at h m) x)
  | WithdrawalConf (m, x) -> (||) (negb h.reliable) (eqb (wd_at h m) x)

type assumption =
| StatementsCurrent
| ConfirmationsReliable
| OneTransactionAMonth

(** val assumption_holds : assumption -> history -> bool **)

let assumption_holds a h =
  match a with
  | StatementsCurrent -> (&&) ((&&) h.fresh0 h.fresh1) h.fresh2
  | ConfirmationsReliable -> h.reliable
  | OneTransactionAMonth ->
    (&&) ((&&) (negb ((&&) h.dep0 h.wd0)) (negb ((&&) h.dep1 h.wd1)))
      (negb ((&&) h.dep2 h.wd2))

type answer =
| AAmount of int
| ABool of bool
| ANone

(** val answer_eqb : answer -> answer -> bool **)

let answer_eqb x y =
  match x with
  | AAmount a -> (match y with
                  | AAmount b -> (=) a b
                  | _ -> false)
  | ABool a -> (match y with
                | ABool b -> eqb a b
                | _ -> false)
  | ANone -> (match y with
              | ANone -> true
              | _ -> false)

type question =
| QLatestStatement
| QLatestConfirmation
| QClosing of month
| QDeposit of month
| QWithdrawal of month

(** val last_opt : 'a1 list -> 'a1 option **)

let rec last_opt = function
| [] -> None
| x :: rest -> (match rest with
                | [] -> Some x
                | _ :: _ -> last_opt rest)

(** val statement_amount : record -> int option **)

let statement_amount = function
| Statement (_, b) -> Some b
| _ -> None

(** val confirmation_amount : record -> int option **)

let confirmation_amount = function
| BalanceConf (_, b) -> Some b
| _ -> None

(** val latest_amount : (record -> int option) -> record list -> answer **)

let latest_amount sel e =
  match last_opt
          (flat_map (fun r ->
            match sel r with
            | Some b -> b :: []
            | None -> []) e) with
  | Some b -> AAmount b
  | None -> ANone

(** val eval_q : record list -> question -> history -> answer **)

let eval_q e q h =
  match q with
  | QLatestStatement -> latest_amount statement_amount e
  | QLatestConfirmation -> latest_amount confirmation_amount e
  | QClosing m -> AAmount (closing h m)
  | QDeposit m -> ABool (dep_at h m)
  | QWithdrawal m -> ABool (wd_at h m)

(** val is_world : question -> bool **)

let is_world = function
| QLatestStatement -> false
| QLatestConfirmation -> false
| _ -> true

(** val read_records : record list -> question -> answer option **)

let read_records e = function
| QLatestStatement -> Some (latest_amount statement_amount e)
| QLatestConfirmation -> Some (latest_amount confirmation_amount e)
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
    assumption list -> record list -> question -> (history, answer) verdict **)

let run a e q =
  check answer_eqb enum (case_conditions a e) (eval_q e q)

(** val run_family :
    assumption list list -> record list -> question -> (history, answer)
    verdict list * answer family_status **)

let run_family fam e q =
  family_check answer_eqb enum (map (fun a -> case_conditions a e) fam)
    (eval_q e q)

(** val run_exclusions :
    assumption list -> record list -> question -> answer -> (history * label
    option) list **)

let run_exclusions a e q v =
  exclusions answer_eqb enum (case_conditions a e) (eval_q e q) v

(** val contrary_before :
    assumption list -> record list -> question -> answer -> history list **)

let contrary_before a e q v =
  contrary_in answer_eqb enum (case_conditions a e) (eval_q e q) v

(** val check_split :
    assumption list -> record list -> question -> history -> history -> bool **)

let check_split a e q h1 h2 =
  valid_split answer_eqb in_model (case_conditions a e) (eval_q e q) h1 h2

(** val check_member : assumption list -> record list -> history -> bool **)

let check_member a e h =
  valid_member in_model (case_conditions a e) h
