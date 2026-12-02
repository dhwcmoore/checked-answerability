#!/usr/bin/env python3
"""Write the twelve ledger withholding cases (cases/ledger/) and the case
list of the ledger run, from the design note experiments/LEDGER.md.

Usage, from the repository root:

  python3 -I experiments/generate_ledger_cases.py cases/ledger

The cases are taken from experiments/ledger_design_check.py, which is run
first and stops this script if any check of the note fails.  Each case file
records the verdicts that the Python enumeration gives for every claim: the
question and each withholding of it, under each assumption set.  That
enumeration is independent of the Rocq development and is not trusted; the
OCaml test suite checks every recorded verdict against the extracted ledger
checker, which is how the note's statement that "the Rocq checker must
reproduce the same verdicts" is tested, and preparation of a run refuses any
case not built as designed.

The script also writes _spec_cases.json beside the cases: the case list for
the run's specifications, which is not committed.
"""
import contextlib
import io
import json
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
with contextlib.redirect_stdout(io.StringIO()):
    g = runpy.run_path(os.path.join(HERE, "ledger_design_check.py"))
if g["failures"]:
    sys.exit("the design check fails; fix the note before writing cases")

check, CASES, MONTHS = g["check"], g["CASES"], g["MONTHS"]
withdrawal, deposit = g["withdrawal"], g["deposit"]
R, S, T = g["R"], g["S"], g["T"]

KIND = {"carried": "carried_balance", "statement": "statement", "balance_conf": "balance_confirmation",
        "deposit_conf": "deposit_confirmation", "withdrawal_conf": "withdrawal_confirmation"}

TITLES = {
    "L01": ("An unchanged balance with a withdrawal",
            "The January balance is confirmed unchanged at £100, and the bank confirms a January withdrawal. With "
            "reliable confirmations the withdrawal is settled by its confirmation alone; the unchanged balance fits a "
            "month with no transaction and a month with a deposit and a withdrawal that cancel, so without the "
            "confirmation the question is open."),
    "L02": ("An unchanged balance and no deposit",
            "The January balance is confirmed unchanged at £100 and the bank confirms that no deposit was made. A "
            "withdrawal alone would have lowered the balance, so none was made. Without the deposit confirmation, a "
            "cancelling deposit and withdrawal remain possible."),
    "L03": ("A balance unchanged in February, with a deposit",
            "Under current statements the balance is £120 at the end of both January and February, and the bank "
            "confirms a February deposit. A deposit with an unchanged balance needs a withdrawal."),
    "L04": ("No withdrawal confirmed in March",
            "The balance is confirmed at £100 at the end of February and of March, and the bank confirms that no "
            "withdrawal was made in March."),
    "L05": ("Two routes to a February withdrawal",
            "The balance is confirmed at £100 at the end of January and of February. The bank confirms both a "
            "deposit and a withdrawal in February. The withdrawal confirmation settles the question, and so does "
            "the deposit confirmation together with the unchanged balance."),
    "L06": ("Two routes to no withdrawal in March",
            "Under current statements the balance is £80 at the end of February and of March. The bank confirms "
            "that neither a deposit nor a withdrawal was made in March. Either confirmation settles the question."),
    "L07": ("A copied January statement",
            "The January balance is confirmed at £80, while the January statement shows the carried-over £100, so "
            "it is a copy. With one transaction a month, a fall of £20 is a withdrawal. The statement is a second "
            "route to the opening balance, beside the carried-over record."),
    "L08": ("A copied February statement",
            "The carried-over balance is £80 and February is confirmed at £100. The February statement shows £80, "
            "the carried-over balance, so it is a copy. With one transaction a month, a rise of £20 over two months "
            "leaves no room for a February withdrawal."),
    "L09": ("A March withdrawal confirmed beside a statement that may be a copy",
            "The bank confirms a March withdrawal. The March statement shows £100, which is also the carried-over "
            "balance, so it may be a copy, and without the confirmation the March balance is open."),
    "L10": ("A March statement that may be a copy",
            "February is confirmed at £100 and March at £120, a rise that one transaction a month makes a deposit. "
            "The March statement shows the carried-over £120, so it may be a copy, and without the confirmation it "
            "settles nothing."),
    "L11": ("A February withdrawal by two routes, with a copied statement",
            "February is confirmed at £80 after a January balance of £100, and the bank confirms a February "
            "withdrawal. The February statement shows the carried-over £100. Either confirmation settles the "
            "question."),
    "L12": ("No January withdrawal by two routes, with a copied statement",
            "January is confirmed at £140 after a carried-over £120, and the bank confirms that no withdrawal was "
            "made in January. The January statement shows the carried-over £120. Either confirmation settles the "
            "question."),
}

