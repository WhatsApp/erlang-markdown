###-----------------------------------------------------------------------------
### %CopyrightBegin%
###
### SPDX-License-Identifier: Apache-2.0
###
### Copyright (c) Meta Platforms, Inc. and affiliates.
### Copyright (c) WhatsApp LLC
###
### Licensed under the Apache License, Version 2.0 (the "License");
### you may not use this file except in compliance with the License.
### You may obtain a copy of the License at
###
###     http://www.apache.org/licenses/LICENSE-2.0
###
### Unless required by applicable law or agreed to in writing, software
### distributed under the License is distributed on an "AS IS" BASIS,
### WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
### See the License for the specific language governing permissions and
### limitations under the License.
###
### %CopyrightEnd%
###-----------------------------------------------------------------------------

PROJECT = markdown
PROJECT_DESCRIPTION = markdown
PROJECT_VERSION = 1.0.0

# Keep Erlang.mk's dependency bootstrap on the supported Rebar3 release.
REBAR3_COMMIT ?= 3.27.1

include erlang.mk

.PHONY: bench cover eqwalizer distclean-eqwalizer ex_doc markdown_ex_doc

# Arch detection.

ifeq ($(ARCH),)
UNAME_M := $(shell uname -m)

ifeq ($(UNAME_M),amd64)
ARCH = x86_64
else ifeq ($(UNAME_M),x86_64)
ARCH = x86_64
else ifeq ($(UNAME_M),arm64)
ARCH = aarch64
else ifeq ($(UNAME_M),aarch64)
ARCH = aarch64
else
$(error Unable to detect architecture. Please open a ticket with the output of uname -s.)
endif

export ARCH
endif

# Configuration.
ELP_VERSION ?= 2026-10-05
ELP_OTP_VERSION ?= 29.0

ELP ?= $(CURDIR)/_build/tools/elp-$(ELP_VERSION)-otp-$(ELP_OTP_VERSION)-$(PLATFORM)-$(ARCH)
export ELP

ifeq ($(PLATFORM),darwin)
	ELP_URL ?= https://github.com/WhatsApp/erlang-language-platform/releases/download/${ELP_VERSION}/elp-macos-${ARCH}-apple-darwin-otp-${ELP_OTP_VERSION}.tar.gz
else
	ELP_URL ?= https://github.com/WhatsApp/erlang-language-platform/releases/download/${ELP_VERSION}/elp-linux-${ARCH}-unknown-linux-gnu-otp-${ELP_OTP_VERSION}.tar.gz
endif

# Batch checks must finish independently of ELP's persistent daemon.
ELP_OPTS ?= --no-connect
# The analysis profile adds eqwalizer_support, which supplies eqWAlizer's OTP spec
# overrides. ELP applies --as only together with --rebar.
ELP_PROFILE ?= test,analysis
ELP_BUILD_DIR ?= $(CURDIR)/_elp_build
ELP_ARCHIVE = elp-$(ELP_VERSION).tar.gz
EX_DOC_OUTPUT ?= doc-ex_doc
MARKDOWN_EX_DOC_OUTPUT ?= doc-markdown_ex_doc

# Core targets.

help::
	$(verbose) printf "%s\n" "" \
		"eqwalizer targets:" \
		"  eqwalizer    Run 'elp eqwalize-all' on the current project"

help::
	$(verbose) printf "%s\n" "" \
		"documentation targets:" \
		"  markdown_ex_doc  Generate project documentation with the markdown_ex_doc fork" \
		"  ex_doc           Generate project documentation with upstream ExDoc"

markdown_ex_doc:
	$(verbose) rebar3 as docs markdown_ex_doc -a markdown -o $(MARKDOWN_EX_DOC_OUTPUT)
	$(verbose) printf "markdown_ex_doc output: apps/markdown/$(MARKDOWN_EX_DOC_OUTPUT)/index.html\n"

ex_doc:
	$(verbose) rebar3 as docs ex_doc -a markdown -o $(EX_DOC_OUTPUT)
	$(verbose) printf "ExDoc output: apps/markdown/$(EX_DOC_OUTPUT)/index.html\n"

BENCH_OUTPUT ?= _build/bench/markdown_bench/results.term

