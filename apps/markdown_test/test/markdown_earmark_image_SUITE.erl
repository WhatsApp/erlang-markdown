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
-module(markdown_earmark_image_SUITE).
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
    test_earmark_image_escaped_label_punctuation/1,
    test_earmark_image_label_nested_brackets/1,
    test_earmark_image_title_with_parentheses/1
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
            test_earmark_image_escaped_label_punctuation,
            test_earmark_image_label_nested_brackets,
            test_earmark_image_title_with_parentheses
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

-spec test_earmark_image_escaped_label_punctuation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_image_escaped_label_punctuation(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertEqual(
        {ok, <<"<p><img src=\"outer\" alt=\"[text](inner)\" /></p>"/utf8>>},
        markdown:to_html(<<"![\\[text\\](inner)](outer)"/utf8>>),
        "should keep escaped link punctuation as image alt text"
    ),
    ok.

-spec test_earmark_image_label_nested_brackets(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_image_label_nested_brackets(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertEqual(
        {ok, <<"<p><img src=\"/url\" alt=\"foo[([])]\" title=\"title\" /></p>\n"/utf8>>},
        markdown:to_html(<<"![foo[([])]](/url 'title')\n"/utf8>>),
        "should support nested brackets and parentheses in image alt text"
    ),
    ok.

-spec test_earmark_image_title_with_parentheses(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_image_title_with_parentheses(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertEqual(
        {ok, <<"<p><img src=\"/url\" alt=\"foo\" title=\"ti() tle\" /></p>\n"/utf8>>},
        markdown:to_html(<<"![foo](/url \"ti() tle\")\n"/utf8>>),
        "should support parentheses inside image titles"
    ),
    ok.
