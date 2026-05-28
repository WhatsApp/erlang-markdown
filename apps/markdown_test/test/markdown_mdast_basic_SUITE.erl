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
-module(markdown_mdast_basic_SUITE).
-moduledoc """
CT suite for basic MDAST generator properties.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-28"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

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

%% Test cases
-export([
    prop_text_leaf_to_string/1,
    prop_inline_code_leaf_to_string/1,
    prop_code_leaf_to_string/1,
    prop_container_children_roundtrip/1,
    prop_container_to_string_matches_children/1,
    prop_normalize_is_idempotent/1,
    prop_equivalent_to_normalized/1,
    prop_parsed_document_normalizes_positions/1,
    prop_generated_root_serializes_and_parses/1,
    prop_stateful_generated_root_serializes_and_parses/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        prop_text_leaf_to_string,
        prop_inline_code_leaf_to_string,
        prop_code_leaf_to_string,
        prop_container_children_roundtrip,
        prop_container_to_string_matches_children,
        prop_normalize_is_idempotent,
        prop_equivalent_to_normalized,
        prop_parsed_document_normalizes_positions,
        prop_generated_root_serializes_and_parses,
        prop_stateful_generated_root_serializes_and_parses
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [].

-spec init_per_suite(Config) -> markdown_test:init_per_suite() when
    Config :: ct_suite:ct_config().
init_per_suite(Config) ->
    Config.

-spec end_per_suite(Config) -> markdown_test:end_per_suite() when
    Config :: ct_suite:ct_config().
end_per_suite(_Config) ->
    ok.

-spec init_per_group(Group, Config) -> markdown_test:init_per_group() when
    Group :: atom(),
    Config :: ct_suite:ct_config().
init_per_group(_Group, Config) ->
    Config.

-spec end_per_group(Group, Config) -> markdown_test:end_per_group() when
    Group :: atom(),
    Config :: ct_suite:ct_config().
end_per_group(_Group, _Config) ->
    ok.

%%%=============================================================================
%%% Test cases
%%%=============================================================================

-spec prop_text_leaf_to_string(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_text_leaf_to_string(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_text_leaf_to_string(),
        [{numtests, 150}]
    ).

-spec prop_inline_code_leaf_to_string(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_inline_code_leaf_to_string(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_inline_code_leaf_to_string(),
        [{numtests, 150}]
    ).

-spec prop_code_leaf_to_string(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_code_leaf_to_string(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_code_leaf_to_string(),
        [{numtests, 150}]
    ).

-spec prop_container_children_roundtrip(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_container_children_roundtrip(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_container_children_roundtrip(),
        [{numtests, 150}]
    ).

-spec prop_container_to_string_matches_children(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_container_to_string_matches_children(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_container_to_string_matches_children(),
        [{numtests, 150}]
    ).

-spec prop_normalize_is_idempotent(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_normalize_is_idempotent(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_normalize_is_idempotent(),
        [{numtests, 150}]
    ).

-spec prop_equivalent_to_normalized(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_equivalent_to_normalized(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_equivalent_to_normalized(),
        [{numtests, 150}]
    ).

-spec prop_parsed_document_normalizes_positions(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_parsed_document_normalizes_positions(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_parsed_document_normalizes_positions(),
        [{numtests, 150}]
    ).

-spec prop_generated_root_serializes_and_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_generated_root_serializes_and_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_generated_root_serializes_and_parses(),
        [{numtests, 150}]
    ).

-spec prop_stateful_generated_root_serializes_and_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_stateful_generated_root_serializes_and_parses(Config) ->
    markdown_proper:quickcheck(
        markdown_mdast_basic_prop:prop_stateful_generated_root_serializes_and_parses(Config),
        [{numtests, 50}]
    ).
