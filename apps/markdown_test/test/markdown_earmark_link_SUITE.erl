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
-module(markdown_earmark_link_SUITE).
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
    test_earmark_link_autolink_unsafe_url_chars/1,
    test_earmark_link_resource_parenthesized_destination/1,
    test_earmark_link_text_escaped_punctuation/1,
    test_earmark_link_utf8_autolink_trailing_punctuation/1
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
            test_earmark_link_autolink_unsafe_url_chars,
            test_earmark_link_resource_parenthesized_destination,
            test_earmark_link_text_escaped_punctuation,
            test_earmark_link_utf8_autolink_trailing_punctuation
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

-spec test_earmark_link_autolink_unsafe_url_chars(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_link_autolink_unsafe_url_chars(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/link_test.exs
    ?assertEqual(
        {ok, <<"<p><a href=\"http://foo.bar.baz/%25%7Bfoo%7D\">http://foo.bar.baz/%{foo}</a></p>\n"/utf8>>},
        markdown:to_html(<<"<http://foo.bar.baz/%{foo}>\n"/utf8>>),
        "should percent-encode unsafe autolink href characters"
    ),
    ok.

-spec test_earmark_link_resource_parenthesized_destination(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_link_resource_parenthesized_destination(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/link_test.exs
    ?assertEqual(
        {ok, <<"<p><a href=\"https://en.wikipedia.org/wiki/PATH_(variable)\">Wikipedia article on PATH</a></p>"/utf8>>},
        markdown:to_html(
            <<"[Wikipedia article on PATH](https://en.wikipedia.org/wiki/PATH_(variable))"/utf8>>
        ),
        "should support balanced parentheses inside inline link destinations"
    ),
    ok.

-spec test_earmark_link_text_escaped_punctuation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_link_text_escaped_punctuation(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/link_test.exs
    ?assertEqual(
        {ok, <<"<p><a href=\"http://some.where\">hello `code`</a></p>"/utf8>>},
        markdown:to_html(<<"[hello \\`code\\`](http://some.where)"/utf8>>),
        "should unescape backticks in link text"
    ),
    ?assertEqual(
        {ok, <<"<p><a href=\"http://some.where\">hello *world*</a></p>"/utf8>>},
        markdown:to_html(<<"[hello \\*world\\*](http://some.where)"/utf8>>),
        "should unescape stars in link text"
    ),
    ?assertEqual(
        {ok, <<"<p><a href=\"http://some.where\">hello [world]</a></p>"/utf8>>},
        markdown:to_html(<<"[hello \\[world\\]](http://some.where)"/utf8>>),
        "should unescape brackets in link text"
    ),
    ok.

-spec test_earmark_link_utf8_autolink_trailing_punctuation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_link_utf8_autolink_trailing_punctuation(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/utf8_test.exs
    Ellipsis = <<226, 128, 166>>,
    Markdown = <<" foo (http://test.com)", Ellipsis/binary, " bar">>,
    Html = <<
        "<p>foo (<a href=\"http://test.com)%E2%80%A6\">http://test.com)",
        Ellipsis/binary,
        "</a> bar</p>"/utf8
    >>,
    ?assertEqual(
        {ok, Html},
        markdown:to_html_with_options(Markdown, markdown_options:gfm()),
        "should percent-encode trailing Unicode punctuation in GFM autolink literals"
    ),
    ok.
