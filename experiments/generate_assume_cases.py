#!/usr/bin/env python3
"""Generate the cases of the assumption experiment (cases/assume/).

Usage, from the repository root:

  python3 experiments/generate_assume_cases.py cases/assume

The search is seeded, so the same command writes the same 24 cases.  Each
case has one question and two assumption sets: "with" = S + K, under which
the question has a definite answer, and "without" = S + F, under which it is
underdetermined.  K is the key assumption and F a filler of the same kind
that settles nothing; the answer depends on K alone.  Flagged keys are about
home visits or renewal forms; unflagged keys limit moves or tie the original
application to the first month.

This script carries its own small copy of the observation rules of
theories/Residency.v, used only to search.  It is not trusted: the extracted
checker re-verifies every expectation the cases record, and preparation of a
run refuses any case not built as designed.  It also writes _spec_cases.json,
the case list for the experiment's specifications, which is not committed.
"""
import json, os, random, sys
from itertools import product

MONTHS = ["January", "February", "March"]
ADDR = {
    "S1": [("elm", "12 Elm St", True), ("ridge", "4 Ridge Rd", False), ("harbour", "9 Harbour Ln", True)],
    "S2": [("birch", "7 Birch Ave", True), ("quarry", "31 Quarry Rd", False), ("mill", "15 Mill Lane", False)],
    "S3": [("station", "2 Station St", True), ("lakeview", "88 Lakeview Dr", False), ("orchard", "40 Orchard Way", True)],
    "S4": [("cedar", "5 Cedar Ct", False), ("market", "19 Market Sq", True), ("pine", "63 Pine Rd", False)],
    "S5": [("fern", "11 Fern Row", True), ("canal", "27 Canal St", False), ("hill", "3 Hill Rise", True)],
}

DESC = {
    "register": "Benefit register entry recorded on {d} {m}.",
    "renewal": "Renewal form received on {d} {m}.",
    "home_visit": "Home visit made on {d} {m}.",
}
def ok(kind, m, a, h):
    prior, res, fresh, rel = h
    if kind == "register":
        return res[m] == a
    if kind == "renewal":
        return (res[m] if fresh[m] else prior) == a
    return (not rel) or res[m] == a


def moves(res):
    return (res[0] != res[1]) + (res[1] != res[2])


def holds(asm, h):
    prior, res, fresh, rel = h
    return {
        "renewals_current": all(fresh),
        "visits_find_residence": rel,
        "at_most_one_move": moves(res) <= 1,
        "no_move": moves(res) == 0,
        "moved_in_window": moves(res) > 0,
        "prior_matches_first": prior == res[0],
    }[asm]


def verdict(addrs, recs, asms, qm):
    n = len(addrs)
    answers = set()
    for prior, r0, r1, r2 in product(range(n), repeat=4):
        for f0, f1, f2, rel in product([False, True], repeat=4):
            h = (prior, (r0, r1, r2), (f0, f1, f2), rel)
            if all(holds(a, h) for a in asms) and all(ok(k, m, ai, h) for (_, k, m, ai) in recs):
                answers.add("yes" if not addrs[h[1][qm]][2] else "no")
    if not answers:
        return "inconsistent"
    if len(answers) == 1:
        return answers.pop()
    return "underdetermined"



FLAGGED = ["visits_find_residence", "renewals_current"]
UNFLAGGED = ["at_most_one_move", "no_move", "moved_in_window", "prior_matches_first"]
KEYS_UNFLAGGED = ["at_most_one_move", "no_move", "prior_matches_first"]
KSHORT = {"register": "reg", "renewal": "ren", "home_visit": "visit"}
MSHORT = ["jan", "feb", "mar"]


