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
through `markdown_mdast_node:children/1`, stringify to binaries, and round trip
through the parser for the supported markdown subset.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-28"}.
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
    prop_container_to_string_matches_children/0,
    prop_normalize_is_idempotent/0,
    prop_equivalent_to_normalized/0,
    prop_parsed_document_normalizes_positions/0,
    prop_generated_root_serializes_and_parses/0,
    prop_stateful_generated_root_serializes_and_parses/1
]).

%% Macros
-define(STATEM, markdown_mdast_basic_statem).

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

-spec prop_normalize_is_idempotent() -> proper:test().
prop_normalize_is_idempotent() ->
    ?FORALL(Node, markdown_mdast_generators:root(), normalize_is_idempotent(Node)).

-spec prop_equivalent_to_normalized() -> proper:test().
prop_equivalent_to_normalized() ->
    ?FORALL(Node, markdown_mdast_generators:root(), equivalent_to_normalized(Node)).

-spec prop_parsed_document_normalizes_positions() -> proper:test().
prop_parsed_document_normalizes_positions() ->
    ?FORALL(Document, markdown_generators:document(), parsed_document_normalizes_positions(Document)).

-spec prop_generated_root_serializes_and_parses() -> proper:test().
prop_generated_root_serializes_and_parses() ->
    ?FORALL(Node, markdown_mdast_generators:roundtrip_root(), generated_root_serializes_and_parses(Node)).

-spec prop_stateful_generated_root_serializes_and_parses(ct_suite:ct_config()) -> proper:test().
prop_stateful_generated_root_serializes_and_parses(Config) ->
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
    inner = #markdown_mdast_blockquote{children = Children, position = none}
}) ->
    {some, Children};
container_children(#markdown_mdast_node{
    inner = #markdown_mdast_list{children = Children, position = none, ordered = false, start = none, spread = false}
}) ->
    {some, Children};
container_children(#markdown_mdast_node{
    inner = #markdown_mdast_list{
        children = Children,
        position = none,
        ordered = true,
        start = {some, 1},
        spread = false
    }
}) ->
    {some, Children};
container_children(#markdown_mdast_node{
    inner = #markdown_mdast_list_item{children = Children, position = none, spread = false, checked = none}
}) ->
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

-spec normalize_is_idempotent(markdown_mdast_node:t()) -> boolean().
normalize_is_idempotent(Node) ->
    Normalized = markdown_mdast_equiv:normalize(Node),
    markdown_mdast_equiv:normalize(Normalized) =:= Normalized andalso
        markdown_mdast_equiv:positionless(Normalized).

-spec equivalent_to_normalized(markdown_mdast_node:t()) -> boolean().
equivalent_to_normalized(Node) ->
    markdown_mdast_equiv:equivalent(Node, markdown_mdast_equiv:normalize(Node)).

-spec parsed_document_normalizes_positions(binary()) -> boolean().
parsed_document_normalizes_positions(Document) ->
    {ok, Root} = markdown:to_mdast(Document, markdown_parse_options:default()),
    NormalizedRoot = markdown_mdast_equiv:normalize(Root),
    markdown_mdast_equiv:positionless(NormalizedRoot) andalso
        markdown_mdast_equiv:equivalent(Root, NormalizedRoot).

-spec generated_root_serializes_and_parses(markdown_mdast_node:t()) -> boolean().
generated_root_serializes_and_parses(Node) ->
    Markdown = markdown_mdast_test_markdown:to_markdown(Node),
    {ok, Parsed} = markdown:to_mdast(Markdown, markdown_parse_options:default()),
    markdown_mdast_equiv:equivalent(Node, Parsed).
