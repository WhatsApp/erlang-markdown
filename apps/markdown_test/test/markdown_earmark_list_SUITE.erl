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
-module(markdown_earmark_list_SUITE).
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
    test_earmark_list_body_different_list_type_after_item/1,
    test_earmark_list_body_thematic_break_after_item/1,
    test_earmark_list_indent_nested_item_then_url_autolink/1,
    test_earmark_list_nested_item_then_indented_code/1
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
            test_earmark_list_body_different_list_type_after_item,
            test_earmark_list_body_thematic_break_after_item,
            test_earmark_list_indent_nested_item_then_url_autolink,
            test_earmark_list_nested_item_then_indented_code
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

-spec test_earmark_list_body_different_list_type_after_item(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_earmark_list_body_different_list_type_after_item(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/lists/spaced_test.exs
    Markdown = <<"1. Alpha\n\n   Beta\n- Gamma\n"/utf8>>,
    Expected = <<
        "<ol>\n",
        "<li>\n",
        "<p>Alpha</p>\n",
        "<p>Beta</p>\n",
        "</li>\n",
        "</ol>\n",
        "<ul>\n",
        "<li>Gamma</li>\n",
        "</ul>\n"
    >>,
    ?assertEqual(
        {ok, Expected},
        markdown:to_html(Markdown),
        "should end an ordered list before a following unordered list item"
    ),
    ok.

-spec test_earmark_list_body_thematic_break_after_item(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_list_body_thematic_break_after_item(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/lists/spaced_test.exs
    Markdown = <<"1. Alpha\n\n   Beta\n-------\n"/utf8>>,
    Expected = <<
        "<ol>\n",
        "<li>\n",
        "<p>Alpha</p>\n",
        "<p>Beta</p>\n",
        "</li>\n",
        "</ol>\n",
        "<hr />\n"
    >>,
    ?assertEqual(
        {ok, Expected},
        markdown:to_html(Markdown),
        "should end an ordered list before a following thematic break"
    ),
    ok.

-spec test_earmark_list_indent_nested_item_then_url_autolink(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_earmark_list_indent_nested_item_then_url_autolink(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/lists/indent_test.exs
    Markdown = <<
        "* Header\n",
        "\n",
        "  Text1\n",
        "\n",
        "    * Inner\n",
        "\n",
        "  Text2\n",
        "\n",
        "  https://mydomain.org/user_or_team/repo_name/blob/master/%{path}#L%{line}\n"
    >>,
    Expected = <<
        "<ul>\n",
        "<li>\n",
        "<p>Header</p>\n",
        "<p>Text1</p>\n",
        "<ul>\n",
        "<li>Inner</li>\n",
        "</ul>\n",
        "<p>Text2</p>\n",
        "<p><a href=\"https://mydomain.org/user_or_team/repo_name/blob/master/%25%7Bpath%7D#L%25%7Bline%7D\">",
        "https://mydomain.org/user_or_team/repo_name/blob/master/%{path}#L%{line}</a></p>\n",
        "</li>\n",
        "</ul>\n"
    >>,
    ?assertEqual(
        {ok, Expected},
        markdown:to_html_with_options(Markdown, markdown_options:gfm()),
        "should return to the outer list item after a nested list and autolink a following URL"
    ),
    ok.

-spec test_earmark_list_nested_item_then_indented_code(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_list_nested_item_then_indented_code(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/lists/list_and_block_test.exs
    Markdown = <<
        "* List item1\n",
        "\n",
        "  Text1\n",
        "\n",
        "    * List item2\n",
        "\n",
        "  Text\n",
        "\n",
        "      https://mydomain.org/user_or_team/repo_name/blob/master/path\n"
    >>,
    Expected = <<
        "<ul>\n",
        "<li>\n",
        "<p>List item1</p>\n",
        "<p>Text1</p>\n",
        "<ul>\n",
        "<li>List item2</li>\n",
        "</ul>\n",
        "<p>Text</p>\n",
        "<pre><code>https://mydomain.org/user_or_team/repo_name/blob/master/path\n",
        "</code></pre>\n",
        "</li>\n",
        "</ul>\n"
    >>,
    ?assertEqual(
        {ok, Expected},
        markdown:to_html(Markdown),
        "should return to the outer list item before an indented code block"
    ),
    ok.
