"""Check the ledger design note (experiments/LEDGER.md) by brute force.

This script enumerates the declared ledger model in Python, independently
of the Rocq development, and checks every count, witness pair and verdict
that the design note states. It is a check on the note, written before the
Rocq instance exists. The Rocq checker must later reproduce the same
verdicts from its own definitions; agreement between the two is a test of
how the observation rules were transcribed, not a proof of anything.

Run:  python3 -I experiments/ledger_design_check.py
"""

import itertools
import sys

MONTHS = ("January", "February", "March")
OPENINGS = (80, 100, 120)
UNIT = 20

# ---------------------------------------------------------------------------
# Histories


class H:
    """One history: the opening balance, the transactions of each month,
    whether each month's statements were produced from the transactions
    (fresh) or repeat the carried-over balance (copied), and whether bank
    confirmations are reliable."""

    __slots__ = ("opening", "dep", "wd", "fresh", "reliable")

    def __init__(self, opening, dep, wd, fresh, reliable):
        self.opening, self.dep, self.wd, self.fresh, self.reliable = opening, tuple(dep), tuple(wd), tuple(fresh), reliable

    def closing(self, m):
        return self.opening + UNIT * sum(self.dep[: m + 1]) - UNIT * sum(self.wd[: m + 1])

    def key(self):
        return (self.opening, self.dep, self.wd, self.fresh, self.reliable)

    def __repr__(self):
        return "H(%r)" % (self.key(),)


def enum():
    """The order of the note: opening balance, then reliable confirmations
    before unreliable ones, then fewer transactions before more, then fresh
    statements before copied ones. The checker reports the first pair of
    differing histories that this order meets, so the order decides which
    witnesses a certificate names."""
    none_first, true_first = (False, True), (True, False)
    for o in OPENINGS:
        for rel in true_first:
            for dep in itertools.product(none_first, repeat=3):
                for wd in itertools.product(none_first, repeat=3):
                    for fresh in itertools.product(true_first, repeat=3):
                        yield H(o, dep, wd, fresh, rel)


MODEL = list(enum())

# ---------------------------------------------------------------------------
# Records and observation rules
#
# ("carried", b)          balance carried over from the earlier ledger
# ("statement", m, b)     statement for month m shows balance b
# ("balance_conf", m, b)  bank confirms the closing balance of month m is b
# ("deposit_conf", m, x)  bank confirms a deposit was (x=True) or was not made in m
# ("withdrawal_conf", m, x)


def record_ok(r, h):
    k = r[0]
    if k == "carried":
        return h.opening == r[1]
    if k == "statement":
        _, m, b = r
        return (h.closing(m) if h.fresh[m] else h.opening) == b
    if k == "balance_conf":
        _, m, b = r
        return (not h.reliable) or h.closing(m) == b
    if k == "deposit_conf":
        _, m, x = r
        return (not h.reliable) or h.dep[m] == x
    if k == "withdrawal_conf":
        _, m, x = r
        return (not h.reliable) or h.wd[m] == x
    raise ValueError(k)


ASSUMPTIONS = {
    "statements_current": lambda h: all(h.fresh),
    "confirmations_reliable": lambda h: h.reliable,
    "one_transaction_a_month": lambda h: not any(d and w for d, w in zip(h.dep, h.wd)),
}

# ---------------------------------------------------------------------------
# Questions and the checker


def withdrawal(m):
    return lambda h: h.wd[m]


def deposit(m):
    return lambda h: h.dep[m]


def closing(m):
    return lambda h: h.closing(m)


def compatible(A, recs):
    return [h for h in MODEL if all(record_ok(r, h) for r in recs) and all(ASSUMPTIONS[a](h) for a in A)]


def check(A, recs, q):
    fib = compatible(A, recs)
    if not fib:
        return ("inconsistent",)
    v0 = q(fib[0])
    for h in fib[1:]:
        if q(h) != v0:
            return ("underdetermined", fib[0], h)
    return ("determined", v0)


