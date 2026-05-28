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
    markdown_proper:quickcheck(
        markdown_util_sanitize_uri_prop:prop_sanitize_uri_contracts(),
        [{numtests, 150}]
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
    markdown_proper:quickcheck(
        markdown_util_sanitize_uri_prop:prop_sanitize_uri_protocol_contracts(),
        [{numtests, 150}]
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
