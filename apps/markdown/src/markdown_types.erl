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
-module(markdown_types).
-moduledoc """
Shared Erlang types and Unicode helpers used by the markdown parser.

This module is the portability layer for scalar assumptions that are implicit in
the source algorithms: `option(T)` uses `none | {some, T}`, unsigned integer
aliases model bounded non-negative values, and `usize()` is represented with the
same range as `u64()`.

The Unicode helpers accept Erlang `unicode:chardata()`. Strict conversion
functions raise `badarg` with formatter metadata on malformed or incomplete
input; lossy conversion functions replace malformed input with U+FFFD.
The lossy functions and `unicode_next/1` also accept `lossy_chardata()`, whose
lists may contain integers outside the Unicode scalar range.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_util.hrl").

%% API
-export([
    dynamic_cast/1,
    unicode_binary/1,
    unicode_binary_lossy/1,
    unicode_length/1,
    unicode_next/1,
    unicode_string/1,
    unicode_string_lossy/1,
    usize_max/0
]).
%% Errors API
-export([
    format_error/2
]).

%% Types
-type option(T) :: none | {some, T}.
-type u8() :: 16#00..16#FF.
-type u16() :: 16#0000..16#FFFF.
-type u32() :: 16#00000000..16#FFFFFFFF.
-type u64() :: 16#0000000000000000..16#FFFFFFFFFFFFFFFF.
-type usize() :: u64().
-type lossy_chardata() ::
    unicode:unicode_binary()
    | maybe_improper_list(
        non_neg_integer() | unicode:unicode_binary() | lossy_chardata(), unicode:unicode_binary() | []
    ).

-export_type([
    lossy_chardata/0,
    option/1,
    u8/0,
    u16/0,
    u32/0,
    u64/0,
    usize/0
]).

%% Macros
-define(REPLACEMENT_CHARACTER, 16#FFFD).
-define(is_unicode_codepoint1(C), ((C) >= 16#00 andalso (C) =< 16#7F)).
-define(is_unicode_codepoint2(C), ((C) >= 16#80 andalso (C) =< 16#7FF)).
-define(is_unicode_codepoint3(C),
    (((C) >= 16#800 andalso (C) =< 16#D7FF) orelse ((C) >= 16#E000 andalso (C) =< 16#FFFD))
).
-define(is_unicode_codepoint4(C), ((C) >= 16#10000 andalso (C) =< 16#10FFFF)).
-define(is_unicode_codepoint(C),
    (?is_unicode_codepoint1(C) orelse ?is_unicode_codepoint2(C) orelse ?is_unicode_codepoint3(C) orelse
        ?is_unicode_codepoint4(C))
).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-compile({inline, [dynamic_cast/1]}).
-doc """
Returns `X` unchanged while allowing generated or macro-expanded code to cross a
static type boundary.

This is an Erlang identity helper; it does not validate or convert the value at
runtime.
""".
-spec dynamic_cast(term()) -> dynamic().
dynamic_cast(X) -> X.

-doc """
Converts Unicode chardata to a UTF-8 binary.

Malformed or incomplete input raises `badarg`; `format_error/2` turns the
attached error metadata into a position-oriented Unicode diagnostic.
""".
-spec unicode_binary(CharData) -> UnicodeBinary when
    CharData :: unicode:chardata(), UnicodeBinary :: unicode:unicode_binary().
unicode_binary(CharData) when is_binary(CharData) orelse is_list(CharData) ->
    case unicode:characters_to_binary(CharData, utf8) of
        UnicodeBinary when is_binary(UnicodeBinary) ->
            UnicodeBinary;
        {error, Encoded, Rest} ->
            error_with_info(badarg, [CharData], #{
                1 => {unicode_error, #{encoded => Encoded, length => unicode_length(Encoded), rest => Rest}}
            });
        {incomplete, Encoded, Rest} ->
            error_with_info(badarg, [CharData], #{
                1 => {unicode_incomplete, #{encoded => Encoded, length => unicode_length(Encoded), rest => Rest}}
            })
    end.

-doc """
Converts Unicode chardata to a UTF-8 binary, replacing malformed input with
U+FFFD.

