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
-module(markdown_ex_doc_livebook_SUITE).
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
    test_ex_doc_livebook_malformed_marker_does_not_rewrite_code/1,
    test_ex_doc_livebook_marker_adds_output_class/1,
    test_ex_doc_livebook_marker_appends_output_class/1,
    test_ex_doc_livebook_non_adjacent_marker_does_not_rewrite_code/1,
    test_ex_doc_livebook_normal_code_block_stays_unchanged/1
]).

%% Macros
-define(ex_doc_livebook_options,
    markdown_options:default(#{
        compile => #{allow_dangerous_html => true},
        extensions => [markdown_extension_test_ex_doc_livebook]
    })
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
            test_ex_doc_livebook_normal_code_block_stays_unchanged,
            test_ex_doc_livebook_marker_adds_output_class,
            test_ex_doc_livebook_marker_appends_output_class,
            test_ex_doc_livebook_non_adjacent_marker_does_not_rewrite_code,
            test_ex_doc_livebook_malformed_marker_does_not_rewrite_code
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

-spec test_ex_doc_livebook_normal_code_block_stays_unchanged(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_livebook_normal_code_block_stays_unchanged(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<"<pre><code class=\"language-elixir\">1 + 1\n</code></pre>\n">>},
        markdown:to_html_with_options(<<"```elixir\n1 + 1\n```\n">>, ?ex_doc_livebook_options),
        "should leave ordinary code blocks unchanged"
    ).

-spec test_ex_doc_livebook_marker_adds_output_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_livebook_marker_adds_output_class(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<"<pre><code class=\"output\">2\n</code></pre>\n">>},
        markdown:to_html_with_options(
            <<"<!-- livebook:{\"output\":true} -->\n\n```\n2\n```\n">>,
            ?ex_doc_livebook_options
        ),
        "should consume the Livebook marker and add the output code class"
    ).

-spec test_ex_doc_livebook_marker_appends_output_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_livebook_marker_appends_output_class(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<"<pre><code class=\"language-mermaid output\">graph TD; A--&gt;B;\n</code></pre>\n">>},
        markdown:to_html_with_options(
            <<"<!-- livebook:{\"output\":true} -->\n\n```mermaid\ngraph TD; A-->B;\n```\n">>,
            ?ex_doc_livebook_options
        ),
        "should append the output code class after an existing language class"
    ).

-spec test_ex_doc_livebook_non_adjacent_marker_does_not_rewrite_code(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_livebook_non_adjacent_marker_does_not_rewrite_code(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<"<p>gap</p>\n<pre><code>later\n</code></pre>\n">>},
        markdown:to_html_with_options(
            <<"<!-- livebook:{\"output\":true} -->\n\ngap\n\n```\nlater\n```\n">>,
            ?ex_doc_livebook_options
        ),
        "should not apply a non-adjacent Livebook marker to a later code block"
    ).

-spec test_ex_doc_livebook_malformed_marker_does_not_rewrite_code(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_livebook_malformed_marker_does_not_rewrite_code(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<"<!-- livebook:{\"output\":false} -->\n<pre><code>plain\n</code></pre>\n">>},
        markdown:to_html_with_options(
            <<"<!-- livebook:{\"output\":false} -->\n\n```\nplain\n```\n">>,
            ?ex_doc_livebook_options
        ),
        "should not rewrite code blocks after a malformed Livebook marker"
    ).
