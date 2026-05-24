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
-module(markdown_earmark_math_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("stdlib/include/assert.hrl").

-define(math, markdown_options:new(#{parse => #{constructs => #{math_flow => true, math_text => true}}})).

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
    test_earmark_math_escaped_initial_dollar/1,
    test_earmark_math_inline_ignores_inner_markdown/1,
    test_earmark_math_inline_inside_list/1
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
            test_earmark_math_escaped_initial_dollar,
            test_earmark_math_inline_ignores_inner_markdown,
            test_earmark_math_inline_inside_list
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

-spec test_earmark_math_escaped_initial_dollar(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_math_escaped_initial_dollar(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/math_test.exs
    ?assertEqual(
        {ok, <<"<p>foo $x = 1$</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"foo \\$x = 1$\n"/utf8>>, ?math),
        "should keep math literal when the opening dollar is escaped"
    ),
    ok.

-spec test_earmark_math_inline_ignores_inner_markdown(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_math_inline_ignores_inner_markdown(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/math_test.exs
    ?assertEqual(
        {ok, <<"<p>foo <code class=\"language-math math-inline\">x *y* x</code></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"foo $x *y* x$\n"/utf8>>, ?math),
        "should keep Markdown emphasis markers as math text"
    ),
    ok.

-spec test_earmark_math_inline_inside_list(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_math_inline_inside_list(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/math_test.exs
    ?assertEqual(
        {ok, <<"<ul>\n<li><code class=\"language-math math-inline\">x = 1</code></li>\n</ul>\n"/utf8>>},
        markdown:to_html_with_options(<<"* $x = 1$\n"/utf8>>, ?math),
        "should parse inline math inside a list item"
    ),
    ok.
