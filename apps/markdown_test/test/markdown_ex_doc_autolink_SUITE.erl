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
-module(markdown_ex_doc_autolink_SUITE).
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
    test_ex_doc_autolink_module/1,
    test_ex_doc_autolink_function/1,
    test_ex_doc_autolink_erlang_function/1,
    test_ex_doc_autolink_operator/1,
    test_ex_doc_autolink_callback/1,
    test_ex_doc_autolink_type/1,
    test_ex_doc_autolink_mix_task/1,
    test_ex_doc_autolink_dependency_url/1,
    test_ex_doc_autolink_skip_code_policy/1,
    test_ex_doc_autolink_custom_link_module_destination/1,
    test_ex_doc_autolink_custom_link_function_destination/1,
    test_ex_doc_autolink_custom_link_erlang_destination/1,
    test_ex_doc_autolink_custom_link_operator_destination/1,
    test_ex_doc_autolink_unknown_falls_back_to_code/1
]).

%% Macros
-define(ex_doc_autolink_options, markdown_options:default(#{extensions => [markdown_extension_test_ex_doc_autolink]})).
-define(ex_doc_autolink_options_with(ExtensionOptions),
    markdown_options:default(#{extensions => [{markdown_extension_test_ex_doc_autolink, ExtensionOptions}]})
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
            test_ex_doc_autolink_module,
            test_ex_doc_autolink_function,
            test_ex_doc_autolink_erlang_function,
            test_ex_doc_autolink_operator,
            test_ex_doc_autolink_callback,
            test_ex_doc_autolink_type,
            test_ex_doc_autolink_mix_task,
            test_ex_doc_autolink_dependency_url,
            test_ex_doc_autolink_skip_code_policy,
            test_ex_doc_autolink_custom_link_module_destination,
            test_ex_doc_autolink_custom_link_function_destination,
            test_ex_doc_autolink_custom_link_erlang_destination,
            test_ex_doc_autolink_custom_link_operator_destination,
            test_ex_doc_autolink_unknown_falls_back_to_code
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

-spec test_ex_doc_autolink_module(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_module(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/elixir/String.html\"><code class=\"inline\">",
            "String</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`String`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc module references in inline code"
    ).

-spec test_ex_doc_autolink_function(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_function(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/elixir/String.html#upcase/2\">",
            "<code class=\"inline\">String.upcase/2</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`String.upcase/2`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc function references in inline code"
    ).

-spec test_ex_doc_autolink_erlang_function(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_erlang_function(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://www.erlang.org/doc/apps/stdlib/lists.html#all/2\">",
            "<code class=\"inline\">:lists.all/2</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`:lists.all/2`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc Erlang function references in inline code"
    ).

-spec test_ex_doc_autolink_operator(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_operator(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/elixir/Kernel.html#//2\">",
            "<code class=\"inline\">//2</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`//2`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc operator references in inline code"
    ).

-spec test_ex_doc_autolink_callback(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_callback(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/elixir/GenServer.html#c:handle_call/3\">",
            "<code class=\"inline\">GenServer.handle_call/3</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`c:GenServer.handle_call/3`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc callback references in inline code"
    ).

-spec test_ex_doc_autolink_type(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_type(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/elixir/Calendar.html#t:date/0\">",
            "<code class=\"inline\">Calendar.date/0</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`t:Calendar.date/0`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc type references in inline code"
    ).

-spec test_ex_doc_autolink_mix_task(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_mix_task(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/mix/Mix.Tasks.Compile.Elixir.html\">",
            "<code class=\"inline\">mix compile.elixir</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`mix compile.elixir`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc Mix task references in inline code"
    ),
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/mix/Mix.Tasks.Compile.Elixir.html\">",
            "<code class=\"inline\">mix help compile.elixir</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`mix help compile.elixir`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc Mix help references in inline code"
    ).

-spec test_ex_doc_autolink_dependency_url(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_dependency_url(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://hexdocs.pm/earmark_parser/EarmarkParser.html#as_ast/2\">",
            "<code class=\"inline\">EarmarkParser.as_ast/2</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`EarmarkParser.as_ast/2`">>, ?ex_doc_autolink_options),
        "should autolink ex_doc third-party dependency references"
    ),
    Options = ?ex_doc_autolink_options_with(#{deps => #{earmark_parser => <<"https://example.com/">>}}),
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://example.com/EarmarkParser.html#as_ast/2\">",
            "<code class=\"inline\">EarmarkParser.as_ast/2</code></a></p>"
        >>},
        markdown:to_html_with_options(<<"`EarmarkParser.as_ast/2`">>, Options),
        "should let ex_doc dependency URL policy override dependency bases"
    ).

-spec test_ex_doc_autolink_skip_code_policy(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_skip_code_policy(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    Options = ?ex_doc_autolink_options_with(#{
        skip_code_autolink_to => [<<"AutolinkTest.Hidden">>, <<"AutolinkTest.Hidden.foo/1">>]
    }),
    ?assertEqual(
        {ok, <<"<p><code>AutolinkTest.Hidden</code></p>">>},
        markdown:to_html_with_options(<<"`AutolinkTest.Hidden`">>, Options),
        "should leave skipped ex_doc module references as normal inline code"
    ),
    ?assertEqual(
        {ok, <<"<p><code>AutolinkTest.Hidden.foo/1</code></p>">>},
        markdown:to_html_with_options(<<"`AutolinkTest.Hidden.foo/1`">>, Options),
        "should leave skipped ex_doc function references as normal inline code"
    ).

-spec test_ex_doc_autolink_custom_link_module_destination(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_custom_link_module_destination(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<"<p><a href=\"https://hexdocs.pm/elixir/String.html\">custom text</a></p>">>},
        markdown:to_html_with_options(<<"[custom text](`String`)">>, ?ex_doc_autolink_options),
        "should autolink ex_doc module references in custom link destinations"
    ).

-spec test_ex_doc_autolink_custom_link_function_destination(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_custom_link_function_destination(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<"<p><a href=\"https://hexdocs.pm/elixir/String.html#at/2\">custom text</a></p>">>},
        markdown:to_html_with_options(<<"[custom text](`String.at/2`)">>, ?ex_doc_autolink_options),
        "should autolink ex_doc function references in custom link destinations"
    ).

-spec test_ex_doc_autolink_custom_link_erlang_destination(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_custom_link_erlang_destination(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<
            "<p><a href=\"https://www.erlang.org/doc/apps/stdlib/lists.html#all/2\">",
            "custom text</a></p>"
        >>},
        markdown:to_html_with_options(<<"[custom text](`:lists.all/2`)">>, ?ex_doc_autolink_options),
        "should autolink ex_doc Erlang references in custom link destinations"
    ).

-spec test_ex_doc_autolink_custom_link_operator_destination(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_custom_link_operator_destination(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<"<p><a href=\"https://hexdocs.pm/elixir/Kernel.html#//2\">division</a></p>">>},
        markdown:to_html_with_options(<<"[division](`//2`)">>, ?ex_doc_autolink_options),
        "should autolink ex_doc operator references in custom link destinations"
    ).

-spec test_ex_doc_autolink_unknown_falls_back_to_code(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_autolink_unknown_falls_back_to_code(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/language/elixir_test.exs
    ?assertEqual(
        {ok, <<"<p><code>Unknown</code></p>">>},
        markdown:to_html_with_options(<<"`Unknown`">>, ?ex_doc_autolink_options),
        "should leave unknown ex_doc references as normal inline code"
    ).
