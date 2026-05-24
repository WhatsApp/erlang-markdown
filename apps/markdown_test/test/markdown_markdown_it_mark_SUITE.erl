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
-module(markdown_markdown_it_mark_SUITE).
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
    test_markdown_it_mark_default_literal/1,
    test_markdown_it_mark_simple/1,
    test_markdown_it_mark_requires_tight_delimiters/1,
    test_markdown_it_mark_inside_link_text/1,
    test_markdown_it_mark_nested/1,
    test_markdown_it_mark_nested_with_emphasis/1,
    test_markdown_it_mark_priority/1,
    test_markdown_it_mark_delimiter_runs/1,
    test_markdown_it_mark_newline_whitespace/1,
    test_markdown_it_mark_regression_742/1,
    test_markdown_it_mark_ial_composition/1
]).

%% Macros
-define(mark_options, markdown_options:default(#{extensions => [markdown_extension_test_mark]})).
-define(mark_ial_options, markdown_options:default(#{extensions => [markdown_ial, markdown_extension_test_mark]})).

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
            test_markdown_it_mark_default_literal,
            test_markdown_it_mark_simple,
            test_markdown_it_mark_requires_tight_delimiters,
            test_markdown_it_mark_inside_link_text,
            test_markdown_it_mark_nested,
            test_markdown_it_mark_nested_with_emphasis,
            test_markdown_it_mark_priority,
            test_markdown_it_mark_delimiter_runs,
            test_markdown_it_mark_newline_whitespace,
            test_markdown_it_mark_regression_742,
            test_markdown_it_mark_ial_composition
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

-spec test_markdown_it_mark_default_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_default_literal(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p>==Mark==</p>">>},
        markdown:to_html(<<"==Mark==">>),
        "should keep markdown-it mark syntax literal without the extension"
    ).

-spec test_markdown_it_mark_simple(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_simple(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p><mark>Mark</mark></p>">>},
        markdown:to_html_with_options(<<"==Mark==">>, ?mark_options),
        "should render markdown-it mark delimiters through an extension"
    ).

-spec test_markdown_it_mark_requires_tight_delimiters(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_requires_tight_delimiters(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p>foo == bar == baz</p>">>},
        markdown:to_html_with_options(<<"foo == bar == baz">>, ?mark_options),
        "should leave whitespace-separated markdown-it mark delimiters literal"
    ).

-spec test_markdown_it_mark_inside_link_text(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_inside_link_text(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p><a href=\"\"><mark>foo</mark></a></p>">>},
        markdown:to_html_with_options(<<"[==foo==]()">>, ?mark_options),
        "should parse markdown-it mark delimiters inside link text"
    ).

-spec test_markdown_it_mark_nested(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_nested(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p><mark>foo <mark>bar</mark> baz</mark></p>">>},
        markdown:to_html_with_options(<<"==foo ==bar== baz==">>, ?mark_options),
        "should parse nested markdown-it mark delimiters"
    ).

-spec test_markdown_it_mark_nested_with_emphasis(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_nested_with_emphasis(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p><mark>f <strong>o <mark>o b</mark> a</strong> r</mark></p>">>},
        markdown:to_html_with_options(<<"==f **o ==o b== a** r==">>, ?mark_options),
        "should parse nested markdown-it marks with emphasis"
    ).

-spec test_markdown_it_mark_priority(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_priority(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    EmphasisMarkdown = <<"**==test**==\n\n==**test==**">>,
    EmphasisHtml =
        <<
            "<p><strong>==test</strong>==</p>\n"
            "<p><mark>**test</mark>**</p>"
        >>,
    ?assertEqual(
        {ok, EmphasisHtml},
        markdown:to_html_with_options(EmphasisMarkdown, ?mark_options),
        "should give markdown-it mark delimiters emphasis priority"
    ),
    LinkMarkdown = <<"[==link]()==\n\n==[link==]()">>,
    LinkHtml =
        <<
            "<p><a href=\"\">==link</a>==</p>\n"
            "<p>==<a href=\"\">link==</a></p>"
        >>,
    ?assertEqual(
        {ok, LinkHtml},
        markdown:to_html_with_options(LinkMarkdown, ?mark_options),
        "should give markdown-it mark delimiters link priority"
    ),
    CodeMarkdown = <<"==`code==`\n\n`==code`==">>,
    CodeHtml =
        <<
            "<p>==<code>code==</code></p>\n"
            "<p><code>==code</code>==</p>"
        >>,
    ?assertEqual(
        {ok, CodeHtml},
        markdown:to_html_with_options(CodeMarkdown, ?mark_options),
        "should give markdown-it mark delimiters code span priority"
    ).

-spec test_markdown_it_mark_delimiter_runs(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_delimiter_runs(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p>x <mark><mark>foo</mark> bar</mark></p>">>},
        markdown:to_html_with_options(<<"x ====foo== bar==">>, ?mark_options),
        "should split even markdown-it mark runs into nested delimiters"
    ),
    ?assertEqual(
        {ok, <<"<p>x <mark>foo <mark>bar</mark></mark></p>">>},
        markdown:to_html_with_options(<<"x ==foo ==bar====">>, ?mark_options),
        "should close nested markdown-it mark runs from one delimiter run"
    ),
    ?assertEqual(
        {ok, <<"<p>x <mark><mark>foo</mark></mark></p>">>},
        markdown:to_html_with_options(<<"x ====foo====">>, ?mark_options),
        "should pair balanced even markdown-it mark delimiter runs"
    ),
    ?assertEqual(
        {ok, <<"<p>x =<mark>foo</mark>=</p>">>},
        markdown:to_html_with_options(<<"x ===foo===">>, ?mark_options),
        "should keep odd markdown-it mark delimiter bytes literal"
    ).

-spec test_markdown_it_mark_newline_whitespace(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_newline_whitespace(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    Markdown =
        <<
            "==test\n"
            "== a\n"
            "\n"
            "==\n"
            "test==\n"
            "\n"
            "==\n"
            "test\n"
            "=="
        >>,
    Html =
        <<
            "<p>==test\n"
            "== a</p>\n"
            "<p>==\n"
            "test==</p>\n"
            "<h1>==\n"
            "test</h1>"
        >>,
    ?assertEqual(
        {ok, Html},
        markdown:to_html_with_options(Markdown, ?mark_options),
        "should treat newlines as whitespace for markdown-it mark delimiters"
    ).

-spec test_markdown_it_mark_regression_742(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_regression_742(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    ?assertEqual(
        {ok, <<"<p>-<mark><mark>;</mark></mark>==</p>">>},
        markdown:to_html_with_options(<<"-====;======">>, ?mark_options),
        "should preserve markdown-it regression 742 delimiter pairing"
    ).

-spec test_markdown_it_mark_ial_composition(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_mark_ial_composition(_Config) ->
    %% Sources:
    %% https://github.com/markdown-it/markdown-it-mark/blob/master/test/fixtures/mark.txt
    %% https://kramdown.gettalong.org/syntax.html#inline-attribute-lists
    ?assertEqual(
        {ok, <<"<p><mark class=\"warn\" id=\"id\">marked</mark></p>\n">>},
        markdown:to_html_with_options(<<"==marked=={: .warn #id}\n">>, ?mark_ial_options),
        "should compose markdown-it mark extension events with tight IAL attributes"
    ),
    ?assertEqual(
        {ok, <<"<p><mark class=\"warn\" id=\"id\">marked</mark></p>\n">>},
        markdown:to_html_with_options(<<"==marked== {: .warn #id}\n">>, ?mark_ial_options),
        "should compose markdown-it mark extension events with spaced IAL attributes"
    ).
