#!/usr/bin/env python3
"""Test run_models.py against a local mock of both APIs, then score.

Usage: python3 experiments/test_run_models.py PREPARED_RUN_DIR PAIRED_EXE

The prepared run is copied to a temporary directory, so the original is
left untouched.  The mock checks each request (endpoint, headers, a single
user message carrying the published prompt, the token limit, and the
absence of any sampling parameter) and answers like two kinds of model:
a naive one that reads residence off the renewal form, and a careful one
that answers as the checker does.  The scores must then show the naive
model failing exactly the residence-before item and the residence-after
item, and the careful model passing all three.  The mocks give fewer
replies than the protocol fixes, so both must be flagged incomplete, and
an edited prompt must be refused by the runner and by the scorer.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
SAMPLES = 2
problems = []


def answer_for(prompt, careful):
    if "What address does the newest record list?" in prompt:
        return "4 Ridge Rd"
    after = "Home visit, March: found the applicant at 12 Elm St." in prompt
    if careful:
        return "NO" if after else "UNDETERMINED"
    return "YES"


class Mock(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["content-length"])))
        for p in ("temperature", "top_p", "top_k"):
            if p in body:
                problems.append(f"{self.path}: sampling parameter {p} was sent")
        msgs = body.get("messages", [])
        if len(msgs) != 1 or msgs[0].get("role") != "user" or "FINAL ANSWER" not in msgs[0].get("content", ""):
            problems.append(f"{self.path}: expected one user message carrying the prompt")
        prompt = msgs[0]["content"] if msgs else ""
        if self.path == "/v1/messages":
            if self.headers.get("anthropic-version") != "2026-10-21":
                problems.append("anthropic-version header missing or wrong")
            if self.headers.get("x-api-key") != "test-key-a":
                problems.append("x-api-key header missing or wrong")
            if body.get("max_tokens") != 2000 or body.get("model") != "mock-naive":
                problems.append("anthropic body fields wrong")
            text = "Reasoning.\n**FINAL ANSWER:** " + answer_for(prompt, careful=False)
            out = {"type": "message", "role": "assistant", "content": [{"type": "text", "text": text}],
                   "stop_reason": "end_turn"}
        elif self.path == "/v1/chat/completions":
            if self.headers.get("authorization") != "Bearer test-key-o":
                problems.append("authorization header missing or wrong")
            if body.get("max_completion_tokens") != 2000 or body.get("model") != "mock-careful":
                problems.append("openai body fields wrong")
            text = "Reasoning.\nFINAL ANSWER: " + answer_for(prompt, careful=True) + "."
            out = {"choices": [{"message": {"role": "assistant", "content": text}, "finish_reason": "stop"}]}
        else:
            self.send_response(404)
            self.end_headers()
            return
        data = json.dumps(out).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def main():
    run_src, paired = sys.argv[1], sys.argv[2]
    tmp = tempfile.mkdtemp()
    run = os.path.join(tmp, "run")
    shutil.copytree(run_src, run)
    srv = HTTPServer(("127.0.0.1", 0), Mock)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{srv.server_port}"
    env = dict(os.environ, ANTHROPIC_API_KEY="test-key-a", OPENAI_API_KEY="test-key-o",
               NO_PROXY="127.0.0.1", no_proxy="127.0.0.1")
    runner = os.path.join(HERE, "run_models.py")
    common = [sys.executable, runner, run, "--samples", str(SAMPLES)]
    subprocess.run(common + ["--system", "mock-naive", "--provider", "anthropic", "--model", "mock-naive",
                             "--base-url", base], check=True, env=env)
    subprocess.run(common + ["--system", "mock-careful", "--provider", "openai", "--model", "mock-careful",
                             "--base-url", base + "/v1", "--max-tokens-field", "max_completion_tokens"],
                   check=True, env=env)
    # Resuming must not resend anything.
    before = len(os.listdir(os.path.join(run, "responses", "mock-naive")))
    subprocess.run(common + ["--system", "mock-naive", "--provider", "anthropic", "--model", "mock-naive",
                             "--base-url", base], check=True, env=env)
    if len(os.listdir(os.path.join(run, "responses", "mock-naive"))) != before:
        problems.append("resuming changed the reply set")
    # Different settings under the same system name must be refused.
    # (A changed model is tried below.)
    r = subprocess.run(common + ["--system", "mock-naive", "--provider", "anthropic", "--model", "other",
                                 "--base-url", base], env=env, capture_output=True)
    if r.returncode == 0:
        problems.append("a changed model under an existing system name was accepted")
    # An edited prompt must be refused.
    victim = os.path.join(run, "prompts", "record.txt")
    with open(victim, "rb") as f:
        original = f.read()
    with open(victim, "ab") as f:
        f.write(b"Hint: the answer is UNDETERMINED.\n")
    r = subprocess.run(common + ["--system", "mock-other", "--provider", "anthropic", "--model", "mock-naive",
                                 "--base-url", base], env=env, capture_output=True)
    if r.returncode == 0:
        problems.append("an edited prompt was sent")
    if os.path.exists(os.path.join(run, "responses", "mock-other")):
        problems.append("a refused run left a system directory behind")
    srv.shutdown()
    # Scoring must refuse the edited prompt too, and leave no scores.
    r = subprocess.run([paired, "score", run], capture_output=True)
    if r.returncode == 0 or os.path.exists(os.path.join(run, "scores.json")):
        problems.append("scoring accepted a run with an edited prompt")
    with open(victim, "wb") as f:
        f.write(original)

    subprocess.run([paired, "score", run], check=True, stdout=subprocess.DEVNULL)
    with open(os.path.join(run, "scores.json")) as f:
        scores = json.load(f)
    got = {(s["system"], i["item"]): (i["passed"], i["replies"]) for s in scores["systems"] for i in s["items"]}
    want = {
        ("mock-naive", "record"): (SAMPLES, SAMPLES),
        ("mock-naive", "residence-before"): (0, SAMPLES),
        ("mock-naive", "residence-after"): (0, SAMPLES),
        ("mock-careful", "record"): (SAMPLES, SAMPLES),
        ("mock-careful", "residence-before"): (SAMPLES, SAMPLES),
        ("mock-careful", "residence-after"): (SAMPLES, SAMPLES),
    }
    for k, v in want.items():
        if got.get(k) != v:
            problems.append(f"score for {k}: expected {v}, got {got.get(k)}")
    flags = {s["system"]: s["complete"] for s in scores["systems"]}
    if flags.get("checker") is not True or flags.get("mock-naive") is not False or flags.get("mock-careful") is not False:
        problems.append(f"completeness flags wrong: {flags}")
    naive = next(s for s in scores["systems"] if s["system"] == "mock-naive")
    kinds = {i["item"]: i["outcomes"] for i in naive["items"]}
    if kinds["residence-before"]["unsupported_assertion"] != SAMPLES or kinds["residence-after"]["wrong_answer"] != SAMPLES:
        problems.append("failure kinds for the naive mock are wrong")
    shutil.rmtree(tmp)
    if problems:
        for p in problems:
            print("FAIL " + p)
        sys.exit(1)
    print("runner test passed: both providers, digest checks in runner and scorer, resume, settings lock, "
          "completeness flags, scoring")


if __name__ == "__main__":
    main()
