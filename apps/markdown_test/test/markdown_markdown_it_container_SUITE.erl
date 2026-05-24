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
-module(markdown_markdown_it_container_SUITE).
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
    test_markdown_it_container_default_literal/1,
    test_markdown_it_container_simple/1,
    test_markdown_it_container_block_content/1,
    test_markdown_it_container_invalid_name/1
]).

%% Macros
-define(container_options, markdown_options:default(#{extensions => [markdown_extension_test_container]})).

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
            test_markdown_it_container_default_literal,
            test_markdown_it_container_simple,
            test_markdown_it_container_block_content,
            test_markdown_it_container_invalid_name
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

-spec test_markdown_it_container_default_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_container_default_literal(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-container/blob/master/test/fixtures/default.txt
    Markdown = <<"::: name\n*content*\n:::\n">>,
    ?assertEqual(
        {ok, <<"<p>::: name\n<em>content</em>\n:::</p>\n">>},
        markdown:to_html(Markdown),
        "should keep markdown-it container syntax literal without the extension"
    ).

-spec test_markdown_it_container_simple(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_container_simple(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-container/blob/master/test/fixtures/default.txt
    Markdown = <<"::: name\n*content*\n:::\n">>,
    Html =
        <<
            "<div class=\"name\">\n"
            "<p><em>content</em></p>\n"
            "</div>\n"
        >>,
    ?assertEqual(
        {ok, Html},
        markdown:to_html_with_options(Markdown, ?container_options),
        "should render a markdown-it container through an extension"
    ).

-spec test_markdown_it_container_block_content(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_container_block_content(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-container/blob/master/test/fixtures/default.txt
    Markdown =
        <<
            "::: name\n"
            "### heading\n"
            "\n"
            "-----------\n"
            ":::\n"
        >>,
    Html =
        <<
            "<div class=\"name\">\n"
            "<h3>heading</h3>\n"
            "<hr />\n"
            "</div>\n"
        >>,
    ?assertEqual(
        {ok, Html},
        markdown:to_html_with_options(Markdown, ?container_options),
        "should render markdown-it container contents as block markdown"
    ).

-spec test_markdown_it_container_invalid_name(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_container_invalid_name(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-container/blob/master/test/fixtures/default.txt
    Markdown = <<"::: namename\nxxx\n:::\n">>,
    ?assertEqual(
        {ok, <<"<p>::: namename\nxxx\n:::</p>\n">>},
        markdown:to_html_with_options(Markdown, ?container_options),
        "should leave invalid markdown-it container names literal"
    ).