Use `unicode_binary/1` when invalid input should be rejected.
""".
-spec unicode_binary_lossy(CharData) -> UnicodeBinary when
    CharData :: lossy_chardata(), UnicodeBinary :: unicode:unicode_binary().
unicode_binary_lossy(CharData) when is_binary(CharData) orelse is_list(CharData) ->
    %% OTP's chardata() omits the out-of-range integers that this reports as errors.
    case unicode:characters_to_binary(dynamic_cast(CharData), utf8) of
        UnicodeBinary when is_binary(UnicodeBinary) ->
            UnicodeBinary;
        {Reason, Encoded, InvalidCharData} when (Reason =:= error orelse Reason =:= incomplete) ->
            unicode_binary_lossy(Encoded, InvalidCharData)
    end.

-doc """
Reads the next Unicode codepoint from chardata.

The return value is `{Rest, {ok, none}}` at end of input,
`{Rest, {ok, {some, CodePoint}}}` for a decoded codepoint, or
`{Rest, {error, Error}}` when the next sequence is malformed. `Rest` is the
remaining chardata after the consumed bytes, binary segment, or list element.
""".
-spec unicode_next(CharData) -> {Rest, Result} when
    CharData :: lossy_chardata(),
    Rest :: lossy_chardata(),
    Result :: {ok, OptionCodePoint} | {error, Error},
    OptionCodePoint :: markdown_option:t(CodePoint),
    CodePoint :: char(),
    Error ::
        {incomplete_sequence, SequenceLength}
        | {invalid_codepoint, InvalidCodePoint}
        | {malformed_utf8_byte, MalformedUtf8Byte}
        | {overlong_encoding, SequenceLength}
        | {unexpected_continuation_byte, ContinuationByte},
    InvalidCodePoint :: non_neg_integer(),
    MalformedUtf8Byte :: byte(),
    SequenceLength :: pos_integer(),
    ContinuationByte :: byte().
unicode_next(CharData) when is_binary(CharData) ->
    case CharData of
        Rest = <<>> ->
            {Rest, {ok, none}};
        <<CodePoint/utf8, Rest/bytes>> ->
            {Rest, {ok, {some, CodePoint}}};
        % 1-byte sequence (0xxxxxxx)
        <<2#0:1, CodePoint:7, Rest/bytes>> ->
            {Rest, {ok, {some, CodePoint}}};
        % 2-byte sequence (110xxxxx 10xxxxxx)
        <<2#110:3, FirstByte:5, 2#10:2, SecondByte:6, Rest/bytes>> ->
            CodePoint = (FirstByte bsl 6) + SecondByte,
            % Valid range check for 2-byte sequence: 0x80 to 0x7FF
            case CodePoint >= 16#80 andalso CodePoint =< 16#7FF of
                true ->
                    {Rest, {ok, {some, CodePoint}}};
                false ->
                    {Rest, {error, {invalid_codepoint, CodePoint}}}
            end;
        % 3-byte sequence (1110xxxx 10xxxxxx 10xxxxxx)
        <<2#1110:4, FirstByte:4, 2#10:2, SecondByte:6, 2#10:2, ThirdByte:6, Rest/bytes>> ->
            CodePoint = (FirstByte bsl 12) + (SecondByte bsl 6) + ThirdByte,
            % Valid range check for 3-byte sequence: 0x800 to 0xFFFF
            % Excluding surrogate pairs (0xD800-0xDFFF)
            case
                (CodePoint >= 16#800 andalso CodePoint =< 16#FFFF) andalso
                    not (CodePoint >= 16#D800 andalso CodePoint =< 16#DFFF)
            of
                true ->
                    {Rest, {ok, {some, CodePoint}}};
                false ->
                    {Rest, {error, {invalid_codepoint, CodePoint}}}
            end;
        % 4-byte sequence (11110xxx 10xxxxxx 10xxxxxx 10xxxxxx)
        <<2#11110:5, FirstByte:3, 2#10:2, SecondByte:6, 2#10:2, ThirdByte:6, 2#10:2, FourthByte:6, Rest/bytes>> ->
            CodePoint = (FirstByte bsl 18) + (SecondByte bsl 12) + (ThirdByte bsl 6) + FourthByte,
            % Valid range check for 4-byte sequence: 0x10000 to 0x10FFFF
            case CodePoint >= 16#10000 andalso CodePoint =< 16#10FFFF of
                true ->
                    {Rest, {ok, {some, CodePoint}}};
                false ->
                    {Rest, {error, {invalid_codepoint, CodePoint}}}
            end;
        % Invalid starting byte
        <<FirstByte:8, Rest/bytes>> when (FirstByte band 2#11000000) =:= 2#10000000 ->
            {Rest, {error, {unexpected_continuation_byte, FirstByte}}};
        % Overlong encoding
        <<2#110:3, 0:4, _:1, Rest/bytes>> ->
            {Rest, {error, {overlong_encoding, 1}}};
        <<2#1110:4, 0:4, 2#10:2, 0:5, _:1, Rest/bytes>> ->
            {Rest, {error, {overlong_encoding, 2}}};
        <<2#11110:5, 0:3, 2#10:2, 0:6, 2#10:2, 0:6, Rest/bytes>> ->
            {Rest, {error, {overlong_encoding, 3}}};
        % Incomplete sequence detected
        <<2#11110:5, _:3, 2#10:2, _:6, 2#10:2, _:6, Rest/bytes>> ->
            {Rest, {error, {incomplete_sequence, 4}}};
        <<2#11110:5, _:3, 2#10:2, _:6, Rest/bytes>> ->
            {Rest, {error, {incomplete_sequence, 4}}};
        <<2#11110:5, _:3, Rest/bytes>> ->
            {Rest, {error, {incomplete_sequence, 4}}};
        <<2#1110:4, _:4, 2#10:2, _:6, Rest/bytes>> ->
            {Rest, {error, {incomplete_sequence, 3}}};
        <<2#1110:4, _:4, Rest/bytes>> ->
            {Rest, {error, {incomplete_sequence, 3}}};
        <<2#110:3, _:5, Rest/bytes>> ->
            {Rest, {error, {incomplete_sequence, 2}}};
        <<MalformedUtf8Byte:8, Rest/bytes>> ->
            {Rest, {error, {malformed_utf8_byte, MalformedUtf8Byte}}}
    end;
unicode_next(Rest = []) ->
    {Rest, {ok, none}};
unicode_next([CodePoint | Rest]) when ?is_non_neg_integer(CodePoint) andalso ?is_unicode_codepoint(CodePoint) ->
    {unicode_chardata(Rest), {ok, {some, CodePoint}}};
unicode_next([InvalidCodePoint | Rest]) when ?is_non_neg_integer(InvalidCodePoint) ->
    {unicode_chardata(Rest), {error, {invalid_codepoint, InvalidCodePoint}}};
unicode_next([<<>> | Rest]) ->
    unicode_next(unicode_chardata(Rest));
unicode_next([Bytes | Rest]) when is_binary(Bytes) ->
    case unicode_next(Bytes) of
        {<<>>, Result} ->
            {unicode_chardata(Rest), Result};
        {MoreBytes, Result} ->
            {[MoreBytes | Rest], Result}
    end;
unicode_next([[] | Rest]) ->
    unicode_next(unicode_chardata(Rest));
unicode_next([Chars | Rest]) when is_list(Chars) ->
    case unicode_next(Chars) of
        {[], Result} ->
            {unicode_chardata(Rest), Result};
        {MoreChars, Result} ->
            {[MoreChars | Rest], Result}
    end.

-doc """
Counts Unicode codepoints in a UTF-8 binary or Unicode string.

