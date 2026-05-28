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
-module(markdown_e2e_pandoc_SUITE).
-moduledoc """
CT suite for pandoc e2e renderer comparisons.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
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

%% Test cases
-export([
    prop_commonmark_html_matches/1,
    prop_stateful_commonmark_html_matches/1,
    test_smoke_commonmark_html_matches/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        test_smoke_commonmark_html_matches,
        prop_commonmark_html_matches,
        prop_stateful_commonmark_html_matches
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [].

-spec init_per_suite(Config) -> markdown_test:init_per_suite() when
    Config :: ct_suite:ct_config().
init_per_suite(Config) ->
    case markdown_e2e_pandoc:available() of
        true -> Config;
        false -> {skip, "pandoc not installed"}
    end.

-spec end_per_suite(Config) -> markdown_test:end_per_suite() when
    Config :: ct_suite:ct_config().
end_per_suite(_Config) ->
    ok.

-spec init_per_group(Group, Config) -> markdown_test:init_per_group() when
    Group :: atom(),
    Config :: ct_suite:ct_config().
init_per_group(_Group, Config) ->
    Config.

-spec end_per_group(Group, Config) -> markdown_test:end_per_group() when
    Group :: atom(),
    Config :: ct_suite:ct_config().
end_per_group(_Group, _Config) ->
    ok.

%%%=============================================================================
%%% Test cases
%%%=============================================================================

-spec test_smoke_commonmark_html_matches(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_smoke_commonmark_html_matches(_Config) ->
    Markdown = iolist_to_binary([
        "# Hello\n\n",
        "- one\n- two\n\n",
        "1. first\n2. second\n\n",
        "> quoted words\n\n",
        "```\ncode words\n```\n\n",
        "```\nalpha\nbeta\n```\n\n",
        "Plain words"
    ]),
    {ok, MarkdownHtml} = markdown:to_html(Markdown),
    {ok, PandocHtml} = markdown_e2e_pandoc:to_html(Markdown),
    ?assert(
        markdown_e2e_html:equivalent(MarkdownHtml, PandocHtml),
        #{markdown => Markdown, markdown_html => MarkdownHtml, pandoc_html => PandocHtml}
    ).

-spec prop_commonmark_html_matches(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_commonmark_html_matches(_Config) ->
    markdown_proper:quickcheck(
        markdown_e2e_pandoc_prop:prop_commonmark_html_matches(),
        [{numtests, 150}]
    ).

-spec prop_stateful_commonmark_html_matches(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
prop_stateful_commonmark_html_matches(Config) ->
    markdown_proper:quickcheck(
        markdown_e2e_pandoc_prop:prop_stateful_commonmark_html_matches(Config),
        [{numtests, 50}]
    ).
