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
-module(markdown_util_normalize_identifier_prop).
-moduledoc """
PropEr properties for `markdown_util_normalize_identifier`.

The generated inputs exercise bounded ASCII reference identifiers, including
letters, digits, Markdown whitespace, and punctuation that identifier labels
commonly contain.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_normalize_identifier_ascii_contracts/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_normalize_identifier_ascii_contracts() -> proper:test().
prop_normalize_identifier_ascii_contracts() ->
    ?FORALL(Value, bounded_ascii_identifier(), normalize_identifier_ascii_contracts(Value)).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec bounded_ascii_identifier() -> proper_types:type().
bounded_ascii_identifier() ->
    ?LET(Chars, resize(24, list(ascii_identifier_byte())), ascii_identifier_binary(Chars)).

-spec ascii_identifier_byte() -> proper_types:type().
ascii_identifier_byte() ->
    frequency([
        {8, range($a, $z)},
        {8, range($A, $Z)},
        {6, range($0, $9)},
        {5, elements([$\s, $\t, $\r, $\n])},
        {1, elements([$_, $-, $.])}
    ]).

-spec ascii_identifier_binary(Value) -> binary() when Value :: term().
ascii_identifier_binary(Value) ->
    ascii_identifier_binary(Value, <<>>).

-spec ascii_identifier_binary(Value, Acc) -> binary() when Value :: term(), Acc :: binary().
ascii_identifier_binary([], Acc) ->
    Acc;
ascii_identifier_binary([Char | Rest], Acc) when is_integer(Char) andalso Char >= 0 andalso Char =< 255 ->
    ascii_identifier_binary(Rest, <<Acc/bytes, Char:8>>);
ascii_identifier_binary([_Char | Rest], Acc) ->
    ascii_identifier_binary(Rest, Acc);
ascii_identifier_binary(_Value, _Acc) ->
    <<>>.

-spec normalize_identifier_ascii_contracts(Value) -> boolean() when Value :: term().
normalize_identifier_ascii_contracts(Value) when is_binary(Value) ->
    normalize_identifier_binary_contracts(Value);
normalize_identifier_ascii_contracts(_Value) ->
    false.

-spec normalize_identifier_binary_contracts(Value) -> boolean() when Value :: binary().
normalize_identifier_binary_contracts(Value) ->
    Normalized = markdown_util_normalize_identifier:normalize_identifier(Value),
    Surrounded = surround_with_markdown_whitespace(Value),
    Normalized =:= markdown_util_normalize_identifier:normalize_identifier(Normalized) andalso
        Normalized =:= markdown_util_normalize_identifier:normalize_identifier(Surrounded) andalso
        no_edge_space(Normalized) andalso
        no_markdown_line_whitespace(Normalized) andalso
        no_adjacent_spaces(Normalized).

-spec surround_with_markdown_whitespace(Value) -> binary() when Value :: binary().
surround_with_markdown_whitespace(Value) ->
    <<$\s, $\t, $\r, $\n, Value/bytes, $\n, $\r, $\t, $\s>>.

-spec no_edge_space(Value) -> boolean() when Value :: binary().
no_edge_space(<<>>) ->
    true;
no_edge_space(<<$\s, _Rest/bytes>>) ->
    false;
no_edge_space(Value) ->
    binary:last(Value) =/= $\s.

-spec no_markdown_line_whitespace(Value) -> boolean() when Value :: binary().
no_markdown_line_whitespace(Value) ->
    nomatch =:= binary:match(Value, [<<"\t">>, <<"\r">>, <<"\n">>]).

-spec no_adjacent_spaces(Value) -> boolean() when Value :: binary().
no_adjacent_spaces(Value) ->
    nomatch =:= binary:match(Value, <<"  ">>).
