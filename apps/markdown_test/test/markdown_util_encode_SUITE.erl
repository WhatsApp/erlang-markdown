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
-module(markdown_util_encode_SUITE).
-moduledoc """
CT entry points for `markdown_util_encode`.

Properties and their generators live in
`markdown_util_encode_prop`; this suite holds the CT wrapper plus
edge-case assertions for inputs that bypass the property generator.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-27"}.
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
    test_encode_ascii_properties/1,
    test_encode_edge_case_contracts/1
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
            test_encode_ascii_properties,
            test_encode_edge_case_contracts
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

-spec test_encode_ascii_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_encode_ascii_properties(_Config) ->
    markdown_proper:quickcheck(markdown_util_encode_prop:prop_encode_ascii_contracts(), [{numtests, 150}]).

-spec test_encode_edge_case_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_encode_edge_case_contracts(_Config) ->
    Replacement = <<16#FFFD/utf8>>,
    AllDangerous = <<0, 16#26, 16#22, 16#3C, 16#3E>>,
    Safe = <<"AZaz09 -_./:;=?'[]{}()!,`~">>,
    AlreadyEscaped = <<"&amp;">>,
    MixedUtf8 = <<"caf", 16#C3, 16#A9, " & tea">>,

    ?assertEqual(<<>>, markdown_util_encode:encode(<<>>, false)),
    ?assertEqual(<<>>, markdown_util_encode:encode(<<>>, true)),
    ?assertEqual(<<Replacement/bytes, 16#26, 16#22, 16#3C, 16#3E>>, markdown_util_encode:encode(AllDangerous, false)),
    ?assertEqual(<<Replacement/bytes, "&amp;&quot;&lt;&gt;">>, markdown_util_encode:encode(AllDangerous, true)),
    ?assertEqual(Safe, markdown_util_encode:encode(Safe, false)),
    ?assertEqual(Safe, markdown_util_encode:encode(Safe, true)),
    ?assertEqual(AlreadyEscaped, markdown_util_encode:encode(AlreadyEscaped, false)),
    ?assertEqual(<<"&amp;amp;">>, markdown_util_encode:encode(AlreadyEscaped, true)),
    ?assertEqual(MixedUtf8, markdown_util_encode:encode(MixedUtf8, false)),
    ?assertEqual(<<"caf", 16#C3, 16#A9, " &amp; tea">>, markdown_util_encode:encode(MixedUtf8, true)),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------
