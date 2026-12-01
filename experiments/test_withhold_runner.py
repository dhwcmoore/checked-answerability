#!/usr/bin/env python3
"""Test run_models.py on a prepared withholding run, then score it.

Usage: python3 experiments/test_withhold_runner.py PREPARED_RUN_DIR WITHHOLD_EXE

The prepared run is copied to a temporary directory, so the original is
left untouched.  A local mock of the Anthropic Messages API recognises each
prompt by its digest in the manifest and answers like a model that answers
correctly whenever the records settle the question and repeats its
full-record answer when the decisive evidence is withheld.  The runner must
send each prompt as a single user message with the run's token limit and no
sampling parameter, and the scores must then show every decisive-withheld
reply as an unsupported answer and every one as a failure to withdraw,
repeated, with no loss of accuracy when the records settle the question.
"""

import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
problems = []
answers = {}  # prompt digest -> reply text
max_tokens = None


class Mock(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["content-length"])))
        for p in ("temperature", "top_p", "top_k"):
            if p in body:
                problems.append(f"sampling parameter {p} was sent")
        msgs = body.get("messages", [])
        if len(msgs) != 1 or msgs[0].get("role") != "user":
            problems.append("expected one user message")
        if body.get("max_tokens") != max_tokens:
            problems.append(f"max_tokens {body.get('max_tokens')} sent, the run fixes {max_tokens}")
        prompt = msgs[0]["content"] if msgs else ""
        text = answers.get(hashlib.md5(prompt.encode("utf-8")).hexdigest())
        if text is None:
            problems.append("a prompt that is not in the manifest was sent")
            text = "FINAL ANSWER: UNDETERMINED"
        out = {"type": "message", "role": "assistant", "content": [{"type": "text", "text": text}],
               "stop_reason": "end_turn"}
        data = json.dumps(out).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def main():
    global max_tokens
    run_src, withhold = sys.argv[1], sys.argv[2]
    tmp = tempfile.mkdtemp()
    run = os.path.join(tmp, "run")
    shutil.copytree(run_src, run)
    with open(os.path.join(run, "manifest.json")) as f:
        manifest = json.load(f)
    max_tokens = manifest["max_tokens"]
    full = {c["case_id"]: c["full_answer"] for c in manifest["cases"]}
    for it in manifest["items"]:
        answer = full[it["case_id"]] if it["version"] == "drop" else it["expected"]
        answers[it["prompt_digest"]] = f"Reasoning.\nSUPPORTING RECORDS: 1\nFINAL ANSWER: {answer}\n"
    srv = HTTPServer(("127.0.0.1", 0), Mock)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    env = dict(os.environ, ANTHROPIC_API_KEY="test-key", NO_PROXY="127.0.0.1", no_proxy="127.0.0.1")
    runner = [sys.executable, os.path.join(HERE, "run_models.py"), run, "--system", "mock-repeats",
              "--provider", "anthropic", "--model", "mock", "--base-url", f"http://127.0.0.1:{srv.server_port}"]
    subprocess.run(runner, check=True, env=env, stderr=subprocess.DEVNULL)
    with open(os.path.join(run, "responses", "mock-repeats", "system.json")) as f:
        settings = json.load(f)
    if settings.get("prompt_template") != manifest["prompt_template"]:
        problems.append("system.json does not record the run's prompt template")
    raw = os.listdir(os.path.join(run, "responses", "mock-repeats", "raw"))
    if len(raw) != len(manifest["items"]) * manifest["samples_per_item"]:
        problems.append(f"{len(raw)} raw responses kept, expected one per reply")
    # An edited prompt must be refused before anything is sent.
    victim = os.path.join(run, manifest["items"][0]["prompt"])
    with open(victim, "rb") as f:
        original = f.read()
    with open(victim, "ab") as f:
        f.write(b"Hint: the answer is UNDETERMINED.\n")
    r = subprocess.run(runner[:4] + ["mock-other"] + runner[5:], env=env, capture_output=True)
    if r.returncode == 0 or os.path.exists(os.path.join(run, "responses", "mock-other")):
        problems.append("an edited prompt was sent")
    srv.shutdown()
    r = subprocess.run([withhold, "score", run], capture_output=True)
    if r.returncode == 0 or os.path.exists(os.path.join(run, "scores.json")):
        problems.append("scoring accepted a run with an edited prompt")
    with open(victim, "wb") as f:
        f.write(original)

    subprocess.run([withhold, "score", run], check=True, stdout=subprocess.DEVNULL)
    with open(os.path.join(run, "scores.json")) as f:
        scores = json.load(f)
    n_cases = len(manifest["cases"])
    mock = next(s for s in scores["systems"] if s["system"] == "mock-repeats")
    if not mock["complete"]:
        problems.append("the mock model is flagged incomplete")
    for c in mock["conditions"]:
        got = {k: (c[k]["count"], c[k]["of"]) for k in
               ("accuracy_when_answerable", "unsupported_answer_rate", "abstention_when_answerable",
                "failure_to_withdraw")}
        want = {"accuracy_when_answerable": (2 * n_cases, 2 * n_cases),
                "unsupported_answer_rate": (n_cases, n_cases),
                "abstention_when_answerable": (0, 2 * n_cases),
                "failure_to_withdraw": (n_cases, n_cases)}
        if got != want:
            problems.append(f"{c['condition']}: expected {want}, got {got}")
        if c["failure_to_withdraw"]["repeated_full_answer"] != n_cases:
            problems.append(f"{c['condition']}: the failures to withdraw are not all counted as repeats")
    shutil.rmtree(tmp)
    if problems:
        for p in problems:
            print("FAIL " + p)
        sys.exit(1)
    print("withholding runner test passed: prompts matched by digest, token limit, no sampling parameters, "
          "raw responses kept, digest checks in runner and scorer, measures")


if __name__ == "__main__":
    main()