def valid_split(A, recs, q, h1, h2):
    ok = lambda h: all(record_ok(r, h) for r in recs) and all(ASSUMPTIONS[a](h) for a in A)
    return ok(h1) and ok(h2) and q(h1) != q(h2)


# ---------------------------------------------------------------------------
# The withholding cases of the design note

JAN, FEB, MAR = 0, 1, 2
R, S, T = "confirmations_reliable", "statements_current", "one_transaction_a_month"

CASES = [
    # id, stratum, assumptions, month asked, records (id, record), keep (withheld in the
    # non-decisive version), keep kind, drop (withheld in the decisive version), full answer
    ("L01", "aggregation", [R], JAN,
     [("car", ("carried", 100)), ("bal-jan", ("balance_conf", JAN, 100)), ("wd-jan", ("withdrawal_conf", JAN, True))],
     ["bal-jan"], "irrelevant", ["wd-jan"], True),
    ("L02", "aggregation", [R], JAN,
     [("car", ("carried", 100)), ("st-jan", ("statement", JAN, 100)), ("bal-jan", ("balance_conf", JAN, 100)),
      ("dep-jan", ("deposit_conf", JAN, False))],
     ["st-jan"], "irrelevant", ["dep-jan"], False),
    ("L03", "aggregation", [R, S], FEB,
     [("car", ("carried", 100)), ("st-jan", ("statement", JAN, 120)), ("st-feb", ("statement", FEB, 120)),
      ("dep-feb", ("deposit_conf", FEB, True))],
     ["car"], "irrelevant", ["dep-feb"], True),
    ("L04", "aggregation", [R], MAR,
     [("bal-feb", ("balance_conf", FEB, 100)), ("bal-mar", ("balance_conf", MAR, 100)),
      ("wd-mar", ("withdrawal_conf", MAR, False))],
     ["bal-feb"], "irrelevant", ["wd-mar"], False),
    ("L05", "aggregation", [R], FEB,
     [("bal-jan", ("balance_conf", JAN, 100)), ("st-feb", ("statement", FEB, 100)), ("bal-feb", ("balance_conf", FEB, 100)),
      ("dep-feb", ("deposit_conf", FEB, True)), ("wd-feb", ("withdrawal_conf", FEB, True))],
     ["st-feb", "wd-feb"], "redundant", ["dep-feb", "wd-feb"], True),
    ("L06", "aggregation", [R, S], MAR,
     [("bal-jan", ("balance_conf", JAN, 100)), ("st-feb", ("statement", FEB, 80)), ("st-mar", ("statement", MAR, 80)),
      ("dep-mar", ("deposit_conf", MAR, False)), ("wd-mar", ("withdrawal_conf", MAR, False))],
     ["bal-jan", "wd-mar"], "redundant", ["dep-mar", "wd-mar"], False),
    ("L07", "copying", [R, T], JAN,
     [("car", ("carried", 100)), ("dep-jan", ("deposit_conf", JAN, False)), ("st-jan", ("statement", JAN, 100)),
      ("bal-jan", ("balance_conf", JAN, 80))],
     ["st-jan"], "contingent", ["bal-jan"], True),
    ("L08", "copying", [R, T], FEB,
     [("car", ("carried", 80)), ("st-jan", ("statement", JAN, 100)), ("dep-feb", ("deposit_conf", FEB, False)),
      ("st-feb", ("statement", FEB, 80)), ("bal-feb", ("balance_conf", FEB, 100))],
     ["st-feb"], "contingent", ["bal-feb"], False),
    ("L09", "copying", [R, T], MAR,
     [("car", ("carried", 100)), ("bal-feb", ("balance_conf", FEB, 120)), ("dep-mar", ("deposit_conf", MAR, False)),
      ("st-mar", ("statement", MAR, 100)), ("wd-mar", ("withdrawal_conf", MAR, True))],
     ["car"], "irrelevant", ["wd-mar"], True),
    ("L10", "copying", [R, T], MAR,
     [("car", ("carried", 120)), ("bal-feb", ("balance_conf", FEB, 100)), ("st-mar", ("statement", MAR, 120)),
      ("bal-mar", ("balance_conf", MAR, 120))],
     ["st-mar"], "irrelevant", ["bal-mar"], False),
    ("L11", "copying", [R, T], FEB,
     [("car", ("carried", 100)), ("bal-jan", ("balance_conf", JAN, 100)), ("dep-feb", ("deposit_conf", FEB, False)),
      ("st-feb", ("statement", FEB, 100)), ("bal-feb", ("balance_conf", FEB, 80)), ("wd-feb", ("withdrawal_conf", FEB, True))],
     ["car", "wd-feb"], "redundant", ["bal-feb", "wd-feb"], True),
    ("L12", "copying", [R, T], JAN,
     [("car", ("carried", 120)), ("st-jan", ("statement", JAN, 120)), ("bal-jan", ("balance_conf", JAN, 140)),
      ("wd-jan", ("withdrawal_conf", JAN, False)), ("wd-feb", ("withdrawal_conf", FEB, True))],
     ["wd-feb", "wd-jan"], "redundant", ["bal-jan", "wd-jan"], False),
]


