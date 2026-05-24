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
-module(markdown_earmark_code_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_util.hrl").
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
    test_earmark_fenced_code_indented_fence_literal/1,
    test_earmark_fenced_code_indented_fence_mdast/1,
    test_earmark_fenced_code_in_nested_list/1,
    test_earmark_fenced_code_two_level_list/1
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
            test_earmark_fenced_code_indented_fence_literal,
            test_earmark_fenced_code_indented_fence_mdast,
            test_earmark_fenced_code_in_nested_list,
            test_earmark_fenced_code_two_level_list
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

-spec test_earmark_fenced_code_indented_fence_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_fenced_code_indented_fence_literal(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/fenced_code_blocks_test.exs
    ?assertMatch(
        {ok, <<"<pre><code>    ```\n</code></pre>\n"/utf8>>},
        markdown:to_html(<<"```\n    ```\n```\n"/utf8>>),
        "should keep an indented fence-looking line as fenced code content"
    ),
    ok.

-spec test_earmark_fenced_code_indented_fence_mdast(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_fenced_code_indented_fence_mdast(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/fenced_code_blocks_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:code(#markdown_mdast_code{
                        lang = none,
                        meta = none,
                        value = <<"    ```">>,
                        position = {some, markdown_unist_position:new(1, 1, 0, 3, 4, 15)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 4, 1, 16)}
            })},
        markdown:to_mdast(<<"```\n    ```\n```\n"/utf8>>, markdown_parse_options:default()),
        "should keep an indented fence-looking line in fenced code mdast"
    ),
    ok.

-spec test_earmark_fenced_code_in_nested_list(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_fenced_code_in_nested_list(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/fenced_code_blocks_test.exs
    Expected = <<
        "<ul>\n",
        "<li>a\n",
        "<ul>\n",
        "<li>\n",
        "<pre><code>b\n\n\n</code></pre>\n",
        "c</li>\n",
        "</ul>\n",
        "</li>\n",
        "<li>d</li>\n",
        "</ul>\n"
    >>,
    ?assertMatch(
        {ok, Expected},
        markdown:to_html(<<"- a\n  - ```\n    b\n\n\n    ```\n    c\n- d\n"/utf8>>),
        "should keep following text in a nested list item after fenced code"
    ),
    ok.

-spec test_earmark_fenced_code_two_level_list(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_fenced_code_two_level_list(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/lists/list_and_fenced_code_test.exs
    Expected = <<
        "<pre><code class=\"language-elixir\">  before\n</code></pre>\n",
        "<ul>\n",
        "<li>\n",
        "<p>Header 1</p>\n",
        "<pre><code class=\"language-erlang\">   inner\n</code></pre>\n",
        "<ul>\n",
        "<li>\n",
        "<p>Inner List</p>\n",
        "<pre><code>  innerer\n</code></pre>\n",
        "</li>\n",
        "</ul>\n",
        "</li>\n",
        "</ul>\n"
    >>,
    Markdown = <<
        "```elixir\n",
        "  before\n",
        "```\n",
        "- Header 1\n",
        "  ```erlang\n",
        "     inner\n",
        "  ```\n",
        "\n",
        "  - Inner List\n",
        "\n",
        "    ```\n",
        "      innerer\n",
        "    ```\n"
    >>,
    ?assertMatch(
        {ok, Expected},
        markdown:to_html(Markdown),
        "should parse nested fenced code inside a two-level list"
    ),
    ok.
