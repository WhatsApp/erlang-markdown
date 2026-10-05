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
-module(markdown_e2e_html).
-moduledoc """
HTML fragment normalization helpers for external renderer comparisons.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% Public API
-export([
    equivalent/2,
    normalize_fragment/1
]).

%%%=============================================================================
%%% Public API
%%%=============================================================================

-doc """
Return whether two rendered HTML fragments are equivalent after normalization.

This is intended for end-to-end comparisons against external renderers, where
insignificant formatting differences in the fragment text should not fail the
test.
""".
-spec equivalent(Left, Right) -> boolean() when
    Left :: binary(),
    Right :: binary().
equivalent(Left, Right) when is_binary(Left) andalso is_binary(Right) ->
    normalize_fragment(Left) =:= normalize_fragment(Right).

-doc """
Normalize an HTML fragment for renderer comparison.

Canonicalize line endings, default ordered-list type attributes, and formatting
whitespace at block boundaries. Whitespace between inline elements remains a
separator. Contents of pre/code and raw-text elements retain their whitespace,
including final code newlines.

This is a conservative comparison of renderer fragments, not a browser/CSS
equivalence check. Unknown elements and attributes are preserved.
""".
-spec normalize_fragment(Html) -> Html when Html :: binary().
normalize_fragment(Html) when is_binary(Html) ->
    %% Keep tags intact even when an attribute contains `>` or tag-like text.
    %% `{return, binary}` yields only binaries, which the `re:split/3` spec cannot express.
    Parts = markdown_test:dynamic_cast(
        re:split(
            normalize_newlines(Html),
            <<"(<!--.*?-->|</?[A-Za-z](?:[^\"'>]|\"[^\"]*\"|'[^']*')*>)">>,
            [dotall, {return, binary}]
        )
    ),
    iolist_to_binary(normalize_parts(Parts, [], true)).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec normalize_newlines(binary()) -> binary().
normalize_newlines(Html) ->
    Html1 = binary:replace(Html, <<"\r\n">>, <<"\n">>, [global]),
    binary:replace(Html1, <<"\r">>, <<"\n">>, [global]).

-spec normalize_parts([binary()], [binary()], boolean()) -> iodata().
normalize_parts([Text, Tag | Rest], Protected, PreviousBlock) ->
    Info = tag_info(Tag),
    Block = is_block(Info),
    [
        normalize_text(Text, Protected, PreviousBlock orelse Block),
        normalize_tag(Tag, Protected),
        normalize_parts(Rest, protect(Info, Protected), Block)
    ];
normalize_parts([Text], Protected, _PreviousBlock) ->
    normalize_text(Text, Protected, true);
normalize_parts([], _Protected, _PreviousBlock) ->
    [].

-spec normalize_text(binary(), [binary()], boolean()) -> binary().
normalize_text(<<>>, _Protected, _BlockBoundary) ->
    <<>>;
normalize_text(Text, [], BlockBoundary) ->
    case {trim(Text), BlockBoundary} of
        {<<>>, true} -> <<>>;
        {<<>>, false} -> <<" ">>;
        _ -> Text
    end;
normalize_text(Text, _Protected, _BlockBoundary) ->
    Text.

-spec normalize_tag(binary(), [binary()]) -> binary().
normalize_tag(<<"<ol type=\"1\">">>, []) ->
    <<"<ol>">>;
normalize_tag(Tag, _Protected) ->
    Tag.

-spec tag_info(binary()) -> {open | close, binary()} | other.
tag_info(Tag) ->
    case
        re:run(Tag, <<"^<(/?)([A-Za-z][A-Za-z0-9]*)(?=[\\s/>])">>, [
            {capture, [1, 2], binary}
        ])
    of
        {match, [<<>>, Name]} -> {open, string:lowercase(Name)};
        {match, [<<"/">>, Name]} -> {close, string:lowercase(Name)};
        nomatch -> other
    end.

-spec is_block({open | close, binary()} | other) -> boolean().
is_block({_Direction, Name}) ->
    lists:member(Name, [
        <<"blockquote">>,
        <<"div">>,
        <<"dl">>,
        <<"dt">>,
        <<"dd">>,
        <<"h1">>,
        <<"h2">>,
        <<"h3">>,
        <<"h4">>,
        <<"h5">>,
        <<"h6">>,
        <<"hr">>,
        <<"li">>,
        <<"ol">>,
        <<"p">>,
        <<"pre">>,
        <<"ul">>,
        <<"table">>,
        <<"thead">>,
        <<"tbody">>,
        <<"tfoot">>,
        <<"tr">>,
        <<"th">>,
        <<"td">>
    ]);
is_block(other) ->
    false.

-spec protect({open | close, binary()} | other, [binary()]) -> [binary()].
protect({open, Name}, Protected) when
    Name =:= <<"pre">> orelse Name =:= <<"code">> orelse
        Name =:= <<"textarea">> orelse Name =:= <<"script">> orelse Name =:= <<"style">>
->
    [Name | Protected];
protect({close, Name}, [Name | Rest]) ->
    Rest;
protect(_Info, Protected) ->
    Protected.

-spec trim(binary()) -> binary().
trim(Html) ->
    trim_right(trim_left(Html)).

-spec trim_left(binary()) -> binary().
trim_left(<<Char, Rest/bytes>>) when
    Char =:= $\s orelse Char =:= $\t orelse Char =:= $\n orelse Char =:= $\f
->
    trim_left(Rest);
trim_left(Html) ->
    Html.

-spec trim_right(binary()) -> binary().
trim_right(Html) ->
    trim_right(Html, byte_size(Html)).

-spec trim_right(binary(), non_neg_integer()) -> binary().
trim_right(Html, Size) when Size > 0 ->
    case binary:at(Html, Size - 1) of
        Char when Char =:= $\s orelse Char =:= $\t orelse Char =:= $\n orelse Char =:= $\f ->
            trim_right(Html, Size - 1);
        _Char ->
            binary:part(Html, 0, Size)
    end;
trim_right(_Html, 0) ->
    <<>>.