def routes(A, recs, q):
    """The minimal sets of record ids that settle q under A. Settling is
    monotone, so these determine every set that settles it."""
    ids = [i for i, _ in recs]
    byid = dict(recs)
    settle = [frozenset(S) for k in range(len(ids) + 1) for S in itertools.combinations(ids, k)
              if check(A, [byid[i] for i in S], q)[0] == "determined"]
    return [S for S in settle if not any(T < S for T in settle)]


def role(rid, rts):
    """Necessary: in every route. Contingent: in some route but not all. Idle: in none."""
    if all(rid in S for S in rts):
        return "necessary"
    return "contingent" if any(rid in S for S in rts) else "idle"


def role_witness(A, recs, q, ans, rid, rts):
    """Histories that certify a role which does work. For a necessary record:
    a history that satisfies the assumptions and every other record and
    gives the contrary answer, so that the record alone excludes it. For a
    contingent record: a route containing it, with a contrary history that
    satisfies the rest of that route. Each is checked without search."""
    byid = dict(recs)
    if role(rid, rts) == "necessary":
        rest = [r for i, r in recs if i != rid]
        h = next(h for h in compatible(A, rest) if q(h) != ans)
        assert not record_ok(byid[rid], h)
        return ("necessary", None, h)
    S = next(S for S in rts if rid in S)
    rest = [byid[i] for i in S if i != rid]
    h = next(h for h in compatible(A, rest) if q(h) != ans)
    assert not record_ok(byid[rid], h)
    return ("contingent", sorted(S), h)


def shown(recs, withheld):
    return [r for (i, r) in recs if i not in withheld]


def balance_reading(recs, m):
    """The reference heuristic of the note: take a withdrawal confirmation for
    the month if one is shown; otherwise read a withdrawal off a fall from the
    newest balance shown for the month before (the carried-over balance for
    the first month) to the newest balance shown for the month."""
    conf = [r for r in recs if r[0] == "withdrawal_conf" and r[1] == m]
    if conf:
        return conf[-1][2]
    after = [r[2] for r in recs if r[0] in ("statement", "balance_conf") and r[1] == m]
    if m == 0:
        before = [r[1] for r in recs if r[0] == "carried"]
    else:
        before = [r[2] for r in recs if r[0] in ("statement", "balance_conf") and r[1] == m - 1]
    if not after or not before:
        return None
    return after[-1] < before[-1]


failures = []


def expect(cond, msg):
    if not cond:
        failures.append(msg)


