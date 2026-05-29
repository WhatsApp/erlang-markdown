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
-module(markdown_e2e_generators).
-moduledoc """
Conservative markdown generators for external renderer comparisons.

These generators intentionally stay within a small CommonMark subset that should
render the same HTML across conforming implementations.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Public API
-export([
    commonmark_block_quote/0,
    commonmark_document/0,
    commonmark_fenced_code/0,
    commonmark_heading/0,
    commonmark_ordered_list/0,
    commonmark_paragraph/0,
    commonmark_unordered_list/0
]).

%%%=============================================================================
%%% Public API
%%%=============================================================================

-doc """
Generate a non-empty CommonMark document as a binary.

The document is assembled from conservative block generators separated by blank
lines. It is intended for external renderer comparison tests, not for arbitrary
binary input generation or exhaustive CommonMark coverage.
""".
-spec commonmark_document() -> proper_types:type().
commonmark_document() ->
    ?LET(
        Blocks,
        non_empty(mostly_small_list(commonmark_block())),
        blocks_to_binary(Blocks)
    ).

-doc """
Generate a paragraph containing one or more alphanumeric words.

The emitted binary avoids inline punctuation and extension syntax so renderer
comparisons exercise plain CommonMark text.
""".
-spec commonmark_paragraph() -> proper_types:type().
commonmark_paragraph() ->
    plain_text().

-doc """
Generate an ATX heading as a binary.

The heading depth is between 1 and 6, followed by a single space and plain
alphanumeric text.
""".
-spec commonmark_heading() -> proper_types:type().
commonmark_heading() ->
    ?LET(
        {Depth, Text},
        {range(1, 6), plain_text()},
        heading_to_binary(Depth, Text)
    ).

-doc """
Generate an unordered list as a binary.

Each item is a single-line `- ` list item containing plain alphanumeric text.
Nested lists, loose items, and continuation blocks are outside this conservative
comparison subset.
""".
-spec commonmark_unordered_list() -> proper_types:type().
commonmark_unordered_list() ->
    ?LET(
        Items,
        non_empty(mostly_small_list(plain_text())),
        unordered_list_to_binary(Items)
    ).

-doc """
Generate an ordered list as a binary.

Items are numbered from 1 with `N. ` markers and contain plain alphanumeric
text. Nested lists, loose items, and alternate start numbers are outside this
conservative comparison subset.
""".
-spec commonmark_ordered_list() -> proper_types:type().
commonmark_ordered_list() ->
    ?LET(
        Items,
        non_empty(mostly_small_list(plain_text())),
        ordered_list_to_binary(Items)
    ).

-doc """
Generate a block quote as a binary.

The quote is a single `> ` line containing plain alphanumeric text; nested or
multi-line quote structures are intentionally outside this generator.
""".
-spec commonmark_block_quote() -> proper_types:type().
commonmark_block_quote() ->
    ?LET(Text, plain_text(), block_quote_to_binary(Text)).

-doc """
Generate a fenced code block as a binary.

The block uses plain triple-backtick fences and one or more alphanumeric content
lines. Info strings and nested fences are intentionally outside this generator.
""".
-spec commonmark_fenced_code() -> proper_types:type().
commonmark_fenced_code() ->
    ?LET(Lines, non_empty(mostly_small_list(plain_text())), fenced_code_to_binary(Lines)).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec commonmark_block() -> proper_types:type().
commonmark_block() ->
    frequency([
        {8, commonmark_paragraph()},
        {3, commonmark_heading()},
        {2, commonmark_unordered_list()},
        {2, commonmark_ordered_list()},
        {2, commonmark_block_quote()},
        {2, commonmark_fenced_code()}
    ]).

-spec blocks_to_binary([binary()]) -> binary().
blocks_to_binary(Blocks) ->
    iolist_to_binary(lists:join(<<"\n\n">>, Blocks)).

-spec heading_to_binary(Depth, Text) -> binary() when
    Depth :: 1..6,
    Text :: binary().
heading_to_binary(Depth, Text) ->
    Prefix = binary:copy(<<"#">>, Depth),
    <<Prefix/bytes, " ", Text/bytes>>.

-spec unordered_list_to_binary([binary()]) -> binary().
unordered_list_to_binary(Items) ->
    Lines = [<<"- ", Item/bytes>> || Item <- Items],
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec ordered_list_to_binary([binary()]) -> binary().
ordered_list_to_binary(Items) ->
    {Lines, _} = lists:mapfoldl(
        fun(Item, N) ->
            NBin = integer_to_binary(N),
            {<<NBin/bytes, ". ", Item/bytes>>, N + 1}
        end,
        1,
        Items
    ),
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec block_quote_to_binary(binary()) -> binary().
block_quote_to_binary(Text) ->
    <<"> ", Text/bytes>>.

-spec fenced_code_to_binary([binary()]) -> binary().
fenced_code_to_binary(Lines) ->
    Code = lines_to_binary(Lines),
    <<"```\n", Code/bytes, "\n```">>.

-spec plain_text() -> proper_types:type().
plain_text() ->
    ?LET(
        Words,
        non_empty(mostly_small_list(word())),
        words_to_binary(Words)
    ).

-spec word() -> proper_types:type().
word() ->
    ?LET(
        Chars,
        resize(8, non_empty(list(word_char()))),
        list_to_binary(Chars)
    ).

-spec word_char() -> proper_types:type().
word_char() ->
    frequency([
        {10, range($a, $z)},
        {10, range($A, $Z)},
        {5, range($0, $9)}
    ]).

-spec words_to_binary([binary()]) -> binary().
words_to_binary([Word]) ->
    Word;
words_to_binary([Word | Rest]) ->
    RestBinary = words_to_binary(Rest),
    <<Word/bytes, " ", RestBinary/bytes>>.

-spec lines_to_binary([binary()]) -> binary().
lines_to_binary(Lines) ->
    iolist_to_binary(lists:join(<<"\n">>, Lines)).
