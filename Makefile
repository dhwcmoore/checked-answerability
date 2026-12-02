# Checked answerability prototype.
#
#   make            proofs, extraction, build, tests and demo screens
#   make proofs     compile the Rocq development
#   make extract    regenerate ocaml/extracted and ocaml/extracted_ledger from the Rocq development
#   make test       run the test suite (expectations, verifier, tamper tests)
#   make demo       write reports, certificates and HTML screens to out/
#   make verify     verify every certificate in out/ with the independent verifier
#   make paired     prepare (once), verify and score the paired experiment in out/paired-v1
#   make withhold   prepare (once), verify and score the withholding pilot in out/withhold-v1
#   make assume     prepare (once), verify and score the assumption experiment in out/assume-v1-haiku
#   make runs       verify and rescore every registered experiment run, residency and ledger
#   make test-runner        test the model runner against a local mock of both APIs, on both runs
#   make check-extraction   fail if ocaml/extracted or ocaml/extracted_ledger is stale
#   make clean      remove build products and generated screens; keeps experiment runs in
#                   out/paired-*, out/withhold-*, out/assume-* and out/ledger-*

COQC ?= coqc
COQFLAGS = -R . CheckedAnswerability

.PHONY: all full proofs extract build test demo verify paired withhold assume runs test-runner check-extraction paper clean

all: test demo verify paired withhold assume test-runner

full: extract all

proofs:
	cd theories && $(COQC) $(COQFLAGS) Answerability.v && $(COQC) $(COQFLAGS) Residency.v \
	  && $(COQC) $(COQFLAGS) Ledger.v

extract: proofs
	cd theories && $(COQC) $(COQFLAGS) Extract.v
	cp theories/checked.ml theories/checked.mli ocaml/extracted/
	cd theories && $(COQC) $(COQFLAGS) ExtractLedger.v
	cp theories/ledger_checked.ml theories/ledger_checked.mli ocaml/extracted_ledger/

check-extraction: extract
	git diff --exit-code -- ocaml/extracted 2>/dev/null || \
	  (echo "ocaml/extracted differs from fresh extraction"; exit 1)
	git diff --exit-code -- ocaml/extracted_ledger 2>/dev/null || \
	  (echo "ocaml/extracted_ledger differs from fresh extraction"; exit 1)

build:
	dune build

test: build
	dune test

LEDGER_DEMO_CASE = cases/ledger/L01-unchanged-balance-withdrawal.json

demo: build
	dune exec --no-print-directory ocaml/bin/answer.exe -- -o out --check --ledger-case $(LEDGER_DEMO_CASE) cases/*.json

verify: demo
	@for f in cases/*.json $(LEDGER_DEMO_CASE); do \
	  id=$$(basename $$f .json); \
	  dune exec --no-print-directory ocaml/bin/verify.exe -- $$f out/$$id/certificates/*.json || exit 1; \
	done

PAIRED = dune exec --no-print-directory ocaml/bin/paired.exe --
RUN = out/paired-v1

# A registered run keeps only its manifest, prompts and certificates in Git;
# `refs` regenerates the deterministic replies of the checker and the
# reference heuristics on a fresh clone, and never replaces a reply.
paired: build
	@if [ -e $(RUN)/manifest.json ]; then echo "$(RUN) is already prepared; replies are kept"; \
	  else $(PAIRED) prepare experiments/paired-v1.json $(RUN); fi
	$(PAIRED) verify $(RUN)
	$(PAIRED) refs $(RUN)
	$(PAIRED) score $(RUN)

WITHHOLD = dune exec --no-print-directory ocaml/bin/withhold.exe --
# Another registered run of the same design, for instance on another model:
#   make withhold WSPEC=experiments/withhold-v1-haiku.json WRUN=out/withhold-v1-haiku
WSPEC = experiments/withhold-v1.json
WRUN = out/withhold-v1

withhold: build
	@if [ -e $(WRUN)/manifest.json ]; then echo "$(WRUN) is already prepared; replies are kept"; \
	  else $(WITHHOLD) prepare $(WSPEC) $(WRUN); fi
	@$(WITHHOLD) verify $(WRUN) | grep -c '^ACCEPT' | xargs -I{} echo "{} reference answers accepted by the independent verifier"
	$(WITHHOLD) audit $(WRUN)
	$(WITHHOLD) refs $(WRUN)
	$(WITHHOLD) score $(WRUN)

ASSUME = dune exec --no-print-directory ocaml/bin/assume.exe --
ASPEC = experiments/assume-v1-haiku.json
ARUN = out/assume-v1-haiku

# The assumption experiment; for the Sonnet registration:
#   make assume ASPEC=experiments/assume-v1-sonnet.json ARUN=out/assume-v1-sonnet
assume: build
	@if [ -e $(ARUN)/manifest.json ]; then echo "$(ARUN) is already prepared; replies are kept"; \
	  else $(ASSUME) prepare $(ASPEC) $(ARUN); fi
	@$(ASSUME) verify $(ARUN) | grep -c '^ACCEPT' | xargs -I{} echo "{} reference answers accepted by the independent verifier"
	$(ASSUME) audit $(ARUN)
	$(ASSUME) refs $(ARUN)
	$(ASSUME) score $(ARUN)

runs:
	$(MAKE) paired RUN=out/paired-v1
	$(MAKE) withhold WSPEC=experiments/withhold-v1.json WRUN=out/withhold-v1
	$(MAKE) withhold WSPEC=experiments/withhold-v1-haiku.json WRUN=out/withhold-v1-haiku
	$(MAKE) assume ASPEC=experiments/assume-v1-haiku.json ARUN=out/assume-v1-haiku
	$(MAKE) assume ASPEC=experiments/assume-v1-sonnet.json ARUN=out/assume-v1-sonnet
	$(MAKE) withhold WSPEC=experiments/ledger-withhold-v1.json WRUN=out/ledger-withhold-v1
	$(MAKE) withhold WSPEC=experiments/ledger-withhold-v1-haiku.json WRUN=out/ledger-withhold-v1-haiku

test-runner: paired withhold
	python3 experiments/test_run_models.py $(RUN) _build/default/ocaml/bin/paired.exe
	python3 experiments/test_withhold_runner.py $(WRUN) _build/default/ocaml/bin/withhold.exe

# The paper, which needs a LaTeX installation with biber and latexmk.
paper:
	cd paper && latexmk -pdf -interaction=nonstopmode checked-answerability.tex

clean:
	dune clean
	@# Experiment runs hold model replies that may exist nowhere else; keep them.
	@if [ -d out ]; then find out -mindepth 1 -maxdepth 1 ! -name 'paired-*' ! -name 'withhold-*' ! -name 'assume-*' ! -name 'ledger-*' -exec rm -rf {} +; fi
	cd theories && rm -f *.vo *.vok *.vos *.glob .*.aux .lia.cache checked.ml checked.mli ledger_checked.ml ledger_checked.mli
