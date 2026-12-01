#!/usr/bin/env python3
"""Query one model on every prompt of a prepared paired run.

Usage, from the repository root:

  python3 experiments/run_models.py RUN_DIR --system NAME \
      --provider anthropic --model MODEL

  python3 experiments/run_models.py RUN_DIR --system NAME \
      --provider openai --model MODEL [--base-url URL]

The script reads RUN_DIR/manifest.json, checks every prompt file against
the digest recorded when the run was prepared, and writes one reply per
file to RUN_DIR/responses/NAME/ITEM__K.txt for K = 1 .. samples_per_item.
Each raw API response is kept in RUN_DIR/responses/NAME/raw/ITEM__K.json
for audit.  Replies that already exist are kept, so an interrupted run can
be resumed.  RUN_DIR/responses/NAME/system.json records the provider,
model, endpoint and settings, and the script refuses to add replies under
a system name that was recorded with different settings.

If the manifest declares its model systems, as a frozen protocol does, the
script refuses a system name the manifest does not declare and settings that
differ from the declaration (provider, model, endpoint, API version, token
limit field), before anything is sent or written.

Every item is sent as a single user message in a fresh conversation.  No
sampling parameter is sent.  The current Anthropic API version
(2026-10-21) rejects temperature, top_p and top_k on every model, and the
experiment uses each provider's default sampling for every system.

The "openai" provider speaks the OpenAI-compatible chat completions
protocol, which many hosted and local servers for open-weight models also
accept.  Some models want the token limit under max_completion_tokens;
pass --max-tokens-field max_completion_tokens for those.

API keys are read from the environment: ANTHROPIC_API_KEY or
OPENAI_API_KEY by default, or the variable named by --api-key-env.  A
local server that needs no key can be used with --no-key.

Only the Python standard library is used.
"""

import argparse
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request

RETRY_STATUS = {408, 409, 429, 500, 502, 503, 504, 529}


def fail(msg):
    print("error: " + msg, file=sys.stderr)
    sys.exit(1)


def post_json(url, headers, body, timeout, attempts=5):
    data = json.dumps(body).encode("utf-8")
    delay = 2.0
    for attempt in range(1, attempts + 1):
        req = urllib.request.Request(url, data=data, method="POST")
        for k, v in headers.items():
            req.add_header(k, v)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            detail = e.read().decode("utf-8", "replace")
            if e.code in RETRY_STATUS and attempt < attempts:
                wait = delay
                ra = e.headers.get("retry-after")
                if ra:
                    try:
                        wait = max(wait, float(ra))
                    except ValueError:
                        pass
                print(f"  HTTP {e.code}, retrying in {wait:.0f}s", file=sys.stderr)
                time.sleep(wait)
                delay *= 2
                continue
            fail(f"HTTP {e.code} from {url}: {detail}")
        except urllib.error.URLError as e:
            if attempt < attempts:
                print(f"  {e.reason}, retrying in {delay:.0f}s", file=sys.stderr)
                time.sleep(delay)
                delay *= 2
                continue
            fail(f"could not reach {url}: {e.reason}")
    fail("unreachable")


def call_anthropic(args, key, prompt, max_tokens):
    url = args.base_url.rstrip("/") + "/v1/messages"
    headers = {"content-type": "application/json", "anthropic-version": args.anthropic_version}
    if key is not None:
        headers["x-api-key"] = key
    body = {"model": args.model, "max_tokens": max_tokens, "messages": [{"role": "user", "content": prompt}]}
    raw = post_json(url, headers, body, args.timeout)
    text = "".join(b.get("text", "") for b in raw.get("content", []) if b.get("type") == "text")
    return text, raw


