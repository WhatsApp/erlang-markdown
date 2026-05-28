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
-module(markdown_e2e_pandoc_statem).
-moduledoc """
Append-only state machine for generated CommonMark comparisons against pandoc.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-behaviour(proper_statem).

-include_lib("common_test/include/ct.hrl").
-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% proper_statem callbacks
-export([
    initial_state/0,
    command/1,
    precondition/2,
    postcondition/3,
    next_state/3
]).
%% Command API
-export([
    append_block/2
]).

%% Types
-type block() :: binary().
-type state() :: [block()].
-type compare_result() :: ok | {error, map()}.

%%%=============================================================================
%%% proper_statem callbacks
%%%=============================================================================

-spec initial_state() -> state().
initial_state() ->
    [].

-spec command(state()) -> proper_types:type().
command(Blocks) when is_list(Blocks) ->
    ?LET(Block, commonmark_block(), {call, ?MODULE, append_block, [Blocks, Block]}).

-spec precondition(State, SymbolicCall) -> boolean() when
    State :: state(),
    SymbolicCall :: proper_statem:symbolic_call().
precondition(Blocks, {call, ?MODULE, append_block, [ExpectedBlocks, Block]}) ->
    Blocks =:= ExpectedBlocks andalso is_binary(Block).

-spec postcondition(DynamicState, SymbolicCall, Result) -> boolean() when
    DynamicState :: state(),
    SymbolicCall :: proper_statem:symbolic_call(),
    Result :: compare_result().
postcondition(_Blocks, {call, ?MODULE, append_block, [_ExpectedBlocks, _Block]}, ok) ->
    true;
postcondition(Blocks, SymbolicCall, Result) ->
    ct:log(
        error,
        ?MAX_IMPORTANCE,
        "Error: postcondition failure in ~w:~s/~w~nState = ~tp~nSymbolicCall = ~tp~nResult = ~tp~n",
        [
            ?MODULE,
            ?FUNCTION_NAME,
            ?FUNCTION_ARITY,
            Blocks,
            SymbolicCall,
            Result
        ]
    ),
    false.

-spec next_state(State, Result, SymbolicCall) -> State when
    State :: state(),
    Result :: dynamic(),
    SymbolicCall :: proper_statem:symbolic_call().
next_state(Blocks, _Result, {call, ?MODULE, append_block, [Blocks, Block]}) when is_binary(Block) ->
    Blocks ++ [Block].

%%%=============================================================================
%%% Command API
%%%=============================================================================

-spec append_block(state(), block()) -> compare_result().
append_block(Blocks, Block) when is_list(Blocks) andalso is_binary(Block) ->
    Doc = blocks_to_binary(Blocks ++ [Block]),
    {ok, MarkdownHtml} = markdown:to_html(Doc),
    case markdown_e2e_pandoc:to_html(Doc) of
        {ok, PandocHtml} ->
            case markdown_e2e_html:equivalent(MarkdownHtml, PandocHtml) of
                true ->
                    ok;
                false ->
                    {error, #{
                        reason => html_mismatch,
                        markdown => Doc,
                        markdown_html => MarkdownHtml,
                        pandoc_html => PandocHtml
                    }}
            end;
        {error, Reason} ->
            {error, #{reason => {pandoc, Reason}, markdown => Doc}}
    end.

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec commonmark_block() -> proper_types:type().
commonmark_block() ->
    frequency([
        {8, markdown_e2e_generators:commonmark_paragraph()},
        {3, markdown_e2e_generators:commonmark_heading()},
        {2, markdown_e2e_generators:commonmark_unordered_list()},
        {2, markdown_e2e_generators:commonmark_ordered_list()},
        {2, markdown_e2e_generators:commonmark_block_quote()},
        {2, markdown_e2e_generators:commonmark_fenced_code()}
    ]).

-spec blocks_to_binary(state()) -> binary().
blocks_to_binary(Blocks) ->
    iolist_to_binary(lists:join(<<"\n\n">>, Blocks)).