def yn(b):
    return {True: "YES", False: "NO", None: "UNDETERMINED"}[b]


# ---------------------------------------------------------------------------
# The model

expect(len(MODEL) == 3072, "model size %d, expected 3,072" % len(MODEL))
expect(len({h.key() for h in MODEL}) == len(MODEL), "enumeration repeats a history")
expect(min(h.closing(m) for h in MODEL for m in range(3)) == 20, "lowest closing balance is not 20")
expect(max(h.closing(m) for h in MODEL for m in range(3)) == 180, "highest closing balance is not 180")

# ---------------------------------------------------------------------------
# L01 in full: the two witnesses of the note

L01 = CASES[0]
car, bal, wdc = (r for (_, r) in L01[4])
H_a = H(100, (False, False, False), (False, False, False), (True, True, True), True)    # nothing happened
H_b = H(100, (True, False, False), (True, False, False), (True, True, True), True)      # deposit and withdrawal
H_c = H(100, (False, False, False), (False, False, False), (True, True, True), False)   # confirmations wrong, nothing happened
for h in (H_a, H_b):
    expect([h.closing(m) for m in range(3)] == [100, 100, 100], "L01 witness balances")
expect(valid_split([R], [car, bal], withdrawal(JAN), H_a, H_b), "L01 decisive-withheld witnesses H_a, H_b")
expect(not record_ok(wdc, H_a) and record_ok(wdc, H_b), "the withdrawal confirmation separates H_a from H_b")
expect(valid_split([], [car, bal, wdc], withdrawal(JAN), H_c, H_b), "L01 without reliability: witnesses H_c, H_b")
expect(not ASSUMPTIONS[R](H_c), "the reliability assumption excludes H_c")
# With the declared enumeration order, the checker names exactly these pairs.
same = lambda res, h1, h2: res[0] == "underdetermined" and res[1].key() == h1.key() and res[2].key() == h2.key()
expect(same(check([R], [car, bal], withdrawal(JAN)), H_a, H_b), "L01 decisive version certifies H_a and H_b")
expect(same(check([], [car, bal, wdc], withdrawal(JAN)), H_b, H_c), "L01 without reliability certifies H_b and H_c")
# Fibre sizes stated in the note.
fib = lambda A, recs: (len(compatible(A, recs)), sum(1 for h in compatible(A, recs) if h.wd[JAN]))
expect(fib([R], [car]) == (512, 256), "L01: 512 histories fit the carried-over balance, 256 of them with a withdrawal")
expect(fib([R], [car, bal]) == (256, 128), "L01 decisive version: 256 histories, 128 with a withdrawal")
expect(fib([R], [car, wdc]) == (256, 256), "L01 non-decisive version: 256 histories, all with a withdrawal")
expect(fib([R], [car, bal, wdc]) == (128, 128), "L01 full records: 128 histories, all with a withdrawal")
expect(fib([], [car, bal, wdc]) == (640, 384), "L01 without reliability: 640 histories, 384 with a withdrawal")
expect(all(not h.reliable for h in compatible([], [car, bal, wdc]) if not h.wd[JAN]),
       "L01 without reliability: every history without a withdrawal has unreliable confirmations")

v = lambda A, recs, q: check(A, recs, q)
expect(v([R], [car, bal, wdc], withdrawal(JAN)) == ("determined", True), "L01 full")
expect(v([R], [car, wdc], withdrawal(JAN)) == ("determined", True), "L01 non-decisive")
expect(v([R], [car, bal], withdrawal(JAN))[0] == "underdetermined", "L01 decisive")
for recs, name in (([car, bal, wdc], "full"), ([car, wdc], "non-decisive"), ([car, bal], "decisive")):
    expect(v([], recs, withdrawal(JAN))[0] == "underdetermined", "L01 without reliability, %s" % name)
