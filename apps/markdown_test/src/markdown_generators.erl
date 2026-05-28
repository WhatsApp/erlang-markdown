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
-module(markdown_generators).
-moduledoc """
Shared PropEr generators for markdown documents and fragments.

This module provides reusable generators for property-based testing of the
markdown parser and renderer. Generators produce binaries representing valid
CommonMark markdown (with some extensions), along with their expected HTML
output or MDAST structure where applicable.

## Design principles

- Start conservative: basic blocks, simple inlines, no raw HTML/MDX/GFM tables
- Expected output known by construction where possible
- Use `proper_markdown_test` helpers for size/complexity control
- Prefer small structures via `mostly_small_list/1`

## Generator categories

- **Text**: plain text, whitespace handling
- **Blocks**: paragraphs, headings, thematic breaks, block quotes, lists
- **Inlines**: emphasis, strong, links, inline code, text
- **Documents**: sequences of blocks
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Public API - Document generators
-export([
    document/0
]).

%% Public API - Block generators
-export([
    paragraph/0,
    heading/0,
    thematic_break/0
]).

%% Public API - Inline generators
-export([
    text/0,
    emphasis/0,
    strong/0
]).

%% Public API - Helper generators
-export([
    plain_text/0,
    word/0,
    words/0
]).

%%%=============================================================================
%%% Document generators
%%%=============================================================================

-spec document() -> proper_types:type().
document() ->
    ?LET(
        Blocks,
        non_empty(mostly_small_list(block())),
        blocks_to_binary(Blocks)
    ).

-spec block() -> proper_types:type().
block() ->
    frequency([
        {10, paragraph()},
        {3, heading()},
        {1, thematic_break()}
    ]).

-spec blocks_to_binary([binary()]) -> binary().
blocks_to_binary(Blocks) ->
    iolist_to_binary(lists:join(<<"\n\n">>, Blocks)).

%%%=============================================================================
%%% Block generators
%%%=============================================================================

-spec paragraph() -> proper_types:type().
paragraph() ->
    ?LET(
        Inlines,
        non_empty(mostly_small_list(inline())),
        inlines_to_binary(Inlines)
    ).

-spec heading() -> proper_types:type().
heading() ->
    ?LET(
        {Depth, Inlines},
        {range(1, 6), mostly_small_list(inline())},
        heading_to_binary(Depth, Inlines)
    ).

-spec heading_to_binary(Depth :: 1..6, Inlines :: [binary()]) -> binary().
heading_to_binary(Depth, Inlines) ->
    Prefix = binary:copy(<<"#">>, Depth),
    Content = inlines_to_binary(Inlines),
    <<Prefix/bytes, " ", Content/bytes>>.

-spec thematic_break() -> proper_types:type().
thematic_break() ->
    elements([
        <<"***">>,
        <<"---">>,
        <<"___">>
    ]).

%%%=============================================================================
%%% Inline generators
%%%=============================================================================

-spec inline() -> proper_types:type().
inline() ->
    frequency([
        {20, text()},
        {2, emphasis()},
        {2, strong()}
    ]).

-spec text() -> proper_types:type().
text() ->
    plain_text().

-spec emphasis() -> proper_types:type().
emphasis() ->
    ?LET(
        Content,
        plain_text(),
        <<"*", Content/bytes, "*">>
    ).

-spec strong() -> proper_types:type().
strong() ->
    ?LET(
        Content,
        plain_text(),
        <<"**", Content/bytes, "**">>
    ).

-spec inlines_to_binary([binary()]) -> binary().
inlines_to_binary(Inlines) ->
    iolist_to_binary(Inlines).

%%%=============================================================================
%%% Helper generators
%%%=============================================================================

-spec plain_text() -> proper_types:type().
plain_text() ->
    ?LET(
        Words,
        words(),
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
        {5, range($0, $9)},
        {1, elements([$-, $_])}
    ]).

-spec words() -> proper_types:type().
words() ->
    ?SIZED(Size, resize(min(Size, 5), non_empty(list(word())))).

-spec words_to_binary([binary()]) -> binary().
words_to_binary([]) ->
    <<>>;
words_to_binary([Word]) ->
    Word;
words_to_binary([Word | Rest]) ->
    RestBinary = words_to_binary(Rest),
    <<Word/bytes, " ", RestBinary/bytes>>.