Invalid binaries or strings raise `badarg` with Unicode error metadata that can
be formatted by `format_error/2`.
""".
-spec unicode_length(UnicodeBinary | UnicodeString) -> UnicodeLength when
    UnicodeBinary :: unicode:unicode_binary(), UnicodeString :: string(), UnicodeLength :: non_neg_integer().
unicode_length(UnicodeBinary) when is_binary(UnicodeBinary) ->
    unicode_binary_length(UnicodeBinary, <<>>, 0);
unicode_length(UnicodeString) when is_list(UnicodeString) ->
    unicode_string_length(UnicodeString, <<>>, 0).

-doc """
Converts Unicode chardata to an Erlang Unicode string.

Malformed or incomplete input raises `badarg`; use `unicode_string_lossy/1` to
replace malformed input with U+FFFD.
""".
-spec unicode_string(CharData) -> UnicodeString when CharData :: unicode:chardata(), UnicodeString :: string().
unicode_string(CharData) when is_binary(CharData) orelse is_list(CharData) ->
    case unicode:characters_to_list(CharData, utf8) of
        UnicodeString when is_list(UnicodeString) ->
            UnicodeString;
        {error, Encoded, Rest} ->
            error_with_info(badarg, [CharData], #{
                1 => {unicode_error, #{encoded => Encoded, length => unicode_length(Encoded), rest => Rest}}
            });
        {incomplete, Encoded, Rest} ->
            error_with_info(badarg, [CharData], #{
                1 => {unicode_incomplete, #{encoded => Encoded, length => unicode_length(Encoded), rest => Rest}}
            })
    end.

-doc """
Converts Unicode chardata to an Erlang Unicode string, replacing malformed input
with U+FFFD.
""".
-spec unicode_string_lossy(CharData) -> UnicodeString when CharData :: lossy_chardata(), UnicodeString :: string().
unicode_string_lossy(CharData) when is_binary(CharData) orelse is_list(CharData) ->
    %% OTP's chardata() omits the out-of-range integers that this reports as errors.
    case unicode:characters_to_list(dynamic_cast(CharData), utf8) of
        UnicodeString when is_list(UnicodeString) ->
            UnicodeString;
        {Reason, Encoded, InvalidCharData} when (Reason =:= error orelse Reason =:= incomplete) ->
            unicode_string_lossy(Encoded, InvalidCharData)
    end.

-compile({inline, [usize_max/0]}).
-doc """
Returns the largest value accepted by `usize()`.

