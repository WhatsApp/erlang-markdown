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
-module(markdown_ex_doc_nofollow_SUITE).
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
    test_ex_doc_nofollow_adds_rel_to_autolinks/1,
    test_ex_doc_nofollow_adds_rel_to_external_links/1,
    test_ex_doc_nofollow_leaves_official_domains/1,
    test_ex_doc_nofollow_leaves_relative_and_anchor_links/1
]).

%% Macros
-define(ex_doc_nofollow_options,
    markdown_options:default(#{extensions => [markdown_extension_test_ex_doc_nofollow]})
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
            test_ex_doc_nofollow_adds_rel_to_external_links,
            test_ex_doc_nofollow_adds_rel_to_autolinks,
            test_ex_doc_nofollow_leaves_official_domains,
            test_ex_doc_nofollow_leaves_relative_and_anchor_links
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

-spec test_ex_doc_nofollow_adds_rel_to_external_links(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_nofollow_adds_rel_to_external_links(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/formatter/html/templates_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/formatter/html/templates.ex
    ?assertEqual(
        {ok, <<"<p><a href=\"https://example.com\" rel=\"nofollow\">example</a></p>">>},
        markdown:to_html_with_options(<<"[example](https://example.com)">>, ?ex_doc_nofollow_options),
        "should add rel=nofollow to external rendered-doc links"
    ).

-spec test_ex_doc_nofollow_adds_rel_to_autolinks(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_nofollow_adds_rel_to_autolinks(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/formatter/html/templates.ex
    ?assertEqual(
        {ok, <<"<p><a href=\"https://example.com\" rel=\"nofollow\">https://example.com</a></p>">>},
        markdown:to_html_with_options(<<"<https://example.com>">>, ?ex_doc_nofollow_options),
        "should add rel=nofollow to generated autolink anchors too"
    ).

-spec test_ex_doc_nofollow_leaves_official_domains(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_nofollow_leaves_official_domains(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/formatter/html/templates_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/formatter/html/templates.ex
    ?assertEqual(
        {ok, <<"<p><a href=\"https://hex.pm/packages/ex_doc\">hex</a></p>">>},
        markdown:to_html_with_options(<<"[hex](https://hex.pm/packages/ex_doc)">>, ?ex_doc_nofollow_options),
        "should leave hex.pm links followable"
    ),
    ?assertEqual(
        {ok, <<"<p><a href=\"https://hexdocs.pm/ex_doc\">docs</a></p>">>},
        markdown:to_html_with_options(<<"[docs](https://hexdocs.pm/ex_doc)">>, ?ex_doc_nofollow_options),
        "should leave hexdocs.pm links followable"
    ),
    ?assertEqual(
        {ok, <<"<p><a href=\"https://elixir-lang.org\">elixir</a></p>">>},
        markdown:to_html_with_options(<<"[elixir](https://elixir-lang.org)">>, ?ex_doc_nofollow_options),
        "should leave elixir-lang.org links followable"
    ),
    ?assertEqual(
        {ok, <<"<p><a href=\"https://www.erlang.org\">erlang</a></p>">>},
        markdown:to_html_with_options(<<"[erlang](https://www.erlang.org)">>, ?ex_doc_nofollow_options),
        "should leave erlang.org subdomain links followable"
    ).

-spec test_ex_doc_nofollow_leaves_relative_and_anchor_links(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_nofollow_leaves_relative_and_anchor_links(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/formatter/html/templates_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/formatter/html/templates.ex
    ?assertEqual(
        {ok, <<"<p><a href=\"other.html\">page</a></p>">>},
        markdown:to_html_with_options(<<"[page](other.html)">>, ?ex_doc_nofollow_options),
        "should not add rel=nofollow to relative links"
    ),
    ?assertEqual(
        {ok, <<"<p><a href=\"#foo\">section</a></p>">>},
        markdown:to_html_with_options(<<"[section](#foo)">>, ?ex_doc_nofollow_options),
        "should not add rel=nofollow to anchor links"
    ).
