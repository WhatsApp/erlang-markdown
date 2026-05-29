%%%-----------------------------------------------------------------------------
%%% %CopyrightBegin%
%%%
%%% SPDX-License-Identifier: Apache-2.0
%%%
%%% Copyright (c) Meta Platforms, Inc. and affiliates.
%%% Copyright (c) WhatsApp LLC
%%%
%%% Licensed under the Apache License, Version 2.0 (the "License");
%%% you may not use this file except in compliance with the License.
%%% You may obtain a copy of the License at
%%%
%%%     http://www.apache.org/licenses/LICENSE-2.0
%%%
%%% Unless required by applicable law or agreed to in writing, software
%%% distributed under the License is distributed on an "AS IS" BASIS,
%%% WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
%%% See the License for the specific language governing permissions and
%%% limitations under the License.
%%%
%%% %CopyrightEnd%
%%%-----------------------------------------------------------------------------
%%% % @format
-module(markdown_e2e_pandoc_prop).
-moduledoc """
PropEr properties comparing generated CommonMark HTML against pandoc.

The properties render generated documents with `markdown:to_html/1`, render the
same input through `markdown_e2e_pandoc:to_html/1`, and compare the resulting
HTML with `markdown_e2e_html:equivalent/2`. Pandoc errors, including an
unavailable `pandoc` executable, are treated as property failures.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_commonmark_html_matches/0,
    prop_stateful_commonmark_html_matches/1
]).

%% Macros
-define(STATEM, markdown_e2e_pandoc_statem).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-doc """
Compare generated CommonMark documents with pandoc-rendered HTML.

Documents come from `markdown_e2e_generators:commonmark_document/0`, which
builds non-empty documents from generated CommonMark blocks. The property
passes only when both renderers produce equivalent HTML; if
`markdown_e2e_pandoc:to_html/1` returns `{error, Reason}`, including when
pandoc is unavailable, the generated case fails.
""".
-spec prop_commonmark_html_matches() -> proper:test().
prop_commonmark_html_matches() ->
    ?FORALL(Doc, markdown_e2e_generators:commonmark_document(), commonmark_html_matches(Doc)).

-doc """
Compare append-only CommonMark command sequences with pandoc-rendered HTML.

Commands are generated from `markdown_e2e_pandoc_statem` and capped with
`resize(8, commands(markdown_e2e_pandoc_statem))`. Each command appends a
generated block and checks the full document against pandoc. Failures from HTML
mismatches or pandoc errors are presented through
`markdown_proper:present_result/4` with the supplied Common Test config.
""".
-spec prop_stateful_commonmark_html_matches(ct_suite:ct_config()) -> proper:test().
prop_stateful_commonmark_html_matches(Config) ->
    ?FORALL(
        Commands,
        resize(8, commands(?STATEM)),
        begin
            RunResult = {_History, _State, _Result} = run_commands(?STATEM, Commands),
            markdown_proper:present_result(?MODULE, Commands, RunResult, Config)
        end
    ).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec commonmark_html_matches(binary()) -> boolean().
commonmark_html_matches(Doc) when is_binary(Doc) ->
    {ok, MarkdownHtml} = markdown:to_html(Doc),
    case markdown_e2e_pandoc:to_html(Doc) of
        {ok, PandocHtml} ->
            markdown_e2e_html:equivalent(MarkdownHtml, PandocHtml);
        {error, _Reason} ->
            false
    end.
