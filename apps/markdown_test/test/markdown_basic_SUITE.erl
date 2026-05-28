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
-module(markdown_basic_SUITE).
-moduledoc """
CT suite for basic markdown generator properties.

This suite exercises the shared generators in `markdown_generators` via the
properties in `markdown_basic_prop`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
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
    prop_document_parses/1,
    prop_paragraph_parses/1,
    prop_heading_parses/1,
    prop_block_quote_parses/1,
    prop_fenced_code_block_parses/1,
    prop_indented_code_block_parses/1,
    prop_unordered_list_parses/1,
    prop_ordered_list_parses/1,
    prop_nested_list_parses/1,
    prop_inline_code_parses/1,
    prop_link_parses/1,
    prop_image_parses/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        prop_document_parses,
        prop_paragraph_parses,
        prop_heading_parses,
        prop_block_quote_parses,
        prop_fenced_code_block_parses,
        prop_indented_code_block_parses,
        prop_unordered_list_parses,
        prop_ordered_list_parses,
        prop_nested_list_parses,
        prop_inline_code_parses,
        prop_link_parses,
        prop_image_parses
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

-spec prop_document_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_document_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_document_parses(),
        [{numtests, 150}]
    ).

-spec prop_paragraph_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_paragraph_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_paragraph_parses(),
        [{numtests, 150}]
    ).

-spec prop_heading_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_heading_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_heading_parses(),
        [{numtests, 150}]
    ).

-spec prop_block_quote_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_block_quote_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_block_quote_parses(),
        [{numtests, 150}]
    ).

-spec prop_fenced_code_block_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_fenced_code_block_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_fenced_code_block_parses(),
        [{numtests, 150}]
    ).

-spec prop_indented_code_block_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_indented_code_block_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_indented_code_block_parses(),
        [{numtests, 150}]
    ).

-spec prop_unordered_list_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_unordered_list_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_unordered_list_parses(),
        [{numtests, 150}]
    ).

-spec prop_ordered_list_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_ordered_list_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_ordered_list_parses(),
        [{numtests, 150}]
    ).

-spec prop_nested_list_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_nested_list_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_nested_list_parses(),
        [{numtests, 150}]
    ).

-spec prop_inline_code_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_inline_code_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_inline_code_parses(),
        [{numtests, 150}]
    ).

-spec prop_link_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_link_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_link_parses(),
        [{numtests, 150}]
    ).

-spec prop_image_parses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_image_parses(_Config) ->
    markdown_proper:quickcheck(
        markdown_basic_prop:prop_image_parses(),
        [{numtests, 150}]
    ).