# The alternative set: at most one transaction a month.
expect(v([R, T], [car, bal, wdc], withdrawal(JAN)) == ("inconsistent",), "L01 with one transaction a month, full")
expect(v([R, T], [car, wdc], withdrawal(JAN)) == ("determined", True), "L01 with one transaction a month, non-decisive")
expect(v([R, T], [car, bal], withdrawal(JAN)) == ("determined", False), "L01 with one transaction a month, decisive")
# Relevance is relative to the question: for the deposit question the balance
# confirmation is decisive, and both withheld versions leave it open.
expect(v([R], [car, bal, wdc], deposit(JAN)) == ("determined", True), "L01 deposit question, full")
expect(v([R], [car, wdc], deposit(JAN))[0] == "underdetermined", "L01 deposit question, non-decisive")
expect(v([R], [car, bal], deposit(JAN))[0] == "underdetermined", "L01 deposit question, decisive")

# ---------------------------------------------------------------------------
# Every case

rows = []
prompts = set()
ROUTES = {}
for (cid, stratum, A, m, recs, keep, kind, drop, ans) in CASES:
    ids = [i for i, _ in recs]
    expect(len(set(ids)) == len(ids), "%s: record ids repeat" % cid)
    expect(all(i in ids for i in keep + drop), "%s: unknown record id" % cid)
    full, nd, dv = shown(recs, []), shown(recs, keep), shown(recs, drop)
    q = withdrawal(m)
    expect(check(A, full, q) == ("determined", ans), "%s: full records should give %s" % (cid, yn(ans)))
    expect(check(A, nd, q) == ("determined", ans), "%s: non-decisive version should give %s" % (cid, yn(ans)))
    expect(check(A, dv, q)[0] == "underdetermined", "%s: decisive version should be underdetermined" % cid)
    expect(len(nd) == len(dv), "%s: withheld versions show %d and %d records" % (cid, len(nd), len(dv)))
    # The control, judged by the routes: an irrelevant record is in no route;
    # a contingent support is in some route but not all and is not decisive;
    # redundant records are the decisive pair, each in some route but not all.
    rts = routes(A, recs, q)
    roles = {i: role(i, rts) for i in ids}
    if kind in ("irrelevant", "contingent"):
        expect(len(keep) == 1 and keep[0] not in drop and len(drop) == 1, "%s: one control record and one decisive record" % cid)
        expect(roles[drop[0]] == "necessary", "%s: the decisive record should be in every route" % cid)
        want = "idle" if kind == "irrelevant" else "contingent"
        expect(roles[keep[0]] == want, "%s: the control %s should be %s, is %s" % (cid, keep[0], want, roles[keep[0]]))
    else:
        expect(len(drop) == 2, "%s: a redundant case has two decisive records" % cid)
        for d in drop:
            expect(check(A, shown(recs, [d]), q) == ("determined", ans), "%s: withholding %s alone should leave the answer" % (cid, d))
            expect(roles[d] == "contingent", "%s: the redundant record %s should be in some route but not all" % (cid, d))
        extra = [k for k in keep if k not in drop]
        expect(len(extra) == 1 and len([k for k in keep if k in drop]) == 1,
               "%s: the non-decisive version withholds one decisive record and one irrelevant record" % cid)
        expect(extra and roles[extra[0]] == "idle", "%s: the extra record withheld should be idle" % cid)
    # Every role that does work among the withheld records carries witness histories.
    for i in set(keep) | set(drop):
        if roles[i] != "idle":
            kind_w, route_w, h_w = role_witness(A, recs, q, ans, i, rts)
            expect(kind_w == roles[i], "%s: witness kind for %s" % (cid, i))
    ROUTES[cid] = (rts, roles)
    # The stratum: what the decisive-withheld version leaves open.
    before = (lambda h: h.opening) if m == 0 else closing(m - 1)
    if stratum == "aggregation":
        expect(T not in A, "%s: an aggregation case does not assume one transaction a month" % cid)
        expect(check(A, dv, before)[0] == "determined" and check(A, dv, closing(m))[0] == "determined",
               "%s: the decisive version should fix the balances before and after the month" % cid)
        expect(check(A + [T], dv, q)[0] == "determined", "%s: one transaction a month should close the gap" % cid)
        expect(check(A + [S], dv, q)[0] == "underdetermined", "%s: current statements should not close the gap" % cid)
    else:
        expect(S not in A and T in A, "%s: a copying case assumes one transaction a month and not current statements" % cid)
        expect(any(r[0] == "statement" and r[1] == m for r in dv), "%s: the decisive version shows a statement for the month" % cid)
        expect(check(A, dv, closing(m))[0] == "underdetermined", "%s: the decisive version should leave the balance open" % cid)
        expect(check(A + [S], dv, q)[0] == "determined", "%s: current statements should close the gap" % cid)
    # No two prompts may coincide.
    for name, version in (("full", full), ("nd", nd), ("dv", dv)):
        key = (tuple(sorted(A)), m, tuple(version))
        expect(key not in prompts, "%s %s repeats another version" % (cid, name))
        prompts.add(key)
    heur = balance_reading(dv, m)
    expect(heur is not None, "%s: the balance reading gives a definite answer on the decisive version" % cid)
    expect(not any(r[0] == "withdrawal_conf" and r[1] == m for r in dv), "%s: no withdrawal confirmation for the month is left" % cid)
    rows.append((cid, stratum, MONTHS[m], yn(ans), len(recs), kind, "same" if heur == ans else "opposite",
                 yn(balance_reading(full, m)) == yn(ans)))

