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
-module(markdown_ex_doc_headers_SUITE).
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
    test_ex_doc_headers_adds_and_extracts_anchored_headers/1,
    test_ex_doc_headers_adds_fancy_anchors/1,
    test_ex_doc_headers_preserves_existing_ids/1,
    test_ex_doc_headers_leaves_other_levels_unanchored/1
]).

%% Macros
-define(ex_doc_headers_options,
    markdown_options:default(#{extensions => [markdown_extension_test_ex_doc_headers]})
).
-define(ex_doc_headers_ial_options,
    markdown_options:default(#{extensions => [markdown_ial, markdown_extension_test_ex_doc_headers]})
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
            test_ex_doc_headers_adds_and_extracts_anchored_headers,
            test_ex_doc_headers_adds_fancy_anchors,
            test_ex_doc_headers_preserves_existing_ids,
            test_ex_doc_headers_leaves_other_levels_unanchored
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

-spec test_ex_doc_headers_adds_and_extracts_anchored_headers(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_headers_adds_and_extracts_anchored_headers(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    Markdown = <<
        "# h1\n\n",
        "## h2\n\n",
        "### h3 repeat\n\n",
        "## h2 > `h3`\n\n",
        "### h3 repeat\n\n",
        "> ## inside `blockquote`\n"
    >>,
    {ok, Html} = markdown:to_html_with_options(Markdown, ?ex_doc_headers_options),
    ?assertEqual(
        [
            {2, <<"h2">>, <<"h2">>},
            {3, <<"h3 repeat">>, <<"h3-repeat">>},
            {2, <<"h2 > h3">>, <<"h2-h3">>},
            {3, <<"h3 repeat">>, <<"h3-repeat-1">>},
            {2, <<"inside blockquote">>, <<"inside-blockquote">>}
        ],
        headers(Html),
        "should add stable ids and extract h2/h3 header data"
    ).

-spec test_ex_doc_headers_adds_fancy_anchors(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_headers_adds_fancy_anchors(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/formatter/html/templates.ex
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/formatter/html/templates_test.exs
    ?assertEqual(
        {ok, <<
            "<h2 id=\"foo\" class=\"section-heading\"><a href=\"#foo\" class=\"hover-link\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a><span class=\"text\">Foo</span></h2>\n",
            "<h3 id=\"bar\" class=\"wrap section-heading\"><a href=\"#bar\" class=\"hover-link\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a><span class=\"text\">Bar</span></h3>\n",
            "<h2 id=\"code-and-emphasis\" class=\"section-heading\"><a href=\"#code-and-emphasis\" ",
            "class=\"hover-link\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\"><code>Code</code> and <em>emphasis</em></span></h2>\n"
        >>},
        markdown:to_html_with_options(
            <<"## Foo\n\n### Bar{: .wrap}\n\n## `Code` and *emphasis*\n">>, ?ex_doc_headers_ial_options
        ),
        "should add ex_doc-style hover anchors without losing inline heading markup"
    ).

-spec test_ex_doc_headers_preserves_existing_ids(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_headers_preserves_existing_ids(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/formatter/html/templates.ex
    ?assertEqual(
        {ok, <<
            "<h2 id=\"custom\" class=\"topic section-heading\" title=\"Guide\">",
            "<a href=\"#custom\" class=\"hover-link\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Manual</span></h2>\n",
            "<h2 id=\"manual\" class=\"section-heading\"><a href=\"#manual\" class=\"hover-link\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a><span class=\"text\">Manual</span></h2>\n"
        >>},
        markdown:to_html_with_options(
            <<"## Manual{: #custom .topic title=\"Guide\"}\n\n## Manual\n">>, ?ex_doc_headers_ial_options
        ),
        "should preserve explicit heading ids and attributes before generating later ids"
    ).

-spec test_ex_doc_headers_leaves_other_levels_unanchored(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_headers_leaves_other_levels_unanchored(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/doc_ast_test.exs
    ?assertEqual(
        {ok, <<"<h1>Title</h1>\n<h4>Details</h4>\n">>},
        markdown:to_html_with_options(<<"# Title\n\n#### Details\n">>, ?ex_doc_headers_options),
        "should only add ids to selected heading levels"
    ).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec headers(Html) -> Headers when Html :: binary(), Headers :: [{1..6, binary(), binary()}].
headers(Html) ->
    case
        re:run(Html, <<"<h([23]) id=\"([^\"]+)\"[^>]*>(.*?)</h\\1>">>, [
            global,
            dotall,
            unicode,
            {capture, all_but_first, binary}
        ])
    of
        {match, Matches} ->
            [{erlang:binary_to_integer(Level), text(Content), Id} || [Level, Id, Content] <- Matches];
        nomatch ->
            []
    end.

%% @private
-spec text(Html) -> Text when Html :: binary(), Text :: binary().
text(Html) ->
    markdown_util_character_reference:parse(strip_tags(Html, <<>>)).

%% @private
-spec strip_tags(Html, Acc) -> Text when Html :: binary(), Acc :: binary(), Text :: binary().
strip_tags(<<"<", Rest/bytes>>, Acc) ->
    strip_tag(Rest, Acc);
strip_tags(<<Byte, Rest/bytes>>, Acc) ->
    strip_tags(Rest, <<Acc/bytes, Byte>>);
strip_tags(<<>>, Acc) ->
    Acc.

%% @private
-spec strip_tag(Html, Acc) -> Text when Html :: binary(), Acc :: binary(), Text :: binary().
strip_tag(<<">", Rest/bytes>>, Acc) ->
    strip_tags(Rest, Acc);
strip_tag(<<_Byte, Rest/bytes>>, Acc) ->
    strip_tag(Rest, Acc);
strip_tag(<<>>, Acc) ->
    Acc.
