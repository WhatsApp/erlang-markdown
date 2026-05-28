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
-module(markdown_mdast_basic_statem).
-moduledoc """
Append-only state machine for generated MDAST round trips.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-28", modified => "2026-05-28"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-behaviour(proper_statem).

-include_lib("common_test/include/ct.hrl").
-include_lib("markdown/include/markdown_mdast.hrl").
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
    append_flow/2
]).

%% Types
-type state() :: [markdown_mdast_node:t()].
-type append_result() :: ok | {error, map()}.

%%%=============================================================================
%%% proper_statem callbacks
%%%=============================================================================

-spec initial_state() -> state().
initial_state() ->
    [].

-spec command(state()) -> proper_types:type().
command(Nodes) when is_list(Nodes) ->
    ?LET(Node, markdown_mdast_generators:roundtrip_flow(), {call, ?MODULE, append_flow, [Nodes, Node]}).

-spec precondition(State, SymbolicCall) -> boolean() when
    State :: state(),
    SymbolicCall :: proper_statem:symbolic_call().
precondition(Nodes, {call, ?MODULE, append_flow, [ExpectedNodes, Node]}) ->
    Nodes =:= ExpectedNodes andalso flow_node(Node);
precondition(_Nodes, _SymbolicCall) ->
    false.

-spec postcondition(DynamicState, SymbolicCall, Result) -> boolean() when
    DynamicState :: state(),
    SymbolicCall :: proper_statem:symbolic_call(),
    Result :: append_result().
postcondition(_Nodes, {call, ?MODULE, append_flow, [_ExpectedNodes, _Node]}, ok) ->
    true;
postcondition(Nodes, SymbolicCall, Result) ->
    ct:log(
        error,
        ?MAX_IMPORTANCE,
        "Error: postcondition failure in ~w:~s/~w~nState = ~tp~nSymbolicCall = ~tp~nResult = ~tp~n",
        [
            ?MODULE,
            ?FUNCTION_NAME,
            ?FUNCTION_ARITY,
            Nodes,
            SymbolicCall,
            Result
        ]
    ),
    false.

-spec next_state(State, Result, SymbolicCall) -> State when
    State :: state(),
    Result :: dynamic(),
    SymbolicCall :: proper_statem:symbolic_call().
next_state(
    Nodes,
    _Result,
    {call, ?MODULE, append_flow, [Nodes, Node = #markdown_mdast_node{inner = #markdown_mdast_paragraph{}}]}
) ->
    Nodes ++ [Node];
next_state(
    Nodes,
    _Result,
    {call, ?MODULE, append_flow, [Nodes, Node = #markdown_mdast_node{inner = #markdown_mdast_heading{}}]}
) ->
    Nodes ++ [Node];
next_state(
    Nodes, _Result, {call, ?MODULE, append_flow, [Nodes, Node = #markdown_mdast_node{inner = #markdown_mdast_code{}}]}
) ->
    Nodes ++ [Node];
next_state(
    Nodes,
    _Result,
    {call, ?MODULE, append_flow, [Nodes, Node = #markdown_mdast_node{inner = #markdown_mdast_thematic_break{}}]}
) ->
    Nodes ++ [Node];
next_state(
    Nodes,
    _Result,
    {call, ?MODULE, append_flow, [
        Nodes, Node = #markdown_mdast_node{inner = #markdown_mdast_blockquote{position = none}}
    ]}
) ->
    Nodes ++ [Node];
next_state(Nodes, _Result, _SymbolicCall) ->
    Nodes.

%%%=============================================================================
%%% Command API
%%%=============================================================================

-spec append_flow(state(), markdown_mdast_node:t()) -> append_result().
append_flow(Nodes, Node) when is_list(Nodes) ->
    Root = root_from_children(Nodes ++ [Node]),
    Markdown = markdown_mdast_test_markdown:to_markdown(Root),
    case markdown:to_mdast(Markdown, markdown_parse_options:default()) of
        {ok, ParsedRoot} ->
            case markdown_mdast_equiv:equivalent(Root, ParsedRoot) of
                true ->
                    ok;
                false ->
                    {error, #{
                        reason => mdast_mismatch,
                        markdown => Markdown,
                        generated_root => markdown_mdast_equiv:normalize(Root),
                        parsed_root => markdown_mdast_equiv:normalize(ParsedRoot)
                    }}
            end;
        {error, Reason} ->
            {error, #{reason => {parse, Reason}, markdown => Markdown}}
    end.

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec root_from_children(state()) -> markdown_mdast_node:t().
root_from_children(Children) ->
    Root = (markdown_mdast_root:new())#markdown_mdast_root{
        children = markdown_vec:from_list(Children),
        position = none
    },
    markdown_mdast_node:root(Root).

-spec flow_node(term()) -> boolean().
flow_node(#markdown_mdast_node{inner = #markdown_mdast_paragraph{position = none}}) ->
    true;
flow_node(#markdown_mdast_node{inner = #markdown_mdast_heading{position = none, depth = Depth}}) when
    Depth >= 1 andalso Depth =< 6
->
    true;
flow_node(#markdown_mdast_node{inner = #markdown_mdast_code{position = none, lang = none, meta = none}}) ->
    true;
flow_node(#markdown_mdast_node{inner = #markdown_mdast_thematic_break{position = none}}) ->
    true;
flow_node(#markdown_mdast_node{inner = #markdown_mdast_blockquote{children = Children, position = none}}) ->
    blockquote_children(markdown_vec:to_list(Children));
flow_node(_) ->
    false.

-spec blockquote_children(term()) -> boolean().
blockquote_children(Children) when is_list(Children) ->
    lists:all(fun blockquote_child/1, Children);
blockquote_children(_Children) ->
    false.

-spec blockquote_child(term()) -> boolean().
blockquote_child(#markdown_mdast_node{inner = #markdown_mdast_paragraph{position = none}}) ->
    true;
blockquote_child(#markdown_mdast_node{inner = #markdown_mdast_heading{position = none, depth = Depth}}) when
    Depth >= 1 andalso Depth =< 6
->
    true;
blockquote_child(#markdown_mdast_node{inner = #markdown_mdast_code{position = none, lang = none, meta = none}}) ->
    true;
blockquote_child(#markdown_mdast_node{inner = #markdown_mdast_thematic_break{position = none}}) ->
    true;
blockquote_child(_Node) ->
    false.
