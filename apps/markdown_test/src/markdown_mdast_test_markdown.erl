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
-module(markdown_mdast_test_markdown).
-moduledoc """
Test-only markdown serializer for generated MDAST nodes.

This module intentionally supports only the small subset emitted by
`markdown_mdast_generators`: roots, paragraphs, headings, fenced code blocks,
thematic breaks, block quotes, tight lists, text, and inline code.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-28"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").

%% API
-export([
    to_markdown/1
]).

%% Types
-type list_kind() :: ordered | unordered.

%%%=============================================================================
%%% API
%%%=============================================================================

-spec to_markdown(markdown_mdast_node:t()) -> binary().
to_markdown(Node = #markdown_mdast_node{}) ->
    node_to_markdown(Node).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec node_to_markdown(markdown_mdast_node:t()) -> binary().
node_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}) ->
    Blocks = [flow_to_markdown(Child) || Child <- markdown_vec:to_list(Children)],
    join_blocks(Blocks);
node_to_markdown(Node = #markdown_mdast_node{}) ->
    flow_to_markdown(Node).

-spec flow_to_markdown(markdown_mdast_node:t()) -> binary().
flow_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_paragraph{children = Children}}) ->
    inline_children_to_markdown(Children);
flow_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_heading{children = Children, depth = Depth}}) ->
    Prefix = binary:copy(<<"#">>, Depth),
    Content = inline_children_to_markdown(Children),
    <<Prefix/bytes, " ", Content/bytes>>;
flow_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_blockquote{children = Children}}) ->
    blockquote_children_to_markdown(Children);
flow_to_markdown(#markdown_mdast_node{
    inner = #markdown_mdast_list{children = Children, ordered = false, start = none, spread = false}
}) ->
    list_to_markdown(unordered, 1, Children);
flow_to_markdown(#markdown_mdast_node{
    inner = #markdown_mdast_list{children = Children, ordered = true, start = {some, Start}, spread = false}
}) when
    Start > 0
->
    list_to_markdown(ordered, Start, Children);
flow_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_code{value = Value, lang = none, meta = none}}) ->
    <<"```\n", Value/bytes, "\n```">>;
flow_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_thematic_break{}}) ->
    <<"***">>.

-spec inline_children_to_markdown(markdown_vec:t(markdown_mdast_node:t())) -> binary().
inline_children_to_markdown(Children) ->
    iolist_to_binary([inline_to_markdown(Child) || Child <- markdown_vec:to_list(Children)]).

-spec inline_to_markdown(markdown_mdast_node:t()) -> binary().
inline_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_text{value = Value}}) ->
    escape_text(Value);
inline_to_markdown(#markdown_mdast_node{inner = #markdown_mdast_inline_code{value = Value}}) ->
    <<"`", Value/bytes, "`">>.

-spec blockquote_children_to_markdown(markdown_vec:t(markdown_mdast_node:t())) -> binary().
blockquote_children_to_markdown(Children) ->
    Blocks = [flow_to_markdown(Child) || Child <- markdown_vec:to_list(Children)],
    Lines = binary:split(join_blocks(Blocks), <<"\n">>, [global]),
    iolist_to_binary(lists:join(<<"\n">>, [blockquote_line(Line) || Line <- Lines])).

-spec blockquote_line(binary()) -> binary().
blockquote_line(<<>>) ->
    <<">">>;
blockquote_line(Line) ->
    <<"> ", Line/bytes>>.

-spec list_to_markdown(list_kind(), pos_integer(), markdown_vec:t(markdown_mdast_node:t())) -> binary().
list_to_markdown(Kind, Start, Children) ->
    Lines = list_items_to_markdown(Kind, Start, markdown_vec:to_list(Children)),
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec list_items_to_markdown(list_kind(), pos_integer(), [markdown_mdast_node:t()]) -> [binary()].
list_items_to_markdown(_Kind, _Number, []) ->
    [];
list_items_to_markdown(unordered, Number, [Item | Rest]) ->
    [list_item_to_markdown(<<"-">>, Item) | list_items_to_markdown(unordered, Number, Rest)];
list_items_to_markdown(ordered, Number, [Item | Rest]) ->
    Marker = <<(integer_to_binary(Number))/bytes, ".">>,
    [list_item_to_markdown(Marker, Item) | list_items_to_markdown(ordered, Number + 1, Rest)].

-spec list_item_to_markdown(binary(), markdown_mdast_node:t()) -> binary().
list_item_to_markdown(
    Marker,
    #markdown_mdast_node{inner = #markdown_mdast_list_item{children = Children, spread = false, checked = none}}
) ->
    [
        #markdown_mdast_node{inner = #markdown_mdast_paragraph{children = ParagraphChildren}}
    ] = markdown_vec:to_list(Children),
    Content = inline_children_to_markdown(ParagraphChildren),
    <<Marker/bytes, " ", Content/bytes>>.

-spec join_blocks([binary()]) -> binary().
join_blocks(Blocks) ->
    iolist_to_binary(lists:join(<<"\n\n">>, Blocks)).

-spec escape_text(binary()) -> binary().
escape_text(Value) ->
    iolist_to_binary([escape_byte(Byte) || <<Byte>> <= Value]).

-spec escape_byte(byte()) -> binary().
escape_byte(Byte) when
    Byte =:= $\\ orelse
        Byte =:= $` orelse
        Byte =:= $* orelse
        Byte =:= $_ orelse
        Byte =:= ${ orelse
        Byte =:= $} orelse
        Byte =:= $[ orelse
        Byte =:= $] orelse
        Byte =:= $( orelse
        Byte =:= $) orelse
        Byte =:= $# orelse
        Byte =:= $+ orelse
        Byte =:= $- orelse
        Byte =:= $. orelse
        Byte =:= $! orelse
        Byte =:= $< orelse
        Byte =:= $> orelse
        Byte =:= $|
->
    <<$\\, Byte>>;
escape_byte(Byte) ->
    <<Byte>>.
