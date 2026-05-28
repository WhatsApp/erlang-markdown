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
-module(markdown_util_encode_prop).
-moduledoc """
PropEr properties for `markdown_util_encode`.

The single property in this module compares `markdown_util_encode:encode/2`
against a byte-by-byte reference encoder on randomly generated binaries that
mix the ASCII alphabet, digits, common punctuation, control whitespace, and
the four HTML-dangerous bytes plus NUL.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_encode_ascii_contracts/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_encode_ascii_contracts() -> proper:outer_test().
prop_encode_ascii_contracts() ->
    ?FORALL(Value, bounded_encode_binary(), encode_ascii_contracts(Value)).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec bounded_encode_binary() -> proper_types:type().
bounded_encode_binary() ->
    ?LET(Chars, resize(32, list(encode_byte())), encode_binary(Chars)).

-spec encode_byte() -> proper_types:type().
encode_byte() ->
    frequency([
        {12, safe_ascii_byte()},
        {3, elements([0, 16#26, 16#22, 16#3C, 16#3E])}
    ]).

-spec safe_ascii_byte() -> proper_types:type().
safe_ascii_byte() ->
    frequency([
        {8, range($a, $z)},
        {8, range($A, $Z)},
        {6, range($0, $9)},
        {3, elements([$\s, $\t, $\n, $\r])},
        {2, elements([$-, $_, $., $/, $:, $;, $=, $?, $!, $', $(, $), $[, $], ${, $}])}
    ]).

-spec encode_binary(Value) -> binary() when Value :: term().
encode_binary(Value) ->
    encode_binary(Value, <<>>).

-spec encode_binary(Value, Acc) -> binary() when Value :: term(), Acc :: binary().
encode_binary([], Acc) ->
    Acc;
encode_binary([Byte | Rest], Acc) when is_integer(Byte) andalso Byte >= 0 andalso Byte =< 255 ->
    encode_binary(Rest, <<Acc/bytes, Byte:8>>);
encode_binary([_Byte | Rest], Acc) ->
    encode_binary(Rest, Acc);
encode_binary(_Value, _Acc) ->
    <<>>.

-spec encode_ascii_contracts(Value) -> boolean() when Value :: term().
encode_ascii_contracts(Value) when is_binary(Value) ->
    markdown_util_encode:encode(Value, false) =:= reference_encode(Value, false) andalso
        markdown_util_encode:encode(Value, true) =:= reference_encode(Value, true);
encode_ascii_contracts(_Value) ->
    false.

-spec reference_encode(Value, EncodeHtml) -> binary() when
    Value :: binary(), EncodeHtml :: boolean().
reference_encode(Value, EncodeHtml) ->
    reference_encode(Value, EncodeHtml, <<>>).

-spec reference_encode(Value, EncodeHtml, Acc) -> binary() when
    Value :: binary(), EncodeHtml :: boolean(), Acc :: binary().
reference_encode(<<Byte:8, Rest/bytes>>, EncodeHtml, Acc) ->
    case reference_escape(Byte, EncodeHtml) of
        {escaped, Escaped} ->
            reference_encode(Rest, EncodeHtml, <<Acc/bytes, Escaped/bytes>>);
        pass ->
            reference_encode(Rest, EncodeHtml, <<Acc/bytes, Byte:8>>)
    end;
reference_encode(<<>>, _EncodeHtml, Acc) ->
    Acc.

-spec reference_escape(Byte, EncodeHtml) -> {escaped, binary()} | pass when
    Byte :: byte(), EncodeHtml :: boolean().
reference_escape(0, _EncodeHtml) ->
    {escaped, <<16#FFFD/utf8>>};
reference_escape(16#26, true) ->
    {escaped, <<"&amp;">>};
reference_escape(16#22, true) ->
    {escaped, <<"&quot;">>};
reference_escape(16#3C, true) ->
    {escaped, <<"&lt;">>};
reference_escape(16#3E, true) ->
    {escaped, <<"&gt;">>};
reference_escape(_Byte, _EncodeHtml) ->
    pass.
