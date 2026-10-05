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
-module(markdown_doc_labels_SUITE).
-moduledoc "Regression cases for link labels continued across OTP documentation containers.".
-compile(warn_missing_spec_all).

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("stdlib/include/assert.hrl").

-behaviour(ct_suite).
-export([all/0, groups/0, init_per_suite/1, end_per_suite/1, init_per_group/2, end_per_group/2]).
-export([
    test_link_resource_case_77/1,
    test_link_resource_case_78/1,
    test_link_resource_case_79/1,
    test_link_resource_case_80/1,
    test_link_resource_case_81/1,
    test_link_resource_case_82/1,
    test_link_resource_case_83/1,
    test_link_resource_case_84/1,
    test_link_resource_case_85/1,
    test_link_resource_case_86/1
]).

-spec all() -> markdown_test:all().
all() -> [{group, static}].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            test_link_resource_case_77,
            test_link_resource_case_78,
            test_link_resource_case_79,
            test_link_resource_case_80,
            test_link_resource_case_81,
            test_link_resource_case_82,
            test_link_resource_case_83,
            test_link_resource_case_84,
            test_link_resource_case_85,
            test_link_resource_case_86
        ]}
    ].

-spec init_per_suite(ct_suite:ct_config()) -> markdown_test:init_per_suite().
init_per_suite(Config) -> Config.

-spec end_per_suite(ct_suite:ct_config()) -> markdown_test:end_per_suite().
end_per_suite(_Config) -> ok.

-spec init_per_group(ct_suite:ct_groupname(), ct_suite:ct_config()) -> markdown_test:init_per_group().
init_per_group(_Group, Config) -> Config.

-spec end_per_group(ct_suite:ct_groupname(), ct_suite:ct_config()) -> markdown_test:end_per_group().
end_per_group(_Group, _Config) -> ok.

-spec test_link_resource_case_77(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_77(_Config) ->
    ?assertMatch(
        {ok, <<"<blockquote>\n<p><a href=\"b\"><em>a</em>\n</a></p>\n</blockquote>\n"/utf8>>},
        markdown:to_html(<<"> [_a_\n> ](b)\n"/utf8>>),
        "should support phrasing in a label continued in a block quote"
    ),
    ok.

-spec test_link_resource_case_78(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_78(_Config) ->
    ?assertMatch(
        {ok, <<"<ul>\n<li><a href=\"b\"><em>a</em>\n</a></li>\n</ul>\n"/utf8>>},
        markdown:to_html(<<"- [_a_\n  ](b)\n"/utf8>>),
        "should support phrasing in a label continued in a list item"
    ),
    ok.

-spec test_link_resource_case_79(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_79(_Config) ->
    ?assertMatch(
        {ok, <<"<blockquote>\n<p><a href=\"c\"><em>a\nb</em></a></p>\n</blockquote>\n"/utf8>>},
        markdown:to_html(<<"> [_a\n> b_](c)\n"/utf8>>),
        "should support emphasis across label lines in a block quote"
    ),
    ok.

-spec test_link_resource_case_80(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_80(_Config) ->
    ?assertMatch(
        {ok, <<"<blockquote>\n<p><a href=\"d\"><em>a\nb\nc</em></a></p>\n</blockquote>\n"/utf8>>},
        markdown:to_html(<<"> [*a\n> b\n> c*](d)\n"/utf8>>),
        "should support emphasis across three label lines in a block quote"
    ),
    ok.

-spec test_link_resource_case_81(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_81(_Config) ->
    ?assertMatch(
        {ok,
            <<"<blockquote>\n<blockquote>\n<p><a href=\"c\"><em>a</em>\nb</a></p>\n</blockquote>\n</blockquote>\n"/utf8>>},
        markdown:to_html(<<"> > [_a_\n> > b](c)\n"/utf8>>),
        "should support phrasing in a label continued in nested block quotes"
    ),
    ok.

-spec test_link_resource_case_82(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_82(_Config) ->
    ?assertMatch(
        {ok, <<"<ul>\n<li><a href=\"w\"><img src=\"y\" alt=\"x\" />\nz</a></li>\n</ul>\n"/utf8>>},
        markdown:to_html(<<"- [![x](y)\n  z](w)\n"/utf8>>),
        "should support an image in a label continued in a list item"
    ),
    ok.

-spec test_link_resource_case_83(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_83(_Config) ->
    ?assertMatch(
        {ok, <<"<ul>\n<li><a href=\"c\"><em>a\n\tb</em></a></li>\n</ul>\n"/utf8>>},
        markdown:to_html(<<"- [_a\n\tb_](c)\n"/utf8>>),
        "should keep the rest of a partially consumed tab in a continued label"
    ),
    ok.

-spec test_link_resource_case_84(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_84(_Config) ->
    ?assertMatch(
        {ok, <<"<blockquote>\n<p><a href=\"\">_\n</a></p>\n</blockquote>"/utf8>>},
        markdown:to_html(<<">[_\n>]()"/utf8>>),
        "should support an unmatched marker before a continued label end"
    ),
    ok.

-spec test_link_resource_case_85(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_85(_Config) ->
    ?assertMatch(
        {ok, <<"<blockquote>\n<p><a href=\"c\"><em>a\nb</em></a></p>\n</blockquote>\n"/utf8>>},
        markdown:to_html(<<"> [_a\nb_](c)\n"/utf8>>),
        "should support emphasis across a lazy label line in a block quote"
    ),
    ok.

-spec test_link_resource_case_86(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_link_resource_case_86(_Config) ->
    Options = markdown_parse_options:new([{extensions, [markdown_ial]}], #{extend => gfm}),
    ?assertMatch(
        {ok, #markdown_mdast_node{}},
        markdown:to_mdast(<<"- [_\n  ]()"/utf8>>, Options),
        "should compile a label continued in a list item to mdast"
    ),
    ?assertMatch(
        {ok, #markdown_mdast_node{}},
        markdown:to_mdast(<<"> [_a_\n> ](b)\n"/utf8>>, Options),
        "should compile a label continued in a block quote to mdast"
    ),
    ok.
