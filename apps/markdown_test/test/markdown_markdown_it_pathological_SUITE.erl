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
-module(markdown_markdown_it_pathological_SUITE).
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
    test_markdown_it_pathological_nested_inlines/1,
    test_markdown_it_pathological_many_emphasis_openers/1,
    test_markdown_it_pathological_unclosed_links/1,
    test_markdown_it_pathological_unclosed_raw_links/1,
    test_markdown_it_fatal_comment_regexp/1,
    test_markdown_it_fatal_cdata_regexp/1,
    test_markdown_it_xss_dangerous_protocols/1
]).

%% Macros
-define(timeout_ms, 10000).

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
        {static, [], [
            test_markdown_it_pathological_nested_inlines,
            test_markdown_it_pathological_many_emphasis_openers,
            test_markdown_it_pathological_unclosed_links,
            test_markdown_it_pathological_unclosed_raw_links,
            test_markdown_it_fatal_comment_regexp,
            test_markdown_it_fatal_cdata_regexp,
            test_markdown_it_xss_dangerous_protocols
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

-spec test_markdown_it_pathological_nested_inlines(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_pathological_nested_inlines(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/pathological.mjs
    Asterisks = binary:copy(<<"*">>, 10000),
    assert_default_render_within(
        <<Asterisks/binary, "a", Asterisks/binary>>, <<"markdown-it nested inlines">>
    ),
    ok.

-spec test_markdown_it_pathological_many_emphasis_openers(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_markdown_it_pathological_many_emphasis_openers(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/pathological.mjs
    assert_default_render_within(
        binary:copy(<<"_a ">>, 10000), <<"markdown-it many emph openers with no closers">>
    ),
    ok.

-spec test_markdown_it_pathological_unclosed_links(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_pathological_unclosed_links(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/pathological.mjs
    assert_default_render_within(
        binary:copy(<<"[a](<b">>, 30000), <<"markdown-it unclosed links">>
    ),
    ok.

-spec test_markdown_it_pathological_unclosed_raw_links(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_pathological_unclosed_raw_links(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/pathological.mjs
    assert_default_render_within(
        binary:copy(<<"[a](b">>, 30000), <<"markdown-it unclosed raw links">>
    ),
    ok.

-spec test_markdown_it_fatal_comment_regexp(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_fatal_comment_regexp(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/fixtures/markdown-it/fatal.txt
    Xs = binary:copy(<<"x">>, 61),
    assert_default_render_within(
        <<"foo <!--- ", Xs/binary,
            " ->\n\nfoo <!------------------------------------------------------------------->">>,
        <<"markdown-it fatal comment regexp">>
    ),
    ok.

-spec test_markdown_it_fatal_cdata_regexp(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_fatal_cdata_regexp(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/fixtures/markdown-it/fatal.txt
    Xs = binary:copy(<<"x">>, 61),
    assert_default_render_within(
        <<"foo <![CDATA[ ", Xs/binary, " ]>">>, <<"markdown-it fatal cdata regexp">>
    ),
    ok.

-spec test_markdown_it_xss_dangerous_protocols(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_xss_dangerous_protocols(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it/blob/master/test/fixtures/markdown-it/xss.txt
    Markdown = <<"""
    [xss link](javascript:alert(1))

    [xss link](JAVASCRIPT:alert(1))

    [xss link](vbscript:alert(1))

    [xss link](VBSCRIPT:alert(1))

    [xss link](file:///123)

    ![xss link](javascript:alert(1))

    [normal link](/javascript:link)
    """/utf8>>,
    ?assertEqual(
        {ok, <<"""
        <p><a href="">xss link</a></p>
        <p><a href="">xss link</a></p>
        <p><a href="">xss link</a></p>
        <p><a href="">xss link</a></p>
        <p><a href="">xss link</a></p>
        <p><img src="" alt="xss link" /></p>
        <p><a href="/javascript:link">normal link</a></p>
        """/utf8>>},
        markdown:to_html(Markdown)
    ),
    ok.

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec assert_default_render_within(Markdown, Label) -> ok when
    Markdown :: binary(),
    Label :: binary().
assert_default_render_within(Markdown, Label) ->
    assert_render_within(fun() -> markdown:to_html(Markdown) end, Label).

-spec assert_render_within(Render, Label) -> ok when
    Render :: fun(() -> term()),
    Label :: binary().
assert_render_within(Render, Label) ->
    Parent = self(),
    Ref = make_ref(),
    Pid = spawn(fun() -> Parent ! {Ref, catch Render()} end),
    receive
        {Ref, {ok, Html}} when is_binary(Html) ->
            ok;
        {Ref, Other} ->
            ct:fail({markdown_it_pathological_render_failed, Label, Other})
    after ?timeout_ms ->
        exit(Pid, kill),
        ct:fail({markdown_it_pathological_render_timeout, Label, ?timeout_ms})
    end.
