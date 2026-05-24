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
-module(markdown_ex_doc_highlight_SUITE).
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
    test_ex_doc_highlight_indented_default_language/1,
    test_ex_doc_highlight_fenced_default_language/1,
    test_ex_doc_highlight_fenced_explicit_language/1,
    test_ex_doc_highlight_preserves_pre_ial_attributes/1
]).

%% Macros
-define(ex_doc_highlight_options,
    markdown_options:default(#{extensions => [markdown_extension_test_ex_doc_highlight]})
).
-define(ex_doc_highlight_ial_options,
    markdown_options:default(#{extensions => [markdown_ial, markdown_extension_test_ex_doc_highlight]})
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
            test_ex_doc_highlight_indented_default_language,
            test_ex_doc_highlight_fenced_default_language,
            test_ex_doc_highlight_fenced_explicit_language,
            test_ex_doc_highlight_preserves_pre_ial_attributes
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

-spec test_ex_doc_highlight_indented_default_language(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_highlight_indented_default_language(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    ?assertEqual(
        {ok, <<
            "<pre><code class=\"makeup elixir\" translate=\"no\">",
            "<span data-language=\"elixir\">mix run --no-halt path/to/file.exs</span>",
            "</code></pre>\n"
        >>},
        markdown:to_html_with_options(<<"    mix run --no-halt path/to/file.exs\n">>, ?ex_doc_highlight_options),
        "should highlight indented code blocks with the default language"
    ).

-spec test_ex_doc_highlight_fenced_default_language(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_highlight_fenced_default_language(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    ?assertEqual(
        {ok, <<
            "<pre><code class=\"makeup shell\" translate=\"no\">",
            "<span data-language=\"shell\">$ hello</span>",
            "</code></pre>\n"
        >>},
        markdown:to_html_with_options(<<"```\n$ hello\n```\n">>, ?ex_doc_highlight_options),
        "should let a highlighter choose a default language from code content"
    ).

-spec test_ex_doc_highlight_fenced_explicit_language(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_highlight_fenced_explicit_language(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    ?assertEqual(
        {ok, <<
            "<pre><code class=\"makeup html\" translate=\"no\">",
            "<span data-language=\"html\">&lt;foo /&gt;</span>",
            "</code></pre>\n"
        >>},
        markdown:to_html_with_options(<<"```html\n<foo />\n```\n">>, ?ex_doc_highlight_options),
        "should pass explicit fenced-code languages to the highlighter"
    ).

-spec test_ex_doc_highlight_preserves_pre_ial_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_highlight_preserves_pre_ial_attributes(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    ?assertEqual(
        {ok, <<
            "<pre class=\"wrap\"><code class=\"makeup elixir\" translate=\"no\">",
            "<span data-language=\"elixir\">mix run --no-halt path/to/file.exs</span>",
            "</code></pre>\n"
        >>},
        markdown:to_html_with_options(
            <<"```\nmix run --no-halt path/to/file.exs\n```\n{:class=\"wrap\"}\n">>,
            ?ex_doc_highlight_ial_options
        ),
        "should preserve IAL attributes on the highlighted pre element"
    ).
