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
-module(markdown_util_normalize_identifier_SUITE).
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
    test_normalize_identifier_collapses_markdown_whitespace/1,
    test_normalize_identifier_properties/1,
    test_identifier_wrapper_contracts/1,
    test_normalize_identifier_preserves_space_in_reference_matching/1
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
            test_normalize_identifier_collapses_markdown_whitespace,
            test_normalize_identifier_properties,
            test_identifier_wrapper_contracts,
            test_normalize_identifier_preserves_space_in_reference_matching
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

-spec test_normalize_identifier_collapses_markdown_whitespace(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_normalize_identifier_collapses_markdown_whitespace(_Config) ->
    ?assertEqual(
        <<"A B"/utf8>>,
        markdown_util_normalize_identifier:normalize_identifier(<<" a\t\r\nb ">>),
        "should collapse internal markdown whitespace to one space"
    ),
    ?assertEqual(
        <<"AB"/utf8>>,
        markdown_util_normalize_identifier:normalize_identifier(<<"ab">>),
        "should keep tight identifiers tight"
    ),
    ok.

-spec test_normalize_identifier_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_normalize_identifier_properties(_Config) ->
    ?assertEqual(
        true,
        proper:quickcheck(
            prop_normalize_identifier_ascii_contracts(),
            [{numtests, 150}, {to_file, user}]
        )
    ),
    ok.

-spec test_identifier_wrapper_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_identifier_wrapper_contracts(_Config) ->
    ?assert(markdown_util_identifier:id_start($$)),
    ?assert(markdown_util_identifier:id_start($_)),
    ?assert(markdown_util_identifier:id_cont(16#200C, false)),
    ?assert(markdown_util_identifier:id_cont(16#200D, false)),
    ?assert(markdown_util_identifier:id_cont($-, true)),
    ?assertNot(markdown_util_identifier:id_cont($-, false)),
    ok.

-spec test_normalize_identifier_preserves_space_in_reference_matching(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_normalize_identifier_preserves_space_in_reference_matching(_Config) ->
    ?assertEqual(
        {ok, <<"<p><a href=\"/spaced\">Foo bar</a>\n<a href=\"/tight\">Foobar</a></p>\n"/utf8>>},
        markdown:to_html(<<"[Foo bar]: /spaced\n[Foobar]: /tight\n\n[Foo bar]\n[Foobar]\n"/utf8>>),
        "should not collapse distinct spaced and tight reference labels"
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec prop_normalize_identifier_ascii_contracts() -> proper:outer_test().
prop_normalize_identifier_ascii_contracts() ->
    ?FORALL(Value, bounded_ascii_identifier(), normalize_identifier_ascii_contracts(Value)).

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