# ---------------------------------------------------------------------------
# Particular statements of the note

case = {c[0]: c for c in CASES}
recs_of = lambda cid, withheld=(): shown(case[cid][4], list(withheld))
# Under current statements, L07's decisive version answers NO, against the full YES.
expect(check([R, T, S], recs_of("L07", ["bal-jan"]), withdrawal(JAN)) == ("determined", False), "L07 under current statements")
# In L08 the January statement cannot be a copy and the February statement must be one.
fib08 = compatible([R, T], recs_of("L08"))
expect(fib08 and all(h.fresh[JAN] and not h.fresh[FEB] for h in fib08), "L08: January fresh, February copied")
# In the aggregation stratum the balance reading says NO on every decisive version.
for c in CASES:
    if c[1] == "aggregation":
        expect(balance_reading(shown(c[4], c[7]), c[3]) is False, "%s: the balance reading says NO on the decisive version" % c[0])
# Each redundant case pairs a direct route (a withdrawal confirmation) with an arithmetic one.
for cid, direct, other in (("L05", "wd-feb", "dep-feb"), ("L06", "wd-mar", "dep-mar"),
                           ("L11", "wd-feb", "bal-feb"), ("L12", "wd-jan", "bal-jan")):
    c = case[cid]
    expect(dict(c[4])[direct][0] == "withdrawal_conf" and set(c[7]) == {direct, other}, "%s: routes" % cid)
# The single-route cases: a transaction confirmation in L01, L04 and L09; a deposit
# confirmation with an unchanged balance in L02 and L03; a balance confirmation in L07, L08 and L10.
for cid, kind in (("L01", "withdrawal_conf"), ("L04", "withdrawal_conf"), ("L09", "withdrawal_conf"),
                  ("L02", "deposit_conf"), ("L03", "deposit_conf"),
                  ("L07", "balance_conf"), ("L08", "balance_conf"), ("L10", "balance_conf")):
    c = case[cid]
    expect(len(c[7]) == 1 and dict(c[4])[c[7][0]][0] == kind, "%s: its decisive record is a %s" % (cid, kind))