bench:
	$(verbose) rebar3 as bench compile
	$(verbose) MARKDOWN_BENCH_OUTPUT="$(BENCH_OUTPUT)" erl -noshell -pa _build/bench/lib/*/ebin \
		-eval 'markdown_bench:run(), halt().'

cover:
	$(verbose) rebar3 ct --cover
	$(verbose) rebar3 cover
	$(verbose) printf "Cover report: _build/test/cover/index.html\n"

distclean:: distclean-eqwalizer

# Plugin-specific targets.

$(ELP):
	$(verbose) mkdir -p $(ELP_BUILD_DIR) $(dir $(ELP))
	$(verbose) echo "Downloading eqwalizer from: "$(ELP_URL)
	$(verbose) $(call core_http_get,$(ELP_BUILD_DIR)/$(ELP_ARCHIVE),$(ELP_URL))
	$(verbose) cd $(ELP_BUILD_DIR) && \
		tar -xzf $(ELP_ARCHIVE)
	$(gen_verbose) cp $(ELP_BUILD_DIR)/elp $(ELP)
	$(verbose) chmod +x $(ELP)
	$(verbose) rm -rf $(ELP_BUILD_DIR)

eqwalizer: $(ELP)
	$(verbose) $(ELP) eqwalize-all --rebar --as $(ELP_PROFILE) --bail-on-error $(ELP_OPTS)

distclean-eqwalizer:
	$(gen_verbose) rm -rf $(ELP)

.PHONY: erlfmt erlfmt-check distclean-erlfmt format

# Configuration.
ERLFMT_VERSION ?= 1.8.0

ERLFMT ?= $(CURDIR)/_build/tools/erlfmt-$(ERLFMT_VERSION)
export ERLFMT

ERLFMT_URL ?= https://github.com/WhatsApp/erlfmt/archive/refs/tags/v$(ERLFMT_VERSION).tar.gz
ERLFMT_OPTS ?=
ERLFMT_FILES ?= \
	'apps/{markdown,markdown_debug,markdown_test,markdown_bench,markdown_e2e_pandoc,markdown_e2e_markdown_rs}/{src,include,test}/**/*.{hrl,erl,app.src,app.src.script}' \
	'apps/{markdown,markdown_debug,markdown_test,markdown_bench,markdown_e2e_pandoc,markdown_e2e_markdown_rs}/{rebar.config,rebar.config.script}' \
	'apps/{markdown,markdown_debug,markdown_test,markdown_bench,markdown_e2e_pandoc,markdown_e2e_markdown_rs}/test/**/*.config' \
	'plugins/*/{src,include,test}/**/*.{hrl,erl,app.src,app.src.script}' \
	'plugins/*/{rebar.config,rebar.config.script}' \
	'{rebar.config,rebar.config.script}'
ERLFMT_BUILD_DIR ?= $(CURDIR)/_erlfmt_build
ERLFMT_CODE_ARCHIVE = $(ERLFMT_VERSION).tar.gz

ERLFMT_REBAR3_URL ?= https://s3.amazonaws.com/rebar3/rebar3
ERLFMT_REBAR3 ?= rebar3

# Core targets.

help::
	$(verbose) printf "%s\n" "" \
		"erlfmt targets:" \
		"  erlfmt       Run erlfmt or download the default otherwise" \
		"  erlfmt-check Run erlfmt --check"

distclean:: distclean-erlfmt

# Plugin-specific targets.

$(ERLFMT):
	$(verbose) mkdir -p $(ERLFMT_BUILD_DIR) $(dir $(ERLFMT))
ifeq ($(shell command -v $(ERLFMT_REBAR3)),)
	$(verbose) echo "Downloading Rebar3 from: "$(ERLFMT_REBAR3_URL)
	$(verbose) $(call core_http_get,$(ERLFMT_BUILD_DIR)/rebar3,$(ERLFMT_REBAR3_URL))
	$(verbose) chmod +x $(ERLFMT_BUILD_DIR)/rebar3
	$(eval ERLFMT_REBAR3 := $(ERLFMT_BUILD_DIR)/rebar3)
else
	$(verbose) echo "Using Rebar3: "$(ERLFMT_REBAR3)
endif
	$(verbose) echo "Downloading erlfmt from: "$(ERLFMT_URL)
	$(verbose) $(call core_http_get,$(ERLFMT_BUILD_DIR)/$(ERLFMT_CODE_ARCHIVE),$(ERLFMT_URL))
	$(verbose) cd $(ERLFMT_BUILD_DIR) && \
		tar -xzf $(ERLFMT_CODE_ARCHIVE) && \
		cd erlfmt-$(ERLFMT_VERSION) && \
		REBAR_BASE_DIR=_build $(ERLFMT_REBAR3) as release escriptize
	$(gen_verbose) cp $(ERLFMT_BUILD_DIR)/erlfmt-$(ERLFMT_VERSION)/_build/release/bin/erlfmt $(ERLFMT)
	$(verbose) chmod +x $(ERLFMT)
	$(verbose) rm -rf $(ERLFMT_BUILD_DIR)/erlfmt-$(ERLFMT_VERSION)
	$(verbose) rm $(ERLFMT_BUILD_DIR)/$(ERLFMT_CODE_ARCHIVE)
	$(verbose) rm -f $(ERLFMT_BUILD_DIR)/rebar3
	$(verbose) rm -rf $(ERLFMT_BUILD_DIR)

erlfmt: $(ERLFMT)
	$(verbose) $(ERLFMT) --verbose --write --require-pragma --print-width=120 $(ERLFMT_FILES)

erlfmt-check: $(ERLFMT)
	$(verbose) $(ERLFMT) --verbose --check --require-pragma --print-width=120 $(ERLFMT_FILES)

distclean-erlfmt:
	$(gen_verbose) rm -rf $(ERLFMT)

format: $(ERLFMT)
	$(verbose) $(MAKE) erlfmt

.PHONY: lint lint-dialyzer lint-eqwalizer lint-format lint-xref

lint:: lint-format lint-eqwalizer lint-xref lint-dialyzer

lint-dialyzer:
	$(verbose) rebar3 dialyzer

lint-eqwalizer: eqwalizer

lint-format: erlfmt-check

lint-xref:
	$(verbose) rebar3 xref