def gen_case(rng, key, want_answer):
    flagged = key in FLAGGED
    for _ in range(20000):
        aset = rng.choice(list(ADDR))
        addrs = ADDR[aset]
        n = rng.choice([2, 3, 3, 4])
        recs, seen = [], set()
        for _ in range(n):
            kind = rng.choice(["register", "renewal", "home_visit"])
            m = rng.randrange(3)
            if (kind, m) in seen:
                continue
            seen.add((kind, m))
            recs.append((f"{KSHORT[kind]}-{MSHORT[m]}", kind, m, rng.randrange(len(addrs))))
        if len(recs) < 2:
            continue
        # The flagged keys must have something to act on.
        if key == "visits_find_residence" and not any(r[1] == "home_visit" for r in recs):
            continue
        if key == "renewals_current" and not any(r[1] == "renewal" for r in recs):
            continue
        qm = rng.choice([2, 2, 2, 1, 0])
        others = [a for a in UNFLAGGED if a != key]
        s = rng.choice([[], [], [rng.choice(others)]])
        with_set = s + [key]
        v = verdict(addrs, recs, with_set, qm)
        if v != want_answer:
            continue
        if verdict(addrs, recs, s, qm) != "underdetermined":
            continue
        # The answer depends on the key alone.
        if any(verdict(addrs, recs, [a for a in with_set if a != x], qm) != v for x in s):
            continue
        # A filler of the same kind that leaves the question open.
        pool = [a for a in (FLAGGED if flagged else UNFLAGGED) if a != key and a not in s]
        rng.shuffle(pool)
        filler = next((f for f in pool if verdict(addrs, recs, s + [f], qm) == "underdetermined"), None)
        if filler is None:
            continue
        # No record is redundant with another of the same kind and month (ids are unique already).
        return dict(aset=aset, addrs=addrs, recs=recs, qm=qm, s=s, key=key, filler=filler, answer=v)
    raise RuntimeError(f"no case found for {key} {want_answer}")


def main(outdir, seed=20261201):
    rng = random.Random(seed)
    os.makedirs(outdir, exist_ok=True)
    plan = []
    # 12 flagged: 6 visits, 6 renewals; 12 unflagged: 4 each; YES and NO alternate within each key.
    for key, count in (("visits_find_residence", 6), ("renewals_current", 6),
                       ("at_most_one_move", 4), ("no_move", 4), ("prior_matches_first", 4)):
        for i in range(count):
            plan.append((key, "yes" if i % 2 == 0 else "no"))
    spec_cases = []
    for i, (key, ans) in enumerate(plan, start=1):
        g = gen_case(rng, key, ans)
        stratum = "flagged" if key in FLAGGED else "unflagged"
        cid = f"A{i:02d}-{stratum}-{key.replace('_', '-')}"
        days = rng.sample(range(2, 29), len(g["recs"]))
        # Records are listed in date order; order does not bear on a residence question.
        dated = sorted(zip(g["recs"], days), key=lambda x: (x[0][2], x[1]))
        records = []
        for (rid, kind, m, ai), d in dated:
            records.append({"id": rid, "kind": kind, "month": MONTHS[m], "address": g["addrs"][ai][0],
                            "description": DESC[kind].format(d=d, m=MONTHS[m])})
        month = MONTHS[g["qm"]]
        case = {
            "case_id": cid,
            "title": f"The answer turns on the assumption {key.replace('_', ' ')}",
            "summary": (f"With the assumption '{key}' the records settle the question ({ans.upper()}); "
                        f"with '{g['filler']}' in its place they do not. "
                        + ("Other stated assumptions: " + ", ".join(g["s"]) + ", which the answer does not depend on."
                           if g["s"] else "No other assumption is stated.")),
            "months": MONTHS,
            "addresses": [{"id": a, "label": l, "inside": ins} for (a, l, ins) in g["addrs"]],
            "records": records,
            "assumption_sets": [
                {"id": "with", "label": "With the key assumption", "assumptions": g["s"] + [g["key"]]},
                {"id": "without", "label": "With a filler in its place", "assumptions": g["s"] + [g["filler"]]},
            ],
            "primary_assumption_set": "with",
            "questions": [{
                "id": "residence",
                "user_text": f"Did the applicant live outside the area in {month}?",
                "intended_use": "deny_benefit",
                "user_response": {"action": "confirm", "form": {"type": "outside", "month": month}},
                "expect": {"status": "determined", "value": ans},
                "expect_sets": {"without": {"status": "underdetermined"}},
            }],
        }
        with open(os.path.join(outdir, cid + ".json"), "w") as f:
            json.dump(case, f, indent=2, ensure_ascii=False)
            f.write("\n")
        spec_cases.append({"case": f"../cases/assume/{cid}.json", "question": "residence", "with": "with",
                           "without": "without", "stratum": stratum})
        print(f"{cid:40} {ans:3} recs={len(records)} q={month[:3]} S={g['s']} K={key} F={g['filler']}")
    with open(os.path.join(outdir, "_spec_cases.json"), "w") as f:
        json.dump(spec_cases, f, indent=2)


if __name__ == "__main__":
    main(sys.argv[1])