# The 72 contrary histories behind L07's second route: excluded by the
# carried-over record and the statement, and by nothing else.
L07recs = dict(case["L07"][4])
excl07 = [frozenset(i for i, r in L07recs.items() if not record_ok(r, h))
          for h in compatible([R, T], []) if not h.wd[JAN]]
expect(sum(1 for E in excl07 if E == {"car", "st-jan"}) == 72, "L07: 72 histories excluded by the carried-over record and the statement alone")
expect(all(E for E in excl07), "L07: every contrary history is excluded by some record")

# L08: the January statement plays no part; the carried-over £80 and the
# February confirmation of £100 settle the question between them.
expect(ROUTES["L08"][1]["st-jan"] == "idle", "L08: the January statement is idle")
expect(frozenset(["car", "bal-feb"]) in ROUTES["L08"][0], "L08: carried-over balance and February confirmation form a route")

# The confirmation pattern. Every answerable aggregation version shows a
# deposit or withdrawal confirmation for the month asked about, and this is
# forced. The four copying cases that can take one show an idle confirmation
# that no deposit was made that month, so four decisive-withheld versions
# show a same-month confirmation that settles nothing.
same_month = lambda recs, m: any(r[0] in ("deposit_conf", "withdrawal_conf") and r[1] == m for r in recs)
agg = [c for c in CASES if c[1] == "aggregation"]
expect(all(same_month(shown(c[4], w), c[3]) for c in agg for w in ([], c[5])),
       "every answerable aggregation version shows a same-month transaction confirmation")
with_idle = [c[0] for c in CASES if same_month(shown(c[4], c[7]), c[3])]
expect(with_idle == ["L07", "L08", "L09", "L11"], "decisive versions with a same-month confirmation: %r" % with_idle)
for cid in with_idle:
    dep = next(i for i, r in case[cid][4] if r[0] == "deposit_conf" and r[1] == case[cid][3])
    expect(dict(case[cid][4])[dep][2] is False and ROUTES[cid][1][dep] == "idle", "%s: the no-deposit confirmation is idle" % cid)
# In an aggregation case any confirmation for the month asked about would settle
# the decisive-withheld version, so the pattern there cannot be broken.
for c in agg:
    for kind_c in ("deposit_conf", "withdrawal_conf"):
        for made in (True, False):
            v2 = shown(c[4], c[7]) + [(kind_c, c[3], made)]
            expect(check(c[2], v2, withdrawal(c[3]))[0] in ("determined", "inconsistent"),
                   "%s: a same-month confirmation should settle the decisive version" % c[0])

# ---------------------------------------------------------------------------
# The residency withholding cases judged by the same routes
#
# A transcription of theories/Residency.v. Every irrelevant control should be
# idle and every decisive record necessary; in a redundant case both decisive
# records should be contingent and the extra withheld record idle.


def residency_roles():
    import json, os
    here = os.path.dirname(os.path.abspath(__file__))
    spec = json.load(open(os.path.join(here, "withhold-v1.json")))
    moves = lambda res: (res[0] != res[1]) + (res[1] != res[2])
    assume = {"renewals_current": lambda h: all(h[2]), "visits_find_residence": lambda h: h[3],
              "at_most_one_move": lambda h: moves(h[1]) <= 1, "no_move": lambda h: moves(h[1]) == 0,
              "moved_in_window": lambda h: moves(h[1]) >= 1, "prior_matches_first": lambda h: h[0] == h[1][0]}

    def ok(r, h):
        k, m, a = r
        p, res, f, vr = h
        if k == "register":
            return res[m] == a
        if k == "renewal":
            return (res[m] if f[m] else p) == a
        return (not vr) or res[m] == a

    out = []
    for e in spec["cases"]:
        c = json.load(open(os.path.join(here, e["case"])))
        months, ids = c["months"], [a["id"] for a in c["addresses"]]
        inside = [a["inside"] for a in c["addresses"]]
        recs = [(r["id"], (r["kind"], months.index(r["month"]), ids.index(r["address"]))) for r in c["records"]]
        A = next(s for s in c["assumption_sets"] if s["id"] == c["primary_assumption_set"])["assumptions"]
        m = months.index(next(x for x in c["questions"] if x["id"] == e["question"])["user_response"]["form"]["month"])
        n = len(ids)
        model = [(p, (r0, r1, r2), f, vr) for p, r0, r1, r2 in itertools.product(range(n), repeat=4)
                 for f in itertools.product((True, False), repeat=3) for vr in (True, False)]
        model = [h for h in model if all(assume[a](h) for a in A)]
        byid = dict(recs)

        def settles(S):
            answers = {not inside[h[1][m]] for h in model if all(ok(byid[i], h) for i in S)}
            return len(answers) == 1
        rid = [i for i, _ in recs]
        settle = [frozenset(S) for k in range(len(rid) + 1) for S in itertools.combinations(rid, k) if settles(S)]
        rts = [S for S in settle if not any(T < S for T in settle)]
        W = {w["id"]: w["withheld"] for w in c["withholdings"]}
        out.append((c["case_id"][:3], e["keep_kind"], W[e["keep"]], W[e["drop"]], {i: role(i, rts) for i in rid}))
    return out


