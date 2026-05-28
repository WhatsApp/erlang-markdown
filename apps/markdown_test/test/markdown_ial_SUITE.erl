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
-module(markdown_ial_SUITE).
-moduledoc """
CT suite for generated inline attribute list properties.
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
    prop_block_ial_attaches_mdast_attributes/1,
    prop_block_ial_renders_html_attributes/1,
    prop_collapsed_reference_image_ial_attaches_mdast_attributes/1,
    prop_collapsed_reference_image_ial_renders_html_attributes/1,
    prop_full_reference_image_ial_attaches_mdast_attributes/1,
    prop_full_reference_image_ial_renders_html_attributes/1,
    prop_reference_image_ial_attaches_mdast_attributes/1,
    prop_reference_image_ial_renders_html_attributes/1,
    prop_span_ial_attaches_mdast_attributes/1,
    prop_span_ial_renders_html_attributes/1,
    prop_spaced_span_ial_attaches_mdast_attributes/1,
    prop_spaced_span_ial_renders_html_attributes/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        prop_block_ial_renders_html_attributes,
        prop_block_ial_attaches_mdast_attributes,
        prop_span_ial_renders_html_attributes,
        prop_span_ial_attaches_mdast_attributes,
        prop_spaced_span_ial_renders_html_attributes,
        prop_spaced_span_ial_attaches_mdast_attributes,
        prop_reference_image_ial_renders_html_attributes,
        prop_reference_image_ial_attaches_mdast_attributes,
        prop_full_reference_image_ial_renders_html_attributes,
        prop_full_reference_image_ial_attaches_mdast_attributes,
        prop_collapsed_reference_image_ial_renders_html_attributes,
        prop_collapsed_reference_image_ial_attaches_mdast_attributes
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

-spec prop_block_ial_renders_html_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_block_ial_renders_html_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_block_ial_renders_html_attributes(),
        [{numtests, 150}]
    ).

-spec prop_block_ial_attaches_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_block_ial_attaches_mdast_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_block_ial_attaches_mdast_attributes(),
        [{numtests, 150}]
    ).

-spec prop_span_ial_renders_html_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_span_ial_renders_html_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_span_ial_renders_html_attributes(),
        [{numtests, 150}]
    ).

-spec prop_span_ial_attaches_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_span_ial_attaches_mdast_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_span_ial_attaches_mdast_attributes(),
        [{numtests, 150}]
    ).

-spec prop_spaced_span_ial_renders_html_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_spaced_span_ial_renders_html_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_spaced_span_ial_renders_html_attributes(),
        [{numtests, 150}]
    ).

-spec prop_spaced_span_ial_attaches_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_spaced_span_ial_attaches_mdast_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_spaced_span_ial_attaches_mdast_attributes(),
        [{numtests, 150}]
    ).

-spec prop_reference_image_ial_renders_html_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_reference_image_ial_renders_html_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_reference_image_ial_renders_html_attributes(),
        [{numtests, 150}]
    ).

-spec prop_reference_image_ial_attaches_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_reference_image_ial_attaches_mdast_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_reference_image_ial_attaches_mdast_attributes(),
        [{numtests, 150}]
    ).

-spec prop_full_reference_image_ial_renders_html_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_full_reference_image_ial_renders_html_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_full_reference_image_ial_renders_html_attributes(),
        [{numtests, 150}]
    ).

-spec prop_full_reference_image_ial_attaches_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_full_reference_image_ial_attaches_mdast_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_full_reference_image_ial_attaches_mdast_attributes(),
        [{numtests, 150}]
    ).

-spec prop_collapsed_reference_image_ial_renders_html_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_collapsed_reference_image_ial_renders_html_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_collapsed_reference_image_ial_renders_html_attributes(),
        [{numtests, 150}]
    ).

-spec prop_collapsed_reference_image_ial_attaches_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_collapsed_reference_image_ial_attaches_mdast_attributes(_Config) ->
    markdown_proper:quickcheck(
        markdown_ial_prop:prop_collapsed_reference_image_ial_attaches_mdast_attributes(),
        [{numtests, 150}]
    ).
