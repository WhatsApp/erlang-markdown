%%% SPDX-License-Identifier: Apache-2.0
%%% Copyright (c) Meta Platforms, Inc. and affiliates.
%%% Copyright (c) WhatsApp LLC
%%% % @format
-module(markdown_e2e_html_SUITE).
-moduledoc """
Behavioral regressions for external HTML comparisons.
""".
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("stdlib/include/assert.hrl").

-behaviour(ct_suite).

-export([all/0, groups/0]).
-export([
    inline_separators/1,
    pre_whitespace/1,
    code_whitespace/1,
    final_code_newline/1,
    block_formatting/1,
    line_endings_and_list_type/1,
    quoted_attributes/1,
    unknown_elements_and_comments/1,
    raw_text_whitespace/1,
    empty_fragments/1
]).

-spec all() -> markdown_test:all().
all() ->
    [{group, static}].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            inline_separators,
            pre_whitespace,
            code_whitespace,
            final_code_newline,
            block_formatting,
            line_endings_and_list_type,
            quoted_attributes,
            unknown_elements_and_comments,
            raw_text_whitespace,
            empty_fragments
        ]}
    ].

-spec inline_separators(ct_suite:ct_config()) -> ok.
inline_separators(_Config) ->
    Spaced = <<"<p><em>one</em> <strong>two</strong></p>">>,
    Joined = <<"<p><em>one</em><strong>two</strong></p>">>,
    ?assertNot(markdown_e2e_html:equivalent(Spaced, Joined)),
    ?assertEqual(Spaced, markdown_e2e_html:normalize_fragment(Spaced)),
    ?assert(
        markdown_e2e_html:equivalent(
            Spaced, <<"<p><em>one</em>\n\t<strong>two</strong></p>">>
        )
    ),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<p><a href=\"/\">one</a> <code>two</code></p>">>,
            <<"<p><a href=\"/\">one</a><code>two</code></p>">>
        )
    ),
    ok.

-spec pre_whitespace(ct_suite:ct_config()) -> ok.
pre_whitespace(_Config) ->
    Html = <<"<pre>\n  <code>one\n\ttwo\n</code>\n </pre>">>,
    ?assertEqual(Html, markdown_e2e_html:normalize_fragment(Html)),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<pre><em>one</em> <strong>two</strong></pre>">>,
            <<"<pre><em>one</em><strong>two</strong></pre>">>
        )
    ),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<pre> </pre>">>, <<"<pre></pre>">>
        )
    ),
    ?assertEqual(<<"<pre>  \n">>, markdown_e2e_html:normalize_fragment(<<"<pre>  \n">>)),
    ok.

-spec code_whitespace(ct_suite:ct_config()) -> ok.
code_whitespace(_Config) ->
    Html = <<"<p><code>  a\t b  </code></p>">>,
    ?assertEqual(Html, markdown_e2e_html:normalize_fragment(Html)),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<code><em>a</em>  <b>b</b></code>">>,
            <<"<code><em>a</em> <b>b</b></code>">>
        )
    ),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<code> </code>">>, <<"<code></code>">>
        )
    ),
    ok.

-spec final_code_newline(ct_suite:ct_config()) -> ok.
final_code_newline(_Config) ->
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<pre><code>one\n</code></pre>">>, <<"<pre><code>one</code></pre>">>
        )
    ),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<pre><code>one\n\n</code></pre>">>, <<"<pre><code>one\n</code></pre>">>
        )
    ),
    ?assert(
        markdown_e2e_html:equivalent(
            <<"<pre><code>one\n</code></pre>\n">>, <<"<pre><code>one\n</code></pre>">>
        )
    ),
    ok.

-spec block_formatting(ct_suite:ct_config()) -> ok.
block_formatting(_Config) ->
    ?assert(
        markdown_e2e_html:equivalent(
            <<"\n<blockquote>\n<p>a</p>\n<p>b</p>\n</blockquote>\n">>,
            <<"<blockquote><p>a</p><p>b</p></blockquote>">>
        )
    ),
    ?assert(
        markdown_e2e_html:equivalent(
            <<"<ul>\n<li>one</li>\n<li><em>two</em></li>\n</ul>\n">>,
            <<"<ul><li>one</li><li><em>two</em></li></ul>">>
        )
    ),
    ?assertNot(markdown_e2e_html:equivalent(<<"<p>a b</p>">>, <<"<p>ab</p>">>)),
    ok.

-spec line_endings_and_list_type(ct_suite:ct_config()) -> ok.
line_endings_and_list_type(_Config) ->
    ?assert(
        markdown_e2e_html:equivalent(
            <<"<ol type=\"1\">\r\n<li>one</li>\r</ol>\r\n">>,
            <<"<ol><li>one</li></ol>">>
        )
    ),
    ?assert(
        markdown_e2e_html:equivalent(
            <<"<pre><code>one\r\ntwo\r</code></pre>">>,
            <<"<pre><code>one\ntwo\n</code></pre>">>
        )
    ),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<ol type=\"a\"><li>one</li></ol>">>, <<"<ol><li>one</li></ol>">>
        )
    ),
    ok.

-spec quoted_attributes(ct_suite:ct_config()) -> ok.
quoted_attributes(_Config) ->
    Double = <<"<p title=\"a> <b\">one</p>">>,
    Single = <<"<p title='a> <b'>one</p>">>,
    ?assertEqual(Double, markdown_e2e_html:normalize_fragment(Double)),
    ?assertEqual(Single, markdown_e2e_html:normalize_fragment(Single)),
    ?assertNot(
        markdown_e2e_html:equivalent(
            Double, <<"<p title=\"a><b\">one</p>">>
        )
    ),
    ok.

-spec unknown_elements_and_comments(ct_suite:ct_config()) -> ok.
unknown_elements_and_comments(_Config) ->
    Html = <<"<custom>one</custom> <custom>two</custom>">>,
    ?assertEqual(Html, markdown_e2e_html:normalize_fragment(Html)),
    Comment = <<"<p><!-- <pre> > < --> <em>one</em></p>">>,
    ?assertEqual(Comment, markdown_e2e_html:normalize_fragment(Comment)),
    ?assertNot(
        markdown_e2e_html:equivalent(
            <<"<p>a<!--one-->b</p>">>, <<"<p>a<!--two-->b</p>">>
        )
    ),
    ok.

-spec raw_text_whitespace(ct_suite:ct_config()) -> ok.
raw_text_whitespace(_Config) ->
    lists:foreach(
        fun(Tag) ->
            Html = <<"<", Tag/bytes, ">\n  <b>x</b>  \n</", Tag/bytes, ">">>,
            ?assertEqual(Html, markdown_e2e_html:normalize_fragment(Html))
        end,
        [<<"textarea">>, <<"script">>, <<"style">>, <<"PRE">>, <<"CODE">>]
    ),
    ok.

-spec empty_fragments(ct_suite:ct_config()) -> ok.
empty_fragments(_Config) ->
    ?assertEqual(<<>>, markdown_e2e_html:normalize_fragment(<<>>)),
    ?assert(markdown_e2e_html:equivalent(<<>>, <<" \t\r\n\f">>)),
    ok.
