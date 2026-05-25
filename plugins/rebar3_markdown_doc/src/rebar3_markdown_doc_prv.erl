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
-module(rebar3_markdown_doc_prv).
-moduledoc """
Generate documentation with `markdown_doc`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-25", modified => "2026-05-25"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    do/1,
    format_error/1,
    init/1
]).

-define(PROVIDER, markdown_doc).
-define(DEPS, [compile]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Add the `markdown_doc` provider to the Rebar state.
""".
-spec init(State) -> {ok, State1} when State :: rebar_state:t(), State1 :: rebar_state:t().
init(State) ->
    Provider = providers:create([
        {name, ?PROVIDER},
        {module, ?MODULE},
        {bare, true},
        {deps, ?DEPS},
        {example, "rebar3 markdown_doc"},
        {opts, opts()},
        {short_desc, "Generate project documentation with markdown_doc"},
        {desc, "Generate project documentation with markdown_doc."}
    ]),
    {ok, rebar_state:add_provider(State, Provider)}.

-doc """
Generate documentation for the current project.
""".
-spec do(State) -> {ok, State} | {error, {?MODULE, term()}} when State :: rebar_state:t().
do(State) ->
    {ParsedOpts, _Args} = rebar_state:command_parsed_args(State),
    ProjectRoot = rebar_state:dir(State),
    OutputDir = output_dir(ProjectRoot, ParsedOpts),
    case markdown_doc:generate(ProjectRoot, OutputDir) of
        {ok, Pages} ->
            rebar_api:info("Generated ~B documentation pages in ~ts", [length(Pages), OutputDir]),
            {ok, State};
        {error, Reason} ->
            {error, {?MODULE, {generate_failed, Reason}}}
    end.

-doc """
Format provider errors.
""".
-spec format_error(Reason) -> iolist() when Reason :: term().
format_error({generate_failed, Reason}) ->
    io_lib:format("markdown_doc failed: ~p", [Reason]);
format_error(Reason) ->
    io_lib:format("~p", [Reason]).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec opts() -> [getopt:option()].
opts() ->
    [
        {output, $o, "output", string, "Write generated docs to this directory"}
    ].

%% @private
-spec output_dir(ProjectRoot, ParsedOpts) -> OutputDir when
    ProjectRoot :: file:filename_all(), ParsedOpts :: [term()], OutputDir :: file:filename().
output_dir(ProjectRoot, ParsedOpts) ->
    case proplists:get_value(output, ParsedOpts) of
        undefined ->
            filename:join([ProjectRoot, "_build", "docs"]);
        Output ->
            filename:absname(Output, ProjectRoot)
    end.