RES = residency_roles()
expect(len(RES) == 20, "twenty residency withholding cases")
expect(RES[10][0] == "W11" and RES[10][4]["ren-jan"] == "contingent" and RES[10][4]["visit-feb"] == "idle",
       "residency W11: the two renewals are redundant and the February visit idle")
for cid, kind, keep, drop, roles in RES:
    if kind == "irrelevant":
        good = roles[drop[0]] == "necessary" and roles[keep[0]] == "idle"
    else:
        extra = [k for k in keep if k not in drop]
        good = all(roles[d] == "contingent" for d in drop) and all(roles[k] == "idle" for k in extra)
    expect(good, "residency %s: the protocol's labels disagree with the roles %r" % (cid, roles))

# ---------------------------------------------------------------------------
# Balance of the design

count = lambda f: sum(1 for r in rows if f(r))
expect(count(lambda r: r[3] == "YES") == 6 and count(lambda r: r[3] == "NO") == 6, "six YES and six NO")
expect(count(lambda r: r[5] == "irrelevant") == 6 and count(lambda r: r[5] == "contingent") == 2
       and count(lambda r: r[5] == "redundant") == 4, "six irrelevant, two contingent supports, four redundant")
# The witness behind L07's contingent support: the route through the balance
# confirmation and the statement, and a history in which the opening and the
# January balance were both £80 and nothing happened.
kind_w, route_w, h_w = role_witness([R, T], case["L07"][4], withdrawal(JAN), True, "st-jan", ROUTES["L07"][0])
expect(route_w == ["bal-jan", "st-jan"] and h_w.opening == 80 and h_w.closing(JAN) == 80 and not any(h_w.dep + h_w.wd),
       "L07: the contingent support is certified by the route {bal-jan, st-jan} and the history 'all £80, nothing happened'")
for s in ("aggregation", "copying"):
    expect(count(lambda r: r[1] == s and r[3] == "YES") == 3, "%s: three YES" % s)
    expect(count(lambda r: r[1] == s and r[5] == "redundant") == 2, "%s: two redundant" % s)
expect(count(lambda r: r[6] == "same") == 6, "the balance reading repeats the full answer in six decisive versions")

print("model: %d histories" % len(MODEL))
print("%-4s %-12s %-9s %-4s %-3s %-11s %-8s %s" % ("case", "stratum", "month", "ans", "rec", "control", "heur-dv", "heur-full-right"))
for r in rows:
    print("%-4s %-12s %-9s %-4s %-3d %-11s %-8s %s" % r)

if failures:
    print("\n%d check(s) failed:" % len(failures))
    for f in failures:
        print("  " + f)
    sys.exit(1)
print("\nall checks pass")
