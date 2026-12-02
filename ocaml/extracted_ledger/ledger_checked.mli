
val negb : bool -> bool

val app : 'a1 list -> 'a1 list -> 'a1 list

val add : int -> int -> int

val mul : int -> int -> int

val sub : int -> int -> int

val eqb : bool -> bool -> bool

module Nat :
 sig
 end

val map : ('a1 -> 'a2) -> 'a1 list -> 'a2 list

val flat_map : ('a1 -> 'a2 list) -> 'a1 list -> 'a2 list

val existsb : ('a1 -> bool) -> 'a1 list -> bool

val forallb : ('a1 -> bool) -> 'a1 list -> bool

val filter : ('a1 -> bool) -> 'a1 list -> 'a1 list

val find : ('a1 -> bool) -> 'a1 list -> 'a1 option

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

val unit_amount : int

type history = { opening : int; dep0 : bool; dep1 : bool; dep2 : bool;
                 wd0 : bool; wd1 : bool; wd2 : bool; fresh0 : bool;
                 fresh1 : bool; fresh2 : bool; reliable : bool }

val dep_at : history -> month -> bool

val wd_at : history -> month -> bool

val fresh_at : history -> month -> bool

val b2n : bool -> int

val deposits_to : history -> month -> int

val withdrawals_to : history -> month -> int

val closing : history -> month -> int

val openings : int list

val in_model : history -> bool

val true_first : bool list

val none_first : bool list

val enum : history list

type record =
| Carried of int
| Statement of month * int
| BalanceConf of month * int
| DepositConf of month * bool
| WithdrawalConf of month * bool

val record_ok : record -> history -> bool

type assumption =
| StatementsCurrent
| ConfirmationsReliable
| OneTransactionAMonth

val assumption_holds : assumption -> history -> bool

type answer =
| AAmount of int
| ABool of bool
| ANone

val answer_eqb : answer -> answer -> bool

type question =
| QLatestStatement
| QLatestConfirmation
| QClosing of month
| QDeposit of month
| QWithdrawal of month

val last_opt : 'a1 list -> 'a1 option

val statement_amount : record -> int option

val confirmation_amount : record -> int option

val latest_amount : (record -> int option) -> record list -> answer

val eval_q : record list -> question -> history -> answer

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
  assumption list -> record list -> question -> (history, answer) verdict

val run_family :
  assumption list list -> record list -> question -> (history, answer)
  verdict list * answer family_status

val run_exclusions :
  assumption list -> record list -> question -> answer -> (history * label
  option) list

val contrary_before :
  assumption list -> record list -> question -> answer -> history list

val check_split :
  assumption list -> record list -> question -> history -> history -> bool

val check_member : assumption list -> record list -> history -> bool
