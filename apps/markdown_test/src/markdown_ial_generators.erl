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
-module(markdown_ial_generators).
-moduledoc """
Shared PropEr generators for inline attribute list markdown.

The initial surface is deliberately small: block IAL attached to paragraphs and
ATX headings, direct and spaced span IAL attached to links, images, and inline
code, and shortcut/collapsed/full image-reference IAL, with simple word-only
`id`, `class`, and `data-kind` attributes.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Public API - Block IAL generators
-export([
    block_ial/0,
    block_ial_heading/0,
    block_ial_paragraph/0
]).

%% Public API - Span IAL generators
-export([
    collapsed_reference_image_ial/0,
    full_reference_image_ial/0,
    reference_image_ial/0,
    span_ial/0,
    span_ial_image/0,
    span_ial_inline_code/0,
    span_ial_link/0,
    spaced_span_ial/0,
    spaced_span_ial_image/0,
    spaced_span_ial_inline_code/0,
    spaced_span_ial_link/0
]).

%% Types
-type block_kind() :: paragraph | {heading, 1..6}.
-type block_ial_case() :: {block_kind(), Markdown :: binary(), Attributes :: markdown_ial:attributes()}.
-type span_target() ::
    {link, Label :: binary(), Url :: binary()}
    | {image, Alt :: binary(), Url :: binary()}
    | {inline_code, Code :: binary()}.
-type span_ial_case() :: {
    Target :: span_target(),
    Markdown :: binary(),
    Attributes :: markdown_ial:attributes()
}.
-type reference_image_ial_case() :: {
    Markdown :: binary(),
    Alt :: binary(),
    Identifier :: binary(),
    Url :: binary(),
    Title :: binary(),
    Attributes :: markdown_ial:attributes()
}.
-type attribute_values() :: {Id :: binary(), Class :: binary(), DataKind :: binary()}.

-export_type([
    block_kind/0,
    block_ial_case/0,
    reference_image_ial_case/0,
    span_ial_case/0,
    span_target/0
]).

%%%=============================================================================
%%% Block IAL generators
%%%=============================================================================

-doc "Generate either a paragraph or ATX heading with a following block IAL.".
-spec block_ial() -> proper_types:type().
block_ial() ->
    frequency([
        {2, block_ial_paragraph()},
        {1, block_ial_heading()}
    ]).

-doc "Generate a paragraph followed by a block IAL attribute line.".
-spec block_ial_paragraph() -> proper_types:type().
block_ial_paragraph() ->
    ?LET(
        {Text, AttributeValues},
        {ial_text(), attribute_values()},
        block_ial_case(paragraph, Text, AttributeValues)
    ).

-doc "Generate an ATX heading followed by a block IAL attribute line.".
-spec block_ial_heading() -> proper_types:type().
block_ial_heading() ->
    ?LET(
        {Depth, Text, AttributeValues},
        {range(1, 6), ial_text(), attribute_values()},
        block_ial_case({heading, Depth}, Text, AttributeValues)
    ).

%%%=============================================================================
%%% Span IAL generators
%%%=============================================================================

-doc "Generate a link, image, or inline code span with an immediately attached IAL.".
-spec span_ial() -> proper_types:type().
span_ial() ->
    frequency([
        {1, span_ial_link()},
        {1, span_ial_image()},
        {1, span_ial_inline_code()}
    ]).

-doc "Generate an inline link with an immediately attached span IAL.".
-spec span_ial_link() -> proper_types:type().
span_ial_link() ->
    ?LET(
        {Label, Url, AttributeValues},
        {ial_text(), safe_url(), attribute_values()},
        span_ial_case({link, Label, Url}, AttributeValues)
    ).

-doc "Generate an inline image with an immediately attached span IAL.".
-spec span_ial_image() -> proper_types:type().
span_ial_image() ->
    ?LET(
        {Alt, Url, AttributeValues},
        {ial_text(), safe_url(), attribute_values()},
        span_ial_case({image, Alt, Url}, AttributeValues)
    ).

-doc "Generate an inline code span with an immediately attached span IAL.".
-spec span_ial_inline_code() -> proper_types:type().
span_ial_inline_code() ->
    ?LET(
        {Code, AttributeValues},
        {ial_word(), attribute_values()},
        span_ial_case({inline_code, Code}, AttributeValues)
    ).

-doc "Generate a link, image, or inline code span with a space before its IAL.".
-spec spaced_span_ial() -> proper_types:type().
spaced_span_ial() ->
    frequency([
        {1, spaced_span_ial_link()},
        {1, spaced_span_ial_image()},
        {1, spaced_span_ial_inline_code()}
    ]).

-doc "Generate an inline link with a space before its span IAL.".
-spec spaced_span_ial_link() -> proper_types:type().
spaced_span_ial_link() ->
    ?LET(
        {Label, Url, AttributeValues},
        {ial_text(), safe_url(), attribute_values()},
        spaced_span_ial_case({link, Label, Url}, AttributeValues)
    ).

-doc "Generate an inline image with a space before its span IAL.".
-spec spaced_span_ial_image() -> proper_types:type().
spaced_span_ial_image() ->
    ?LET(
        {Alt, Url, AttributeValues},
        {ial_text(), safe_url(), attribute_values()},
        spaced_span_ial_case({image, Alt, Url}, AttributeValues)
    ).

-doc "Generate an inline code span with a space before its span IAL.".
-spec spaced_span_ial_inline_code() -> proper_types:type().
spaced_span_ial_inline_code() ->
    ?LET(
        {Code, AttributeValues},
        {ial_word(), attribute_values()},
        spaced_span_ial_case({inline_code, Code}, AttributeValues)
    ).

-doc "Generate a shortcut reference image with an immediately attached IAL.".
-spec reference_image_ial() -> proper_types:type().
reference_image_ial() ->
    ?LET(
        {Label, Url, Title, AttributeValues},
        {ial_word(), safe_url(), ial_text(), attribute_values()},
        reference_image_ial_case(Label, Url, Title, AttributeValues)
    ).

-doc "Generate a full reference image with an immediately attached IAL.".
-spec full_reference_image_ial() -> proper_types:type().
full_reference_image_ial() ->
    ?LET(
        {Alt, Identifier, Url, Title, AttributeValues},
        {ial_text(), ial_word(), safe_url(), ial_text(), attribute_values()},
        full_reference_image_ial_case(Alt, Identifier, Url, Title, AttributeValues)
    ).

-doc "Generate a collapsed reference image with an immediately attached IAL.".
-spec collapsed_reference_image_ial() -> proper_types:type().
collapsed_reference_image_ial() ->
    ?LET(
        {Identifier, Url, Title, AttributeValues},
        {ial_word(), safe_url(), ial_text(), attribute_values()},
        collapsed_reference_image_ial_case(Identifier, Url, Title, AttributeValues)
    ).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec block_ial_case(block_kind(), Text, attribute_values()) -> block_ial_case() when
    Text :: binary().
block_ial_case(Kind, Text, AttributeValues) ->
    AttributeData = attribute_data(AttributeValues),
    {Kind, block_to_markdown(Kind, Text, AttributeData), attributes_to_vec(AttributeValues)}.

-spec block_to_markdown(block_kind(), Text, AttributeData) -> Markdown when
    Text :: binary(),
    AttributeData :: binary(),
    Markdown :: binary().
block_to_markdown(paragraph, Text, AttributeData) ->
    <<Text/bytes, "\n", AttributeData/bytes, "\n">>;
block_to_markdown({heading, Depth}, Text, AttributeData) ->
    Prefix = binary:copy(<<"#">>, Depth),
    <<Prefix/bytes, " ", Text/bytes, "\n", AttributeData/bytes, "\n">>.

-spec span_ial_case(span_target(), attribute_values()) -> span_ial_case().
span_ial_case(Target, AttributeValues) ->
    span_ial_case(Target, direct, AttributeValues).

-spec spaced_span_ial_case(span_target(), attribute_values()) -> span_ial_case().
spaced_span_ial_case(Target, AttributeValues) ->
    span_ial_case(Target, spaced, AttributeValues).

-spec span_ial_case(span_target(), direct | spaced, attribute_values()) -> span_ial_case().
span_ial_case(Target, Attachment, AttributeValues) ->
    AttributeData = attribute_data(AttributeValues),
    {Target, span_to_markdown(Target, Attachment, AttributeData), attributes_to_vec(AttributeValues)}.

-spec span_to_markdown(span_target(), direct | spaced, AttributeData) -> Markdown when
    AttributeData :: binary(),
    Markdown :: binary().
span_to_markdown({link, Label, Url}, Attachment, AttributeData) ->
    Separator = span_ial_separator(Attachment),
    <<"[", Label/bytes, "](", Url/bytes, ")", Separator/bytes, AttributeData/bytes, "\n">>;
span_to_markdown({image, Alt, Url}, Attachment, AttributeData) ->
    Separator = span_ial_separator(Attachment),
    <<"![", Alt/bytes, "](", Url/bytes, ")", Separator/bytes, AttributeData/bytes, "\n">>;
span_to_markdown({inline_code, Code}, Attachment, AttributeData) ->
    Separator = span_ial_separator(Attachment),
    <<"`", Code/bytes, "`", Separator/bytes, AttributeData/bytes, "\n">>.

-spec reference_image_ial_case(Label, Url, Title, attribute_values()) -> reference_image_ial_case() when
    Label :: binary(),
    Url :: binary(),
    Title :: binary().
reference_image_ial_case(Label, Url, Title, AttributeValues) ->
    AttributeData = attribute_data(AttributeValues),
    Markdown =
        <<"[", Label/bytes, "]: ", Url/bytes, " \"", Title/bytes, "\"\n\n![", Label/bytes, "]", AttributeData/bytes,
            "\n">>,
    {Markdown, Label, Label, Url, Title, attributes_to_vec(AttributeValues)}.

-spec full_reference_image_ial_case(Alt, Identifier, Url, Title, attribute_values()) ->
    reference_image_ial_case()
when
    Alt :: binary(),
    Identifier :: binary(),
    Url :: binary(),
    Title :: binary().
full_reference_image_ial_case(Alt, Identifier, Url, Title, AttributeValues) ->
    AttributeData = attribute_data(AttributeValues),
    Markdown =
        <<"[", Identifier/bytes, "]: ", Url/bytes, " \"", Title/bytes, "\"\n\n![", Alt/bytes, "][", Identifier/bytes,
            "]", AttributeData/bytes, "\n">>,
    {Markdown, Alt, Identifier, Url, Title, attributes_to_vec(AttributeValues)}.

-spec collapsed_reference_image_ial_case(Identifier, Url, Title, attribute_values()) ->
    reference_image_ial_case()
when
    Identifier :: binary(),
    Url :: binary(),
    Title :: binary().
collapsed_reference_image_ial_case(Identifier, Url, Title, AttributeValues) ->
    AttributeData = attribute_data(AttributeValues),
    Markdown =
        <<"[", Identifier/bytes, "]: ", Url/bytes, " \"", Title/bytes, "\"\n\n![", Identifier/bytes, "][]",
            AttributeData/bytes, "\n">>,
    {Markdown, Identifier, Identifier, Url, Title, attributes_to_vec(AttributeValues)}.

-spec span_ial_separator(direct | spaced) -> binary().
span_ial_separator(direct) ->
    <<>>;
span_ial_separator(spaced) ->
    <<" ">>.

-spec attribute_values() -> proper_types:raw_type().
attribute_values() ->
    {ial_word(), ial_word(), ial_word()}.

-spec attribute_data(attribute_values()) -> binary().
attribute_data({Id, Class, DataKind}) ->
    <<"{:#", Id/bytes, " .", Class/bytes, " data-kind=", DataKind/bytes, "}">>.

-spec attributes_to_vec(attribute_values()) -> markdown_ial:attributes().
attributes_to_vec({Id, Class, DataKind}) ->
    markdown_vec:from_list([
        markdown_mdast_attribute:new(<<"id">>, Id),
        markdown_mdast_attribute:new(<<"class">>, Class),
        markdown_mdast_attribute:new(<<"data-kind">>, DataKind)
    ]).

-spec ial_text() -> proper_types:type().
ial_text() ->
    ?LET(
        Words,
        non_empty(mostly_small_list(ial_word())),
        words_to_binary(Words)
    ).

-spec ial_word() -> proper_types:type().
ial_word() ->
    ?LET(
        {First, Rest},
        {range($a, $z), resize(7, list(ial_word_rest_char()))},
        list_to_binary([First | Rest])
    ).

-spec ial_word_rest_char() -> proper_types:type().
ial_word_rest_char() ->
    frequency([
        {10, range($a, $z)},
        {5, range($0, $9)},
        {1, elements([$-])}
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
        {url_scheme(), resize(3, list(ial_word()))},
        absolute_url_to_binary(Scheme, Segments)
    ).

-spec relative_url() -> proper_types:type().
relative_url() ->
    ?LET(
        Segments,
        resize(3, non_empty(list(ial_word()))),
        url_segments_to_binary(Segments)
    ).

-spec url_scheme() -> proper_types:type().
url_scheme() ->
    elements([<<"http">>, <<"https">>]).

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

-spec words_to_binary([binary()]) -> binary().
words_to_binary([]) ->
    <<>>;
words_to_binary([Word]) ->
    Word;
words_to_binary([Word | Rest]) ->
    RestBinary = words_to_binary(Rest),
    <<Word/bytes, " ", RestBinary/bytes>>.
