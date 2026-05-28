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
-module(markdown_mdast_generators).
-moduledoc """
Shared PropEr generators for MDAST nodes.

The initial surface is intentionally small: text, inline code, flow code,
thematic breaks, paragraphs, headings, block quotes, tight lists, and roots.
Generated nodes use public MDAST constructors and leave position information
unset.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-28"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-define(PROPER_NO_IMPORTS, true).

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Public API - Document and flow generators
-export([
    root/0,
    roundtrip_root/0,
    roundtrip_flow/0,
    roundtrip_non_list_flow/0,
    flow/0,
    container/0,
    paragraph/0,
    heading/0,
    blockquote/0,
    list/0,
    code/0,
    thematic_break/0
]).

%% Public API - Inline generators
-export([
    inline/0,
    text/0,
    inline_code/0
]).

%% Types
-type nodes() :: [markdown_mdast_node:t()].

%%%=============================================================================
%%% Document and flow generators
%%%=============================================================================

-spec root() -> proper_types:type().
root() ->
    ?LET(Children, flow_children(), root_from_children(Children)).

-spec roundtrip_root() -> proper_types:type().
roundtrip_root() ->
    ?LET(Children, roundtrip_flow_children(), root_from_children(Children)).

-spec flow() -> proper_types:type().
flow() ->
    proper_types:frequency([
        {5, paragraph()},
        {2, heading()},
        {1, blockquote()},
        {1, list()},
        {1, code()},
        {1, thematic_break()}
    ]).

-spec container() -> proper_types:type().
container() ->
    proper_types:frequency([
        {4, paragraph()},
        {2, heading()},
        {1, blockquote()},
        {1, list()},
        {1, list_item()},
        {1, root()}
    ]).

-spec paragraph() -> proper_types:type().
paragraph() ->
    ?LET(Children, inline_children(), paragraph_from_children(Children)).

-spec heading() -> proper_types:type().
heading() ->
    ?LET({Depth, Children}, {proper_types:range(1, 6), inline_children()}, heading_from_children(Depth, Children)).

-spec blockquote() -> proper_types:type().
blockquote() ->
    ?LET(Children, blockquote_children(), blockquote_from_children(Children)).

-spec list() -> proper_types:type().
list() ->
    ?LET({Kind, Items}, {proper_types:elements([ordered, unordered]), list_items()}, list_from_items(Kind, Items)).

-spec code() -> proper_types:type().
code() ->
    ?LET(Value, code_value(), code_from_value(Value)).

-spec thematic_break() -> proper_types:type().
thematic_break() ->
    proper_types:elements([thematic_break_from_value()]).

-spec roundtrip_flow() -> proper_types:type().
roundtrip_flow() ->
    proper_types:frequency([
        {10, roundtrip_non_list_flow()},
        {1, list()}
    ]).

-spec roundtrip_non_list_flow() -> proper_types:type().
roundtrip_non_list_flow() ->
    proper_types:frequency([
        {5, roundtrip_paragraph()},
        {2, roundtrip_heading()},
        {1, blockquote()},
        {1, code()},
        {1, thematic_break()}
    ]).

-spec roundtrip_paragraph() -> proper_types:type().
roundtrip_paragraph() ->
    ?LET(Children, roundtrip_inline_children(), paragraph_from_children(Children)).

-spec roundtrip_heading() -> proper_types:type().
roundtrip_heading() ->
    ?LET(
        {Depth, Children},
        {proper_types:range(1, 6), roundtrip_inline_children()},
        heading_from_children(Depth, Children)
    ).

%%%=============================================================================
%%% Inline generators
%%%=============================================================================

-spec inline() -> proper_types:type().
inline() ->
    proper_types:frequency([
        {8, text()},
        {1, inline_code()}
    ]).

-spec text() -> proper_types:type().
text() ->
    ?LET(Value, markdown_generators:plain_text(), text_from_value(Value)).

-spec inline_code() -> proper_types:type().
inline_code() ->
    ?LET(Value, markdown_generators:word(), inline_code_from_value(Value)).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec inline_children() -> proper_types:type().
inline_children() ->
    ?SIZED(
        Size,
        proper_types:resize(child_size(Size), proper_types:non_empty(proper_markdown_test:mostly_small_list(inline())))
    ).

-spec flow_children() -> proper_types:type().
flow_children() ->
    ?SIZED(
        Size,
        proper_types:resize(child_size(Size), proper_types:non_empty(proper_markdown_test:mostly_small_list(flow())))
    ).

-spec roundtrip_flow_children() -> proper_types:type().
roundtrip_flow_children() ->
    ?LET(
        Children,
        ?SIZED(
            Size,
            proper_types:resize(
                child_size(Size),
                proper_types:non_empty(proper_markdown_test:mostly_small_list(roundtrip_flow()))
            )
        ),
        separate_adjacent_lists(Children)
    ).

-spec blockquote_children() -> proper_types:type().
blockquote_children() ->
    ?SIZED(
        Size,
        proper_types:resize(
            child_size(Size),
            proper_types:non_empty(proper_markdown_test:mostly_small_list(blockquote_child()))
        )
    ).

-spec blockquote_child() -> proper_types:type().
blockquote_child() ->
    proper_types:frequency([
        {5, roundtrip_paragraph()},
        {2, roundtrip_heading()},
        {1, code()},
        {1, thematic_break()}
    ]).

-spec list_items() -> proper_types:type().
list_items() ->
    ?SIZED(
        Size,
        proper_types:resize(
            child_size(Size), proper_types:non_empty(proper_markdown_test:mostly_small_list(list_item()))
        )
    ).

-spec list_item() -> proper_types:type().
list_item() ->
    ?LET(Paragraph, roundtrip_paragraph(), list_item_from_paragraph(Paragraph)).

-spec child_size(non_neg_integer()) -> pos_integer().
child_size(Size) ->
    max(1, min(Size, 4)).

-spec roundtrip_inline_children() -> proper_types:type().
roundtrip_inline_children() ->
    ?LET(Children, inline_children(), separate_adjacent_inline_code(Children)).

-spec code_value() -> proper_types:type().
code_value() ->
    ?LET(
        Lines,
        proper_types:non_empty(proper_markdown_test:mostly_small_list(markdown_generators:plain_text())),
        lines_to_binary(Lines)
    ).

-spec lines_to_binary([binary()]) -> binary().
lines_to_binary(Lines) ->
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec root_from_children(nodes()) -> markdown_mdast_node:t().
root_from_children(Children) ->
    Root = (markdown_mdast_root:new())#markdown_mdast_root{
        children = markdown_vec:from_list(Children),
        position = none
    },
    markdown_mdast_node:root(Root).

-spec paragraph_from_children(nodes()) -> markdown_mdast_node:t().
paragraph_from_children(Children) ->
    Paragraph = (markdown_mdast_paragraph:new())#markdown_mdast_paragraph{
        children = markdown_vec:from_list(Children),
        position = none
    },
    markdown_mdast_node:paragraph(Paragraph).

-spec heading_from_children(Depth, Children) -> markdown_mdast_node:t() when
    Depth :: 1..6,
    Children :: nodes().
heading_from_children(Depth, Children) ->
    Heading = (markdown_mdast_heading:new())#markdown_mdast_heading{
        children = markdown_vec:from_list(Children),
        position = none,
        depth = Depth
    },
    markdown_mdast_node:heading(Heading).

-spec blockquote_from_children(nodes()) -> markdown_mdast_node:t().
blockquote_from_children(Children) ->
    Blockquote = (markdown_mdast_blockquote:new())#markdown_mdast_blockquote{
        children = markdown_vec:from_list(Children),
        position = none
    },
    markdown_mdast_node:blockquote(Blockquote).

-spec list_from_items(Kind, Items) -> markdown_mdast_node:t() when
    Kind :: ordered | unordered,
    Items :: nodes().
list_from_items(ordered, Items) ->
    List = (markdown_mdast_list:new())#markdown_mdast_list{
        children = markdown_vec:from_list(Items),
        position = none,
        ordered = true,
        start = {some, 1},
        spread = false
    },
    markdown_mdast_node:list(List);
list_from_items(unordered, Items) ->
    List = (markdown_mdast_list:new())#markdown_mdast_list{
        children = markdown_vec:from_list(Items),
        position = none,
        ordered = false,
        start = none,
        spread = false
    },
    markdown_mdast_node:list(List).

-spec list_item_from_paragraph(markdown_mdast_node:t()) -> markdown_mdast_node:t().
list_item_from_paragraph(Paragraph = #markdown_mdast_node{inner = #markdown_mdast_paragraph{}}) ->
    ListItem = (markdown_mdast_list_item:new())#markdown_mdast_list_item{
        children = markdown_vec:from_list([Paragraph]),
        position = none,
        spread = false,
        checked = none
    },
    markdown_mdast_node:list_item(ListItem).

-spec text_from_value(binary()) -> markdown_mdast_node:t().
text_from_value(Value) ->
    Text = (markdown_mdast_text:new())#markdown_mdast_text{
        value = Value,
        position = none
    },
    markdown_mdast_node:text(Text).

-spec inline_code_from_value(binary()) -> markdown_mdast_node:t().
inline_code_from_value(Value) ->
    InlineCode = (markdown_mdast_inline_code:new())#markdown_mdast_inline_code{
        value = Value,
        position = none
    },
    markdown_mdast_node:inline_code(InlineCode).

-spec code_from_value(binary()) -> markdown_mdast_node:t().
code_from_value(Value) ->
    Code = (markdown_mdast_code:new())#markdown_mdast_code{
        value = Value,
        position = none,
        lang = none,
        meta = none
    },
    markdown_mdast_node:code(Code).

-spec thematic_break_from_value() -> markdown_mdast_node:t().
thematic_break_from_value() ->
    markdown_mdast_node:thematic_break(markdown_mdast_thematic_break:new()).

-spec separate_adjacent_lists(nodes()) -> nodes().
separate_adjacent_lists([]) ->
    [];
separate_adjacent_lists([Node | Rest]) ->
    lists:reverse(separate_adjacent_lists(Rest, Node, [Node])).

-spec separate_adjacent_lists(nodes(), markdown_mdast_node:t(), nodes()) -> nodes().
separate_adjacent_lists([], _Previous, Acc) ->
    Acc;
separate_adjacent_lists([Node | Rest], Previous, Acc) ->
    NextAcc =
        case list_node(Previous) andalso list_node(Node) of
            true ->
                [Node, thematic_break_from_value() | Acc];
            false ->
                [Node | Acc]
        end,
    separate_adjacent_lists(Rest, Node, NextAcc).

-spec list_node(markdown_mdast_node:t()) -> boolean().
list_node(#markdown_mdast_node{inner = #markdown_mdast_list{}}) ->
    true;
list_node(_) ->
    false.

-spec separate_adjacent_inline_code(nodes()) -> nodes().
separate_adjacent_inline_code([]) ->
    [];
separate_adjacent_inline_code([Node | Rest]) ->
    lists:reverse(separate_adjacent_inline_code(Rest, Node, [Node])).

-spec separate_adjacent_inline_code(nodes(), markdown_mdast_node:t(), nodes()) -> nodes().
separate_adjacent_inline_code([], _Previous, Acc) ->
    Acc;
separate_adjacent_inline_code([Node | Rest], Previous, Acc) ->
    NextAcc =
        case inline_code_node(Previous) andalso inline_code_node(Node) of
            true ->
                [Node, text_from_value(<<" ">>) | Acc];
            false ->
                [Node | Acc]
        end,
    separate_adjacent_inline_code(Rest, Node, NextAcc).

-spec inline_code_node(markdown_mdast_node:t()) -> boolean().
inline_code_node(#markdown_mdast_node{inner = #markdown_mdast_inline_code{}}) ->
    true;
inline_code_node(_) ->
    false.
