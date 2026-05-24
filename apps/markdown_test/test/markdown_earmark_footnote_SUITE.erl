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
-module(markdown_earmark_footnote_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("stdlib/include/assert.hrl").

-define(gfm, markdown_options:gfm()).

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
    test_earmark_footnote_link_body/1,
    test_earmark_footnote_named_label_ignores_unused/1,
    test_earmark_footnote_undefined_reference_literal/1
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
            test_earmark_footnote_link_body,
            test_earmark_footnote_named_label_ignores_unused,
            test_earmark_footnote_undefined_reference_literal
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

-spec test_earmark_footnote_link_body(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_footnote_link_body(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/footnotes/single_footnote_test.exs
    Expected = iolist_to_binary([
        <<"<p>here is my footnote">>,
        footnote_ref(<<"1">>, <<"1">>),
        <<"</p>\n">>,
        footnote_section([
            <<"<li id=\"user-content-fn-1\">\n">>,
            <<"<p>which <a href=\"http://to.some.site\">is a link</a> ">>,
            footnote_backref(<<"1">>),
            <<"</p>\n</li>\n">>
        ])
    ]),
    ?assertEqual(
        {ok, Expected},
        markdown:to_html_with_options(<<"""
        here is my footnote[^1]

        [^1]: which [is a link](http://to.some.site)
        """/utf8>>, ?gfm),
        "should parse inline links inside referenced footnote bodies"
    ),
    ok.

-spec test_earmark_footnote_named_label_ignores_unused(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_footnote_named_label_ignores_unused(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/footnotes/single_footnote_test.exs
    Expected = iolist_to_binary([
        <<"<p>alpha">>,
        footnote_ref(<<"first">>, <<"1">>),
        <<"</p>\n">>,
        footnote_section([
            <<"<li id=\"user-content-fn-first\">\n">>,
            <<"<p>First letter of greek alphabet ">>,
            footnote_backref(<<"first">>),
            <<"</p>\n</li>\n">>
        ])
    ]),
    ?assertEqual(
        {ok, Expected},
        markdown:to_html_with_options(
            <<"alpha[^first]\n\n[^first]: First letter of greek alphabet\n[^second]: not used\n"/utf8>>, ?gfm
        ),
        "should support named footnote labels without rendering unused definitions"
    ),
    ok.

-spec test_earmark_footnote_undefined_reference_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_footnote_undefined_reference_literal(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/footnotes/error_cases_test.exs
    ?assertEqual(
        {ok, <<"<p>foo[^1]\nhello</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"foo[^1]\nhello\n\n[^2]: bar baz\n"/utf8>>, ?gfm),
        "should leave undefined footnote references literal"
    ),
    ok.

%%%=============================================================================
%%% Internal Functions
%%%=============================================================================

-spec footnote_ref(Id, Label) -> iodata() when Id :: binary(), Label :: binary().
footnote_ref(Id, Label) ->
    [
        <<"<sup><a href=\"#user-content-fn-">>,
        Id,
        <<"\" id=\"user-content-fnref-">>,
        Id,
        <<"\" data-footnote-ref=\"\" aria-describedby=\"footnote-label\">">>,
        Label,
        <<"</a></sup>">>
    ].

-spec footnote_section(Items) -> iodata() when Items :: iodata().
footnote_section(Items) ->
    [
        <<"<section data-footnotes=\"\" class=\"footnotes\">">>,
        <<"<h2 id=\"footnote-label\" class=\"sr-only\">Footnotes</h2>\n">>,
        <<"<ol>\n">>,
        Items,
        <<"</ol>\n</section>\n">>
    ].

-spec footnote_backref(Id) -> iodata() when Id :: binary().
footnote_backref(Id) ->
    [
        <<"<a href=\"#user-content-fnref-">>,
        Id,
        <<"\" data-footnote-backref=\"\" aria-label=\"Back to content\" ">>,
        <<"class=\"data-footnote-backref\">↩</a>"/utf8>>
    ].
