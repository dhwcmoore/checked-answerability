
val negb : bool -> bool

val app : 'a1 list -> 'a1 list -> 'a1 list

val add : int -> int -> int

val eqb : bool -> bool -> bool

module Nat :
 sig
  val ltb : int -> int -> bool
 end

val nth : int -> 'a1 list -> 'a1 -> 'a1

val map : ('a1 -> 'a2) -> 'a1 list -> 'a2 list

val flat_map : ('a1 -> 'a2 list) -> 'a1 list -> 'a2 list

val existsb : ('a1 -> bool) -> 'a1 list -> bool

val forallb : ('a1 -> bool) -> 'a1 list -> bool

val filter : ('a1 -> bool) -> 'a1 list -> 'a1 list

val find : ('a1 -> bool) -> 'a1 list -> 'a1 option

val seq : int -> int -> int list

type ('h, 'l) condition = { cond_label : 'l; cond_holds : ('h -> bool) }

val compat : ('a1, 'a2) condition list -> 'a1 -> bool

type ('h, 'v) verdict =
| Determined of 'v * 'h
| Underdetermined of 'h * 'h
| Inconsistent

val check :
  ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list -> ('a1 ->
  'a2) -> ('a1, 'a2) verdict

val valid_member : ('a1 -> bool) -> ('a1, 'a2) condition list -> 'a1 -> bool

val valid_split :
  ('a2 -> 'a2 -> bool) -> ('a1 -> bool) -> ('a1, 'a3) condition list -> ('a1
  -> 'a2) -> 'a1 -> 'a1 -> bool

val first_violation : ('a1, 'a2) condition list -> 'a1 -> 'a2 option

val contrary :
  ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1 -> 'a2) -> 'a2 -> 'a1 list

val exclusions :
  ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list -> ('a1 ->
  'a2) -> 'a2 -> ('a1 * 'a3 option) list

val contrary_in :
  ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list -> ('a1 ->
  'a2) -> 'a2 -> 'a1 list

type 'v family_status =
| FamEmpty
| FamHasInconsistent
| FamHasUnderdetermined
| FamDivergent
| FamRobust of 'v

val is_inconsistent : ('a1, 'a2) verdict -> bool

val is_underdetermined : ('a1, 'a2) verdict -> bool

val determined_as : ('a2 -> 'a2 -> bool) -> 'a2 -> ('a1, 'a2) verdict -> bool

val all_determined_as :
  ('a2 -> 'a2 -> bool) -> 'a2 -> ('a1, 'a2) verdict list -> bool

val classify :
  ('a2 -> 'a2 -> bool) -> ('a1, 'a2) verdict list -> 'a2 family_status

val family_check :
  ('a2 -> 'a2 -> bool) -> 'a1 list -> ('a1, 'a3) condition list list -> ('a1
  -> 'a2) -> ('a1, 'a2) verdict list * 'a2 family_status

type month =
| M0
| M1
| M2

type history = { prior : int; res0 : int; res1 : int; res2 : int;
                 fresh0 : bool; fresh1 : bool; fresh2 : bool;
                 visits_reliable : bool }

val res_at : history -> month -> int

val fresh_at : history -> month -> bool

val in_model : int -> history -> bool

val bools : bool list

val enum : int -> history list

type kind =
| Register
| Renewal
| HomeVisit

type record = { r_kind : kind; r_month : month; r_addr : int }

val record_ok : record -> history -> bool

type assumption =
| RenewalsCurrent
| VisitsFindResidence
| AtMostOneMove
| NoMove
| MovedInWindow
| PriorMatchesFirst

val moves : history -> int

val assumption_holds : assumption -> history -> bool

type answer =
| AAddr of int
| ABool of bool
| ANone

val answer_eqb : answer -> answer -> bool

type question =
| QNewestListed
| QLatestOfKind of kind
| QRuleSelects
| QResidence of month
| QOutside of month
| QMoved

val kind_eqb : kind -> kind -> bool

val last_opt : 'a1 list -> 'a1 option

val newest_listed : record list -> answer

val is_application : record -> bool

val rule_select : record list -> answer

val inside : bool list -> int -> bool

val eval_q : bool list -> record list -> question -> history -> answer

val is_world : question -> bool

val read_records : record list -> question -> answer option

type label =
| LRecord of int
| LAssumption of assumption

val record_conditions_from :
  int -> record list -> (history, label) condition list

val assumption_conditions : assumption list -> (history, label) condition list

val case_conditions :
  assumption list -> record list -> (history, label) condition list

val run :
  int -> bool list -> assumption list -> record list -> question -> (history,
  answer) verdict

val run_family :
  int -> bool list -> assumption list list -> record list -> question ->
  (history, answer) verdict list * answer family_status

val run_exclusions :
  int -> bool list -> assumption list -> record list -> question -> answer ->
  (history * label option) list

val contrary_before :
  int -> bool list -> assumption list -> record list -> question -> answer ->
  history list

val check_split :
  int -> bool list -> assumption list -> record list -> question -> history
  -> history -> bool

val check_member : int -> assumption list -> record list -> history -> bool
