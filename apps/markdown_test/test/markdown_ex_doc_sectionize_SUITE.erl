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
-module(markdown_ex_doc_sectionize_SUITE).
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
    test_ex_doc_sectionize_groups_h2_h3_sections/1
]).

%% Macros
-define(ex_doc_sectionize_options,
    markdown_options:default(#{extensions => [markdown_ial, markdown_extension_test_ex_doc_sectionize]})
).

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
            test_ex_doc_sectionize_groups_h2_h3_sections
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

-spec test_ex_doc_sectionize_groups_h2_h3_sections(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_sectionize_groups_h2_h3_sections(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/doc_ast.ex
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    Markdown = <<
        "# H1\n\n",
        "intro\n\n",
        "## H2-1{: .example}\n\n",
        "p1\n\n",
        "### H3-1\n\n",
        "p2\n\n",
        "### H3-2\n\n",
        "p3\n\n",
        "## H2-2\n\n",
        "p4\n\n",
        "### H3-3{: .last}\n\n",
        "p5\n"
    >>,
    ?assertEqual(
        {ok, <<
            "<h1>H1</h1>\n",
            "<p>intro</p>\n",
            "<section class=\"h2 example\"><h2 class=\"example\">H2-1</h2>\n",
            "<p>p1</p>\n",
            "<section class=\"h3\"><h3>H3-1</h3>\n",
            "<p>p2</p>\n",
            "</section>\n",
            "<section class=\"h3\"><h3>H3-2</h3>\n",
            "<p>p3</p>\n",
            "</section>\n",
            "</section>\n",
            "<section class=\"h2\"><h2>H2-2</h2>\n",
            "<p>p4</p>\n",
            "<section class=\"h3 last\"><h3 class=\"last\">H3-3</h3>\n",
            "<p>p5</p>\n",
            "</section>\n",
            "</section>\n"
        >>},
        markdown:to_html_with_options(Markdown, ?ex_doc_sectionize_options),
        "should group h2 and h3 content into nested sections"
    ).
