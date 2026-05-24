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
-module(markdown_markdown_it_sup_SUITE).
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
    test_markdown_it_sup_default_literal/1,
    test_markdown_it_sup_simple/1,
    test_markdown_it_sup_rejects_escaped_closer/1,
    test_markdown_it_sup_rejects_unescaped_space/1,
    test_markdown_it_sup_escaped_spaces/1,
    test_markdown_it_sup_inside_emphasis/1
]).

%% Macros
-define(sup_options, markdown_options:default(#{extensions => [markdown_extension_test_sup]})).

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
            test_markdown_it_sup_default_literal,
            test_markdown_it_sup_simple,
            test_markdown_it_sup_rejects_escaped_closer,
            test_markdown_it_sup_rejects_unescaped_space,
            test_markdown_it_sup_escaped_spaces,
            test_markdown_it_sup_inside_emphasis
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

-spec test_markdown_it_sup_default_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_sup_default_literal(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-sup/blob/master/test/fixtures/sup.txt
    ?assertEqual(
        {ok, <<"<p>^test^</p>">>},
        markdown:to_html(<<"^test^">>),
        "should keep markdown-it sup syntax literal without the extension"
    ).

-spec test_markdown_it_sup_simple(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_sup_simple(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-sup/blob/master/test/fixtures/sup.txt
    ?assertEqual(
        {ok, <<"<p><sup>test</sup></p>">>},
        markdown:to_html_with_options(<<"^test^">>, ?sup_options),
        "should render markdown-it superscript delimiters through an extension"
    ).

-spec test_markdown_it_sup_rejects_escaped_closer(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_sup_rejects_escaped_closer(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-sup/blob/master/test/fixtures/sup.txt
    ?assertEqual(
        {ok, <<"<p>^foo^</p>">>},
        markdown:to_html_with_options(<<"^foo\\^">>, ?sup_options),
        "should not close a markdown-it superscript span on an escaped caret"
    ).

-spec test_markdown_it_sup_rejects_unescaped_space(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_sup_rejects_unescaped_space(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-sup/blob/master/test/fixtures/sup.txt
    ?assertEqual(
        {ok, <<"<p>2^4 + 3^5</p>">>},
        markdown:to_html_with_options(<<"2^4 + 3^5">>, ?sup_options),
        "should leave superscript delimiters literal when the content has unescaped whitespace"
    ).

-spec test_markdown_it_sup_escaped_spaces(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_sup_escaped_spaces(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-sup/blob/master/test/fixtures/sup.txt
    ?assertEqual(
        {ok, <<"<p><sup> foo </sup></p>">>},
        markdown:to_html_with_options(<<"^\\ foo\\ ^">>, ?sup_options),
        "should unescape escaped spaces inside a markdown-it superscript span"
    ).

-spec test_markdown_it_sup_inside_emphasis(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_sup_inside_emphasis(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-sup/blob/master/test/fixtures/sup.txt
    ?assertEqual(
        {ok, <<"<p><strong><sup>foo</sup> bar</strong></p>">>},
        markdown:to_html_with_options(<<"**^foo^ bar**">>, ?sup_options),
        "should compose markdown-it superscript with existing emphasis parsing"
    ).
