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
-module(markdown_util_sanitize_uri_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("stdlib/include/assert.hrl").
-include_lib("proper/include/proper.hrl").

-behaviour(ct_suite).

%% ct_suite callbacks
-export([
    all/0,
    groups/0,
    init_per_suite/1,
    end_per_suite/1,
    init_per_group/2,
    end_per_group/2
]).

%% Test Cases
-export([
    test_sanitize_uri_properties/1,
    test_sanitize_uri_edge_case_contracts/1,
    test_sanitize_uri_protocol_properties/1,
    test_sanitize_uri_protocol_edge_case_contracts/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        {group, static}
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            test_sanitize_uri_properties,
            test_sanitize_uri_edge_case_contracts,
            test_sanitize_uri_protocol_properties,
            test_sanitize_uri_protocol_edge_case_contracts
        ]}
    ].

-spec init_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:init_per_suite().
init_per_suite(Config) ->
    Config.

-spec end_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:end_per_suite().
end_per_suite(_Config) ->
    ok.

-spec init_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:init_per_group().
init_per_group(_Group, Config) ->
    Config.

-spec end_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:end_per_group().
end_per_group(_Group, _Config) ->
    ok.

%%%=============================================================================
%%% Test Cases
%%%=============================================================================

-spec test_sanitize_uri_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_sanitize_uri_properties(_Config) ->
    ?assertEqual(
        true,
        proper:quickcheck(
            prop_sanitize_uri_contracts(),
            [{numtests, 150}, {to_file, user}]
        )
    ),
    ok.

