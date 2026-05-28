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
-module(markdown_mdast_basic_prop).
-moduledoc """
PropEr properties for basic MDAST generation.

The first MDAST properties are structural: generated nodes should use the
expected public record shape, keep positions unset, expose container children
through `markdown_mdast_node:children/1`, and stringify to binaries.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_text_leaf_to_string/0,
    prop_inline_code_leaf_to_string/0,
    prop_code_leaf_to_string/0,
    prop_container_children_roundtrip/0,
    prop_container_to_string_matches_children/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_text_leaf_to_string() -> proper:test().
prop_text_leaf_to_string() ->
    ?FORALL(Node, markdown_mdast_generators:text(), text_leaf_to_string(Node)).

-spec prop_inline_code_leaf_to_string() -> proper:test().
prop_inline_code_leaf_to_string() ->
    ?FORALL(Node, markdown_mdast_generators:inline_code(), inline_code_leaf_to_string(Node)).

-spec prop_code_leaf_to_string() -> proper:test().
prop_code_leaf_to_string() ->
    ?FORALL(Node, markdown_mdast_generators:code(), code_leaf_to_string(Node)).

-spec prop_container_children_roundtrip() -> proper:test().
prop_container_children_roundtrip() ->
    ?FORALL(Node, markdown_mdast_generators:container(), container_children_roundtrip(Node)).

-spec prop_container_to_string_matches_children() -> proper:test().
prop_container_to_string_matches_children() ->
    ?FORALL(Node, markdown_mdast_generators:container(), container_to_string_matches_children(Node)).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec text_leaf_to_string(markdown_mdast_node:t()) -> boolean().
text_leaf_to_string(
    Node = #markdown_mdast_node{
        inner = #markdown_mdast_text{value = Value, position = none}
    }
) ->
    literal_node_to_string(Node, Value);
text_leaf_to_string(_) ->
    false.

-spec inline_code_leaf_to_string(markdown_mdast_node:t()) -> boolean().
inline_code_leaf_to_string(
    Node = #markdown_mdast_node{
        inner = #markdown_mdast_inline_code{value = Value, position = none}
    }
) ->
    literal_node_to_string(Node, Value);
inline_code_leaf_to_string(_) ->
    false.

-spec code_leaf_to_string(markdown_mdast_node:t()) -> boolean().
code_leaf_to_string(
    Node = #markdown_mdast_node{
        inner = #markdown_mdast_code{value = Value, position = none, lang = none, meta = none}
    }
) ->
    literal_node_to_string(Node, Value);
code_leaf_to_string(_) ->
    false.

-spec literal_node_to_string(markdown_mdast_node:t(), binary()) -> boolean().
literal_node_to_string(Node, Value) ->
    markdown_mdast_node:children(Node) =:= none andalso
        markdown_mdast_node:position(Node) =:= none andalso
        markdown_mdast_node:to_string(Node) =:= Value.

-spec container_children_roundtrip(markdown_mdast_node:t()) -> boolean().
container_children_roundtrip(Node = #markdown_mdast_node{}) ->
    case container_children(Node) of
        {some, ExpectedChildren} ->
            case markdown_mdast_node:children(Node) of
                {some, ActualChildren} ->
                    ActualList = markdown_vec:to_list(ActualChildren),
                    ExpectedList = markdown_vec:to_list(ExpectedChildren),
                    ActualList =:= ExpectedList andalso all_nodes(ActualList);
                none ->
                    false
            end;
        none ->
            false
    end;
container_children_roundtrip(_) ->
    false.

-spec container_to_string_matches_children(markdown_mdast_node:t()) -> boolean().
container_to_string_matches_children(Node = #markdown_mdast_node{}) ->
    case markdown_mdast_node:children(Node) of
        {some, Children} ->
            Expected = child_strings_to_binary(markdown_vec:to_list(Children)),
            String = markdown_mdast_node:to_string(Node),
            is_binary(String) andalso String =:= Expected;
        none ->
            false
    end;
container_to_string_matches_children(_) ->
    false.

-spec container_children(markdown_mdast_node:t()) -> markdown_option:t(markdown_vec:t(markdown_mdast_node:t())).
container_children(#markdown_mdast_node{
    inner = #markdown_mdast_paragraph{children = Children, position = none}
}) ->
    {some, Children};
container_children(#markdown_mdast_node{
    inner = #markdown_mdast_heading{children = Children, position = none, depth = Depth}
}) when
    Depth >= 1 andalso Depth =< 6
->
    {some, Children};
container_children(#markdown_mdast_node{
    inner = #markdown_mdast_root{children = Children, position = none}
}) ->
    {some, Children};
container_children(_) ->
    none.

-spec all_nodes([term()]) -> boolean().
all_nodes([]) ->
    true;
all_nodes([#markdown_mdast_node{} | Rest]) ->
    all_nodes(Rest);
all_nodes(_) ->
    false.

-spec child_strings_to_binary([markdown_mdast_node:t()]) -> binary().
child_strings_to_binary(Children) ->
    iolist_to_binary([markdown_mdast_node:to_string(Child) || Child <- Children]).