The Erlang port represents `usize()` with the same non-negative range as
`u64()`.
""".
-spec usize_max() -> usize().
usize_max() ->
    16#FFFFFFFFFFFFFFFF.

%%%=============================================================================
%%% Errors API functions
%%%=============================================================================

-compile({inline, [error_with_info/3]}).
-spec error_with_info(dynamic(), dynamic(), dynamic()) -> no_return().
error_with_info(Reason, Args, Cause) ->
    erlang:error(Reason, Args, [{error_info, #{module => ?MODULE, cause => Cause}}]).

-doc """
Formats Unicode error metadata attached by the strict conversion helpers.

The runtime calls this callback when rendering `badarg` errors raised through
this module.
""".
-spec format_error(dynamic(), dynamic()) -> dynamic().
format_error(_Reason, [{_M, _F, _As, Info} | _]) ->
    ErrorInfo = proplists:get_value(error_info, Info, #{}),
    ErrorDescription1 = maps:get(cause, ErrorInfo),
    ErrorDescription2 = maps:map(fun format_error_description/2, ErrorDescription1),
    ErrorDescription2.

-spec format_error_description(dynamic(), dynamic()) -> dynamic().
format_error_description(_Key, {unicode_error, #{encoded := _Encoded, length := Length, rest := Rest}}) ->
    io_lib:format("invalid Unicode chardata at position ~w: ~0tP", [Length, Rest, 5]);
format_error_description(_Key, {unicode_incomplete, #{encoded := _Encoded, length := Length, rest := Rest}}) ->
    io_lib:format("incomplete Unicode chardata at position ~w: ~0tP", [Length, Rest, 5]);
format_error_description(_Key, {unicode_length_error, #{encoded := _Encoded, length := Length, rest := Rest}}) ->
    io_lib:format("invalid length calculation of Unicode chardata at position ~w: ~0tP", [Length, Rest, 5]);
format_error_description(_Key, Value) ->
    Value.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec unicode_binary_length(unicode:unicode_binary(), unicode:unicode_binary(), non_neg_integer()) -> non_neg_integer().
unicode_binary_length(<<C/utf8, Rest/bytes>>, Encoded, Length) ->
    unicode_binary_length(Rest, <<C/utf8, Encoded/bytes>>, Length + 1);
unicode_binary_length(<<>>, _Encoded, Length) ->
    Length;
unicode_binary_length(<<Rest/bytes>>, Encoded, Length) ->
    error_with_info(badarg, [Rest, Encoded, Length], #{
        1 => {unicode_length_error, #{encoded => Encoded, length => Length, rest => Rest}}
    }).

-spec unicode_binary_lossy(Encoded, InvalidCharData) -> Encoded when
    Encoded :: unicode:unicode_binary(), InvalidCharData :: lossy_chardata().
unicode_binary_lossy(Encoded, InvalidCharData) ->
    case unicode_next(InvalidCharData) of
        {<<>>, {ok, none}} ->
            Encoded;
        {[], {ok, none}} ->
            Encoded;
        {_Rest, {ok, {some, _}}} ->
            Tail = unicode_binary_lossy(InvalidCharData),
            <<Encoded/bytes, Tail/bytes>>;
        {Rest, {error, _}} ->
            unicode_binary_lossy(<<Encoded/bytes, ?REPLACEMENT_CHARACTER/utf8>>, Rest)
    end.

-spec unicode_chardata(CharData | CodePoint) -> CharData when CharData :: lossy_chardata(), CodePoint :: char().
unicode_chardata(CharData) when is_binary(CharData) ->
    CharData;
unicode_chardata([<<>> | CharData]) ->
    unicode_chardata(CharData);
unicode_chardata([[] | CharData]) ->
    unicode_chardata(CharData);
unicode_chardata(CharData) when is_list(CharData) ->
    CharData;
unicode_chardata(CodePoint) when ?is_non_neg_integer(CodePoint) ->
    [CodePoint].

-spec unicode_string_length(string(), unicode:unicode_binary(), non_neg_integer()) -> non_neg_integer().
unicode_string_length([C | Rest], Encoded, Length) when ?is_unicode_codepoint(C) ->
    unicode_string_length(Rest, <<C/utf8, Encoded/bytes>>, Length + 1);
unicode_string_length([], _Encoded, Length) ->
    Length;
unicode_string_length(Rest, Encoded, Length) ->
    error_with_info(badarg, [Rest, Encoded, Length], #{
        1 => {unicode_length_error, #{encoded => Encoded, length => Length, rest => Rest}}
    }).

-spec unicode_string_lossy(Encoded, InvalidCharData) -> Encoded when
    Encoded :: string(), InvalidCharData :: lossy_chardata().
unicode_string_lossy(Encoded, InvalidCharData) ->
    case unicode_next(InvalidCharData) of
        {<<>>, {ok, none}} ->
            Encoded;
        {[], {ok, none}} ->
            Encoded;
        {_Rest, {ok, {some, _}}} ->
            Tail = unicode_string_lossy(InvalidCharData),
            Encoded ++ Tail;
        {Rest, {error, _}} ->
            unicode_string_lossy(Encoded ++ [?REPLACEMENT_CHARACTER], Rest)
    end.