-spec test_sanitize_uri_edge_case_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_sanitize_uri_edge_case_contracts(_Config) ->
    ?assertEqual(<<>>, markdown_util_sanitize_uri:sanitize(<<>>)),
    ?assertEqual(<<"%25">>, markdown_util_sanitize_uri:sanitize(<<"%">>)),
    ?assertEqual(<<"%25a">>, markdown_util_sanitize_uri:sanitize(<<"%a">>)),
    ?assertEqual(<<"%25%20">>, markdown_util_sanitize_uri:sanitize(<<"%%20">>)),
    ?assertEqual(<<"%20">>, markdown_util_sanitize_uri:sanitize(<<"%20">>)),
    ?assertEqual(<<"%2f">>, markdown_util_sanitize_uri:sanitize(<<"%2f">>)),
    ?assertEqual(
        <<"https://a%F0%9F%A4%94b.c/%20/%25">>,
        markdown_util_sanitize_uri:sanitize(<<"https://a", 16#1F914/utf8, "b.c/%20/%">>)
    ),
    ?assertEqual(<<"a&amp;b">>, markdown_util_sanitize_uri:sanitize(<<"a&b">>)),
    ?assertEqual(
        <<"%00%01%20%22%3C%3E%5C%5E%60%7B%7C%7D%7F">>,
        markdown_util_sanitize_uri:sanitize(<<0, 1, " \"<>\\^`{|}", 16#7F>>)
    ),
    ok.

-spec test_sanitize_uri_protocol_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_sanitize_uri_protocol_properties(_Config) ->
    ?assertEqual(
        true,
        proper:quickcheck(
            prop_sanitize_uri_protocol_contracts(),
            [{numtests, 150}, {to_file, user}]
        )
    ),
    ok.

-spec test_sanitize_uri_protocol_edge_case_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_sanitize_uri_protocol_edge_case_contracts(_Config) ->
    Protocols = [<<"http">>, <<"https">>, <<"mailto">>],
    ProtocolSet = markdown_util_sanitize_uri:protocols(Protocols),

    ?assertEqual(ProtocolSet, markdown_util_sanitize_uri:protocols(ProtocolSet)),
    ?assertEqual(
        <<"HTTP://example.com/a%20b">>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"HTTP://example.com/a b">>, Protocols)
    ),
    ?assertEqual(
        <<"https://example.com">>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"https://example.com">>, ProtocolSet)
    ),
    ?assertEqual(
        <<"mailto:team@example.com">>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"mailto:team@example.com">>, Protocols)
    ),
    ?assertEqual(
        <<>>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"javascript:alert(1)">>, Protocols)
    ),
    ?assertEqual(
        <<>>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"JaVaScRiPt:alert(1)">>, Protocols)
    ),
    ?assertEqual(
        <<>>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"relative:path">>, Protocols)
    ),
    ?assertEqual(
        <<"?q=javascript:alert(1)">>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"?q=javascript:alert(1)">>, Protocols)
    ),
    ?assertEqual(
        <<"#javascript:alert(1)">>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"#javascript:alert(1)">>, Protocols)
    ),
    ?assertEqual(
        <<"/javascript:alert(1)">>,
        markdown_util_sanitize_uri:sanitize_with_protocols(<<"/javascript:alert(1)">>, Protocols)
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec prop_sanitize_uri_contracts() -> proper:outer_test().
prop_sanitize_uri_contracts() ->
    ?FORALL(Value, bounded_uri_binary(), sanitize_uri_contracts(Value)).

-spec prop_sanitize_uri_protocol_contracts() -> proper:outer_test().
prop_sanitize_uri_protocol_contracts() ->
    ?FORALL(Value, bounded_protocol_uri(), sanitize_uri_protocol_contracts(Value)).

-spec bounded_uri_binary() -> proper_types:type().
bounded_uri_binary() ->
    ?LET(Chars, resize(32, list(uri_char())), uri_binary(Chars)).

-spec bounded_protocol_uri() -> proper_types:type().
bounded_protocol_uri() ->
    ?LET({Kind, Tail}, {protocol_case_kind(), bounded_protocol_tail()}, protocol_uri(Kind, Tail)).

-spec uri_char() -> proper_types:type().
uri_char() ->
    frequency([
        {16, safe_uri_char()},
        {6, unsafe_uri_char()},
        {3, percent_triplet_char()},
        {2, utf8_uri_char()}
    ]).

-spec safe_uri_char() -> proper_types:type().
safe_uri_char() ->
    frequency([
        {8, range($a, $z)},
        {8, range($A, $Z)},
        {6, range($0, $9)},
        {4, elements([$!, $#, $$, $&, $', $(, $), $*, $+, $,, $-, $., $/, $:, $;, $=, $?, $@, $_, $~])}
    ]).

-spec unsafe_uri_char() -> proper_types:type().
unsafe_uri_char() ->
    frequency([
        {4, range(0, 32)},
        {4, elements([$", $%, $<, $>, $\\, $^, $`, ${, $|, $}, 16#7F])}
    ]).

-spec percent_triplet_char() -> proper_types:type().
percent_triplet_char() ->
    elements([$%, $2, $0, $f, $A, $z]).

-spec utf8_uri_char() -> proper_types:type().
utf8_uri_char() ->
    elements([16#A9, 16#E9, 16#20AC, 16#1F914]).

-spec protocol_case_kind() -> proper_types:type().
protocol_case_kind() ->
    elements([allowed, disallowed, relative_query, relative_hash, relative_slash, no_colon]).

-spec bounded_protocol_tail() -> proper_types:type().
bounded_protocol_tail() ->
    ?LET(Chars, resize(16, list(protocol_tail_char())), uri_binary(Chars)).

-spec protocol_tail_char() -> proper_types:type().
protocol_tail_char() ->
    frequency([
        {12, safe_uri_char()},
        {2, elements([$\s, $%, $&])},
        {1, utf8_uri_char()}
    ]).

-spec uri_binary(Value) -> binary() when Value :: term().
uri_binary(Value) ->
    uri_binary(Value, <<>>).

-spec uri_binary(Value, Acc) -> binary() when Value :: term(), Acc :: binary().
uri_binary([], Acc) ->
    Acc;
uri_binary([Char | Rest], Acc) when is_integer(Char) andalso Char >= 0 andalso Char =< 16#10FFFF ->
    uri_binary(Rest, <<Acc/bytes, Char/utf8>>);
uri_binary([_Char | Rest], Acc) ->
    uri_binary(Rest, Acc);
uri_binary(_Value, _Acc) ->
    <<>>.

-spec protocol_uri(Kind, Tail) -> {term(), binary()} when Kind :: term(), Tail :: term().
protocol_uri(Kind, Tail) when is_binary(Tail) ->
    {Kind, Tail};
protocol_uri(Kind, _Tail) ->
    {Kind, <<>>}.

-spec sanitize_uri_contracts(Value) -> boolean() when Value :: term().
sanitize_uri_contracts(Value) when is_binary(Value) ->
    markdown_util_sanitize_uri:sanitize(Value) =:= reference_sanitize(Value);
sanitize_uri_contracts(_Value) ->
    false.

-spec sanitize_uri_protocol_contracts(Value) -> boolean() when Value :: term().
sanitize_uri_protocol_contracts({Kind, Tail}) when is_binary(Tail) ->
    Value = protocol_value(Kind, Tail),
    Expected = reference_sanitize_with_protocols(Value),
    Protocols = [<<"http">>, <<"https">>],
    ProtocolSet = markdown_util_sanitize_uri:protocols(Protocols),
    markdown_util_sanitize_uri:sanitize_with_protocols(Value, Protocols) =:= Expected andalso
        markdown_util_sanitize_uri:sanitize_with_protocols(Value, ProtocolSet) =:= Expected;
sanitize_uri_protocol_contracts(_Value) ->
    false.

-spec protocol_value(Kind, Tail) -> binary() when Kind :: term(), Tail :: binary().
protocol_value(allowed, Tail) ->
    <<"HTTP://", Tail/bytes>>;
protocol_value(disallowed, Tail) ->
    <<"javascript:", Tail/bytes>>;
protocol_value(relative_query, Tail) ->
    <<"?q=", Tail/bytes, ":tail">>;
protocol_value(relative_hash, Tail) ->
    <<"#", Tail/bytes, ":tail">>;
protocol_value(relative_slash, Tail) ->
    <<"/", Tail/bytes, ":tail">>;
protocol_value(no_colon, Tail) ->
    <<"path/", Tail/bytes>>;
protocol_value(_Kind, Tail) ->
    Tail.

-spec reference_sanitize_with_protocols(Value) -> binary() when Value :: binary().
reference_sanitize_with_protocols(Value) ->
    Sanitized = reference_sanitize(Value),
    case reference_protocol(Sanitized) of
        none ->
            Sanitized;
        {some, <<"http">>} ->
            Sanitized;
        {some, <<"https">>} ->
            Sanitized;
        {some, _Protocol} ->
            <<>>
    end.

-spec reference_protocol(Value) -> none | {some, binary()} when Value :: binary().
reference_protocol(Value) ->
    End = reference_first_marker(Value),
    Colon = binary:match(Value, <<":">>),
    case {End, Colon} of
        {nomatch, nomatch} ->
            none;
        {{EndStart, _EndLength}, {ColonStart, _ColonLength}} when ColonStart > EndStart ->
            none;
        {_End, {ColonStart, _ColonLength}} ->
            {some, markdown_types:unicode_binary(string:casefold(binary:part(Value, 0, ColonStart)))};
        {_End, nomatch} ->
            none
    end.

-spec reference_first_marker(Value) -> nomatch | {non_neg_integer(), non_neg_integer()} when Value :: binary().
reference_first_marker(Value) ->
    binary:match(Value, [<<"?">>, <<"#">>, <<"/">>]).

-spec reference_sanitize(Value) -> binary() when Value :: binary().
reference_sanitize(Value) ->
    reference_encode(reference_normalize(Value), true).

-spec reference_normalize(Value) -> binary() when Value :: binary().
reference_normalize(Value) ->
    reference_normalize(Value, <<>>).

-spec reference_normalize(Value, Acc) -> binary() when Value :: binary(), Acc :: binary().
reference_normalize(<<$%, B:8, C:8, Rest/bytes>>, Acc) when
    ((B >= $0 andalso B =< $9) orelse (B >= $A andalso B =< $Z) orelse (B >= $a andalso B =< $z)) andalso
        ((C >= $0 andalso C =< $9) orelse (C >= $A andalso C =< $Z) orelse (C >= $a andalso C =< $z))
->
    reference_normalize(Rest, <<Acc/bytes, $%, B:8, C:8>>);
reference_normalize(<<C/utf8, Rest/bytes>>, Acc) ->
    case reference_safe_uri_char(C) of
        true ->
            reference_normalize(Rest, <<Acc/bytes, C/utf8>>);
        false ->
            reference_normalize(Rest, <<Acc/bytes, (reference_percent_encode(<<C/utf8>>))/bytes>>)
    end;
reference_normalize(<<>>, Acc) ->
    Acc.

-spec reference_safe_uri_char(Char) -> boolean() when Char :: non_neg_integer().
reference_safe_uri_char($!) ->
    true;
reference_safe_uri_char($#) ->
    true;
reference_safe_uri_char($$) ->
    true;
reference_safe_uri_char(Char) when Char >= $& andalso Char =< $; ->
    true;
reference_safe_uri_char($=) ->
    true;
reference_safe_uri_char(Char) when Char >= $? andalso Char =< $Z ->
    true;
reference_safe_uri_char($_) ->
    true;
reference_safe_uri_char(Char) when Char >= $a andalso Char =< $z ->
    true;
reference_safe_uri_char($~) ->
    true;
reference_safe_uri_char(_Char) ->
    false.

-spec reference_percent_encode(Bytes) -> binary() when Bytes :: binary().
reference_percent_encode(Bytes) ->
    <<<<"%", (binary:encode_hex(<<Byte:8>>, uppercase))/bytes>> || <<Byte:8>> <= Bytes>>.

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
