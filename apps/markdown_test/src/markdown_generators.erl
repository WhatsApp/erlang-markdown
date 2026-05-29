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

## Coverage scope

These generators are not a port of the upstream fuzz targets, which feed
arbitrary UTF-8 into multiple parser and renderer modes, and they are not meant
to recreate every fixed CommonMark, GFM, MDX, frontmatter, or math fixture.
They build grammar-aware Erlang binaries for focused parser/renderer
properties where the expected shape is known by construction. Broader fixture
parity and unconstrained byte/string fuzzing are covered by the dedicated
example and end-to-end test suites instead of this shared generator surface.

## Generator categories

- **Text**: plain text, whitespace handling
- **Blocks**: paragraphs, headings, thematic breaks, block quotes, lists
- **Inlines**: emphasis, strong, links, inline code, text
- **Documents**: sequences of blocks
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

-type list_kind() :: {unordered, binary()} | {ordered, 1..9, binary()}.

%% Public API - Document generators
-export([
    document/0
]).

%% Public API - Block generators
-export([
    paragraph/0,
    heading/0,
    thematic_break/0,
    block_quote/0,
    fenced_code_block/0,
    indented_code_block/0,
    unordered_list/0,
    ordered_list/0,
    nested_list/0
]).

%% Public API - Inline generators
-export([
    text/0,
    emphasis/0,
    strong/0,
    inline_code/0,
    link/0,
    image/0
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
        {2, block_quote()},
        {2, fenced_code_block()},
        {2, indented_code_block()},
        {2, unordered_list()},
        {2, ordered_list()},
        {1, nested_list()},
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

-spec block_quote() -> proper_types:type().
block_quote() ->
    ?LET(
        Lines,
        non_empty(mostly_small_list(block_quote_line())),
        block_quote_to_binary(Lines)
    ).

-spec fenced_code_block() -> proper_types:type().
fenced_code_block() ->
    ?LET(
        {Marker, Info, Lines},
        {fence_marker(), fence_info(), code_lines()},
        fenced_code_block_to_binary(Marker, Info, Lines)
    ).

-spec indented_code_block() -> proper_types:type().
indented_code_block() ->
    ?LET(
        Lines,
        code_lines(),
        indented_code_block_to_binary(Lines)
    ).

-spec unordered_list() -> proper_types:type().
unordered_list() ->
    ?LET(
        {Marker, Items},
        {unordered_marker(), non_empty(mostly_small_list(list_item_text()))},
        unordered_list_to_binary(Marker, Items)
    ).

-spec ordered_list() -> proper_types:type().
ordered_list() ->
    ?LET(
        {Start, Separator, Items},
        {range(1, 9), ordered_separator(), non_empty(mostly_small_list(list_item_text()))},
        ordered_list_to_binary(Start, Separator, Items)
    ).

-spec nested_list() -> proper_types:type().
nested_list() ->
    ?LET(
        {OuterKind, ChildKind, ParentItem, ChildItems, SiblingItem},
        {
            list_kind(),
            child_list_kind(),
            list_item_text(),
            non_empty(mostly_small_list(list_item_text())),
            list_item_text()
        },
        nested_list_to_binary(OuterKind, ChildKind, ParentItem, ChildItems, SiblingItem)
    ).

-spec unordered_marker() -> proper_types:type().
unordered_marker() ->
    elements([<<"-">>, <<"*">>, <<"+">>]).

-spec list_kind() -> proper_types:type().
list_kind() ->
    frequency([
        {1, ?LET(Marker, unordered_marker(), {unordered, Marker})},
        {1, ?LET({Start, Separator}, {range(1, 9), ordered_separator()}, {ordered, Start, Separator})}
    ]).

-spec child_list_kind() -> proper_types:type().
child_list_kind() ->
    frequency([
        {1, ?LET(Marker, unordered_marker(), {unordered, Marker})},
        {1, ?LET(Separator, ordered_separator(), {ordered, 1, Separator})}
    ]).

-spec ordered_separator() -> proper_types:type().
ordered_separator() ->
    elements([<<".">>, <<")">>]).

-spec block_quote_line() -> proper_types:type().
block_quote_line() ->
    plain_text().

-spec fence_marker() -> proper_types:type().
fence_marker() ->
    elements([<<"```">>, <<"~~~">>]).

-spec fence_info() -> proper_types:type().
fence_info() ->
    frequency([
        {3, <<>>},
        {1, word()}
    ]).

-spec code_lines() -> proper_types:type().
code_lines() ->
    non_empty(mostly_small_list(code_line())).

-spec code_line() -> proper_types:type().
code_line() ->
    plain_text().

-spec list_item_text() -> proper_types:type().
list_item_text() ->
    ?LET(
        Inlines,
        non_empty(mostly_small_list(inline())),
        inlines_to_binary(Inlines)
    ).

-spec block_quote_to_binary(Lines) -> binary() when Lines :: [binary()].
block_quote_to_binary(Lines) ->
    QuotedLines = [<<"> ", Line/bytes>> || Line <- Lines],
    iolist_to_binary(lists:join(<<"\n">>, QuotedLines)).

-spec fenced_code_block_to_binary(Marker, Info, Lines) -> binary() when
    Marker :: binary(),
    Info :: binary(),
    Lines :: [binary()].
fenced_code_block_to_binary(Marker, Info, Lines) ->
    Body = iolist_to_binary(lists:join(<<"\n">>, Lines)),
    <<Marker/bytes, Info/bytes, "\n", Body/bytes, "\n", Marker/bytes>>.

-spec indented_code_block_to_binary(Lines) -> binary() when Lines :: [binary()].
indented_code_block_to_binary(Lines) ->
    IndentedLines = [<<"    ", Line/bytes>> || Line <- Lines],
    iolist_to_binary(lists:join(<<"\n">>, IndentedLines)).

-spec unordered_list_to_binary(Marker, Items) -> binary() when
    Marker :: binary(),
    Items :: [binary()].
unordered_list_to_binary(Marker, Items) ->
    Lines = [<<Marker/bytes, " ", Item/bytes>> || Item <- Items],
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec ordered_list_to_binary(Start, Separator, Items) -> binary() when
    Start :: 1..9,
    Separator :: binary(),
    Items :: [binary()].
ordered_list_to_binary(Start, Separator, Items) ->
    {Lines, _} = lists:mapfoldl(
        fun(Item, N) ->
            NBin = integer_to_binary(N),
            {<<NBin/bytes, Separator/bytes, " ", Item/bytes>>, N + 1}
        end,
        Start,
        Items
    ),
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec nested_list_to_binary(OuterKind, ChildKind, ParentItem, ChildItems, SiblingItem) -> binary() when
    OuterKind :: list_kind(),
    ChildKind :: list_kind(),
    ParentItem :: binary(),
    ChildItems :: [binary()],
    SiblingItem :: binary().
nested_list_to_binary(OuterKind, ChildKind, ParentItem, ChildItems, SiblingItem) ->
    {ParentPrefix, SiblingPrefix} = top_item_prefixes(OuterKind),
    Indent = binary:copy(<<" ">>, byte_size(ParentPrefix)),
    ChildLines = [<<Indent/bytes, Line/bytes>> || Line <- list_lines(ChildKind, ChildItems)],
    Lines =
        [<<ParentPrefix/bytes, ParentItem/bytes>>] ++
            ChildLines ++
            [<<SiblingPrefix/bytes, SiblingItem/bytes>>],
    iolist_to_binary(lists:join(<<"\n">>, Lines)).

-spec top_item_prefixes(list_kind()) -> {binary(), binary()}.
top_item_prefixes({unordered, Marker}) ->
    Prefix = <<Marker/bytes, " ">>,
    {Prefix, Prefix};
top_item_prefixes({ordered, Start, Separator}) ->
    {ordered_item_prefix(Start, Separator), ordered_item_prefix(Start + 1, Separator)}.

-spec list_lines(list_kind(), [binary()]) -> [binary()].
list_lines({unordered, Marker}, Items) ->
    [<<Marker/bytes, " ", Item/bytes>> || Item <- Items];
list_lines({ordered, Start, Separator}, Items) ->
    {Lines, _} = lists:mapfoldl(
        fun(Item, N) ->
            {<<(ordered_item_prefix(N, Separator))/bytes, Item/bytes>>, N + 1}
        end,
        Start,
        Items
    ),
    Lines.

-spec ordered_item_prefix(pos_integer(), binary()) -> binary().
ordered_item_prefix(N, Separator) ->
    NBin = integer_to_binary(N),
    <<NBin/bytes, Separator/bytes, " ">>.

%%%=============================================================================
%%% Inline generators
%%%=============================================================================

-spec inline() -> proper_types:type().
inline() ->
    frequency([
        {20, text()},
        {2, emphasis()},
        {2, strong()},
        {1, inline_code()},
        {1, link()},
        {1, image()}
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

-spec inline_code() -> proper_types:type().
inline_code() ->
    ?LET(
        Content,
        word(),
        <<"`", Content/bytes, "`">>
    ).

-spec link() -> proper_types:type().
link() ->
    ?LET(
        {Label, Url},
        {plain_text(), safe_url()},
        <<"[", Label/bytes, "](", Url/bytes, ")">>
    ).

-spec image() -> proper_types:type().
image() ->
    ?LET(
        {Alt, Url},
        {plain_text(), safe_url()},
        <<"![", Alt/bytes, "](", Url/bytes, ")">>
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

-spec safe_url() -> proper_types:type().
safe_url() ->
    frequency([
        {2, absolute_url()},
        {1, relative_url()}
    ]).

-spec absolute_url() -> proper_types:type().
absolute_url() ->
    ?LET(
        {Scheme, Segments},
        {url_scheme(), resize(3, list(url_segment()))},
        absolute_url_to_binary(Scheme, Segments)
    ).

-spec relative_url() -> proper_types:type().
relative_url() ->
    ?LET(
        Segments,
        resize(3, non_empty(list(url_segment()))),
        url_segments_to_binary(Segments)
    ).

-spec url_scheme() -> proper_types:type().
url_scheme() ->
    elements([<<"http">>, <<"https">>]).

-spec url_segment() -> proper_types:type().
url_segment() ->
    word().

-spec absolute_url_to_binary(binary(), [binary()]) -> binary().
absolute_url_to_binary(Scheme, Segments) ->
    Path = url_path_to_binary(Segments),
    <<Scheme/bytes, "://example.com", Path/bytes>>.

-spec url_path_to_binary([binary()]) -> binary().
url_path_to_binary([]) ->
    <<>>;
url_path_to_binary(Segments) ->
    Path = url_segments_to_binary(Segments),
    <<"/", Path/bytes>>.

-spec url_segments_to_binary([binary()]) -> binary().
url_segments_to_binary(Segments) ->
    iolist_to_binary(lists:join(<<"/">>, Segments)).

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
