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
Generated CommonMark comparisons against pandoc.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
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

-spec prop_commonmark_html_matches() -> proper:test().
prop_commonmark_html_matches() ->
    ?FORALL(Doc, markdown_e2e_generators:commonmark_document(), commonmark_html_matches(Doc)).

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
