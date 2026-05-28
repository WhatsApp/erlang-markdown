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
CT entry points for `markdown_util_normalize_identifier`.

Properties and their generators live in
`markdown_util_normalize_identifier_prop`; this suite holds the CT wrapper plus
fixed assertion cases for identifier normalization behavior.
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
    markdown_proper:quickcheck(
        markdown_util_normalize_identifier_prop:prop_normalize_identifier_ascii_contracts(),
        [{numtests, 150}]
    ).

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