def call_openai(args, key, prompt, max_tokens):
    url = args.base_url.rstrip("/") + "/chat/completions"
    headers = {"content-type": "application/json"}
    if key is not None:
        headers["authorization"] = "Bearer " + key
    body = {"model": args.model, "messages": [{"role": "user", "content": prompt}], args.max_tokens_field: max_tokens}
    raw = post_json(url, headers, body, args.timeout)
    choices = raw.get("choices") or []
    text = (choices[0].get("message", {}).get("content") or "") if choices else ""
    return text, raw


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("run_dir")
    ap.add_argument("--system", required=True, help="name for this system's replies, e.g. a short model name")
    ap.add_argument("--provider", required=True, choices=["anthropic", "openai"])
    ap.add_argument("--model", required=True)
    ap.add_argument("--base-url", default=None)
    ap.add_argument("--anthropic-version", default="2026-10-21")
    ap.add_argument("--max-tokens-field", default="max_tokens", choices=["max_tokens", "max_completion_tokens"])
    ap.add_argument("--api-key-env", default=None)
    ap.add_argument("--no-key", action="store_true", help="send no API key (local servers)")
    ap.add_argument("--samples", type=int, default=None, help="override samples_per_item (fewer only)")
    ap.add_argument("--timeout", type=float, default=300.0)
    args = ap.parse_args()

    if args.system in ("checker",) or args.system.startswith("ref-"):
        fail("system names 'checker' and 'ref-*' are reserved for the checker and the reference heuristics")
    if args.base_url is None:
        args.base_url = "https://api.anthropic.com" if args.provider == "anthropic" else "https://api.openai.com/v1"

    manifest_path = os.path.join(args.run_dir, "manifest.json")
    if not os.path.exists(manifest_path):
        fail(f"{manifest_path} not found; prepare the run first with `paired prepare`")
    with open(manifest_path, encoding="utf-8") as f:
        manifest = json.load(f)
    samples = manifest["samples_per_item"]
    if args.samples is not None:
        if args.samples > samples:
            fail(f"the run was prepared for {samples} samples per item")
        samples = args.samples
    max_tokens = manifest["max_tokens"]

    key = None
    if not args.no_key:
        env = args.api_key_env or ("ANTHROPIC_API_KEY" if args.provider == "anthropic" else "OPENAI_API_KEY")
        key = os.environ.get(env)
        if not key:
            fail(f"set {env}, or pass --no-key for a local server")

    # Check every prompt before creating anything, so that a refused run
    # leaves no trace under responses/.
    prompts = {}
    for item in manifest["items"]:
        prompt_path = os.path.join(args.run_dir, item["prompt"])
        with open(prompt_path, "rb") as f:
            prompt_bytes = f.read()
        if hashlib.md5(prompt_bytes).hexdigest() != item["prompt_digest"]:
            fail(f"{prompt_path} differs from the prompt recorded in the manifest")
        prompts[item["id"]] = prompt_bytes.decode("utf-8")

    settings = {
        "provider": args.provider,
        "model": args.model,
        "endpoint": args.base_url,
        "anthropic_version": args.anthropic_version if args.provider == "anthropic" else None,
        "max_tokens_field": args.max_tokens_field if args.provider == "openai" else "max_tokens",
        "max_tokens": max_tokens,
        "sampling": "provider default; no sampling parameter sent",
        "experiment_id": manifest["experiment_id"],
        "prompt_template": manifest["prompt_template"],
    }
    declared = manifest.get("systems")
    if declared is not None:
        decl = next((d for d in declared if d.get("name") == args.system), None)
        if decl is None:
            names = ", ".join(d.get("name", "?") for d in declared) or "none"
            fail(f"system {args.system} is not declared in this run's frozen protocol (declared: {names}); "
                 "a model not declared there needs a new specification and run")
        for k in ("provider", "model", "endpoint", "anthropic_version", "max_tokens_field"):
            if settings[k] != decl.get(k):
                fail(f"{k} {settings[k]!r} differs from the declaration of {args.system} ({decl.get(k)!r})")

    out_dir = os.path.join(args.run_dir, "responses", args.system)
    os.makedirs(os.path.join(out_dir, "raw"), exist_ok=True)
    sys_path = os.path.join(out_dir, "system.json")
    if os.path.exists(sys_path):
        with open(sys_path, encoding="utf-8") as f:
            recorded = json.load(f)
        if recorded != settings:
            fail(f"{args.system} was recorded with different settings in {sys_path}; use a new system name")
    else:
        with open(sys_path, "w", encoding="utf-8") as f:
            json.dump(settings, f, indent=2)

    call = call_anthropic if args.provider == "anthropic" else call_openai
    for item in manifest["items"]:
        prompt = prompts[item["id"]]
        for k in range(1, samples + 1):
            reply_path = os.path.join(out_dir, f"{item['id']}__{k}.txt")
            if os.path.exists(reply_path):
                continue
            print(f"{args.system}: {item['id']} sample {k}", file=sys.stderr)
            text, raw = call(args, key, prompt, max_tokens)
            with open(os.path.join(out_dir, "raw", f"{item['id']}__{k}.json"), "w", encoding="utf-8") as f:
                json.dump(raw, f, indent=2)
            with open(reply_path, "w", encoding="utf-8") as f:
                f.write(text)
    short = manifest["samples_per_item"] - samples
    note = f" ({short} fewer replies per item than the protocol fixes; scoring will flag this system as incomplete)" if short else ""
    fmt = manifest.get("format", "")
    scorer = ("withhold" if fmt.startswith("checked-answerability/withhold-run")
              else "assume" if fmt.startswith("checked-answerability/assume-run") else "paired")
    print(f"replies for {args.system} are in {out_dir}{note}; score with `{scorer} score {args.run_dir}`", file=sys.stderr)


if __name__ == "__main__":
    main()