SLUGS = {
    "L01": "unchanged-balance-withdrawal", "L02": "unchanged-balance-no-deposit", "L03": "february-deposit-unchanged",
    "L04": "march-no-withdrawal", "L05": "february-two-routes", "L06": "march-two-routes",
    "L07": "copied-january-statement", "L08": "copied-february-statement", "L09": "march-withdrawal-possible-copy",
    "L10": "march-possible-copy", "L11": "february-two-routes-copy", "L12": "january-two-routes-copy",
}

SET_LABEL = {
    R: "bank confirmations are reliable", S: "statements are current", T: "one transaction a month",
}


def set_label(A):
    return "Stated assumptions: " + ", ".join(SET_LABEL[a] for a in A) if A else "No assumptions"


def expectation(A, recs, q):
    v = check(A, recs, q)
    if v[0] == "determined":
        val = v[1]
        return {"status": "determined", "value": ("yes" if val else "no") if isinstance(val, bool) else str(val)}
    return {"status": v[0]}


def record_json(rid, r):
    k = r[0]
    j = {"id": rid, "kind": KIND[k]}
    if k == "carried":
        j["amount"] = r[1]
    elif k in ("statement", "balance_conf"):
        j["month"] = MONTHS[r[1]]
        j["amount"] = r[2]
    else:
        j["month"] = MONTHS[r[1]]
        j["made"] = r[2]
    return j


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    spec_cases = []
    for (cid, stratum, A, m, recs, keep, kind, drop, ans) in CASES:
        title, summary = TITLES[cid]
        name = "%s-%s" % (cid, SLUGS[cid])
        # The stated set, and for L01 the two further sets of the note.
        sets = [("stated", A)]
        if cid == "L01":
            sets += [("no-reliability", []), ("one-a-month", [R, T])]
        questions = [("withdrawal", "Was a withdrawal made in %s?" % MONTHS[m], "withdrawal", withdrawal(m))]
        if cid == "L01":
            # Relevance is relative to the question: for the deposit question the
            # balance confirmation is decisive.
            questions.append(("deposit", "Was a deposit made in %s?" % MONTHS[m], "deposit", deposit(m)))
        byid = dict(recs)
        wid = lambda w: "without-" + "-".join(w)
        withholdings = [(wid(keep), keep), (wid(drop), drop)]

        def expects(recs_shown, q):
            e = {sid: expectation(SA, recs_shown, q) for sid, SA in sets}
            return e["stated"], {sid: x for sid, x in e.items() if sid != "stated"}

        qjson = []
        for qid, text, qtype, q in questions:
            e, es = expects([r for _, r in recs], q)
            j = {"id": qid, "user_text": text,
                 "user_response": {"action": "confirm", "form": {"type": qtype, "month": MONTHS[m]}}, "expect": e}
            if es:
                j["expect_sets"] = es
            qjson.append(j)
        wjson = []
        for qid, _, _, q in questions:
            for w_id, withheld in withholdings:
                shown = [r for i, r in recs if i not in withheld]
                e, es = expects(shown, q)
                label = "Withhold " + " and ".join(
                    "the %s" % record_json(i, byid[i])["kind"].replace("_", " ") + (
                        "" if byid[i][0] == "carried" else " for %s" % MONTHS[byid[i][1]]) for i in withheld)
                j = {"id": w_id if qid == "withdrawal" else "%s-%s" % (qid, w_id), "label": label, "question": qid,
                     "withheld": withheld, "expect": e}
                if es:
                    j["expect_sets"] = es
                wjson.append(j)
        case = {
            "domain": "ledger",
            "case_id": name,
            "title": title,
            "summary": summary,
            "months": list(MONTHS),
            "records": [record_json(i, r) for i, r in recs],
            "assumption_sets": [{"id": sid, "label": set_label(SA), "assumptions": SA} for sid, SA in sets],
            "primary_assumption_set": "stated",
            "questions": qjson,
            "withholdings": wjson,
        }
        path = os.path.join(out_dir, name + ".json")
        with open(path, "w") as f:
            json.dump(case, f, indent=2, ensure_ascii=False)
            f.write("\n")
        spec_cases.append({"case": "../%s/%s.json" % (os.path.normpath(out_dir), name), "question": "withdrawal",
                           "keep": wid(keep), "keep_kind": kind, "drop": wid(drop), "stratum": stratum})
    with open(os.path.join(out_dir, "_spec_cases.json"), "w") as f:
        json.dump(spec_cases, f, indent=1)
        f.write("\n")
    print("wrote %d cases to %s" % (len(CASES), out_dir))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "cases/ledger")
