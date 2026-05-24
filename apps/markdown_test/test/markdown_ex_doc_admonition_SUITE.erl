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
-module(markdown_ex_doc_admonition_SUITE).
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
    test_ex_doc_admonition_converts_h3_blockquote/1,
    test_ex_doc_admonition_converts_h4_blockquote/1,
    test_ex_doc_admonition_preserves_blockquote_ial/1,
    test_ex_doc_admonition_wrong_markup_stays_blockquote/1
]).

%% Macros
-define(ex_doc_admonition_options,
    markdown_options:default(#{extensions => [markdown_ial, markdown_extension_test_ex_doc_admonition]})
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
            test_ex_doc_admonition_wrong_markup_stays_blockquote,
            test_ex_doc_admonition_converts_h4_blockquote,
            test_ex_doc_admonition_converts_h3_blockquote,
            test_ex_doc_admonition_preserves_blockquote_ial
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

-spec test_ex_doc_admonition_wrong_markup_stays_blockquote(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_admonition_wrong_markup_stays_blockquote(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<
            "<blockquote>\n",
            "<h3 class=\"xyz\">H3</h3>\n",
            "<p>This is NOT an admonition!</p>\n",
            "</blockquote>\n",
            "<blockquote>\n",
            "<p>Prelude</p>\n",
            "<h4 class=\"warning\">Warning</h4>\n",
            "<p>This blockquote did not start with the heading.</p>\n",
            "</blockquote>\n"
        >>},
        markdown:to_html_with_options(
            <<
                "> ### H3 {: .xyz}\n",
                "> This is NOT an admonition!\n",
                "\n",
                "> Prelude\n",
                "> #### Warning {: .warning}\n",
                "> This blockquote did not start with the heading.\n"
            >>,
            ?ex_doc_admonition_options
        ),
        "should leave non-admonition blockquotes unchanged"
    ).

-spec test_ex_doc_admonition_converts_h4_blockquote(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_admonition_converts_h4_blockquote(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<
            "<section role=\"note\" class=\"admonition info\"><h4 class=\"admonition-title info ignore\">Info</h4>\n",
            "<p>This is info.</p>\n",
            "</section>\n"
        >>},
        markdown:to_html_with_options(
            <<"> #### Info {: .info .ignore}\n", "> This is info.\n">>,
            ?ex_doc_admonition_options
        ),
        "should convert a leading h4 with an admonition class into a note section"
    ).

-spec test_ex_doc_admonition_converts_h3_blockquote(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_admonition_converts_h3_blockquote(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<
            "<section role=\"note\" class=\"admonition warning error\">",
            "<h3 class=\"admonition-title warning error\">Warning! Error!</h3>\n",
            "<p>A warning and an error.</p>\n",
            "</section>\n"
        >>},
        markdown:to_html_with_options(
            <<"> ### Warning! Error! {: .warning .error}\n", "> A warning and an error.\n">>,
            ?ex_doc_admonition_options
        ),
        "should convert a leading h3 and preserve multiple admonition classes"
    ).

-spec test_ex_doc_admonition_preserves_blockquote_ial(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ex_doc_admonition_preserves_blockquote_ial(_Config) ->
    %% Source:
    %% https://github.com/elixir-lang/ex_doc/blob/main/test/ex_doc/markdown/earmark_test.exs
    %% https://github.com/elixir-lang/ex_doc/blob/main/lib/ex_doc/markdown/earmark.ex
    ?assertEqual(
        {ok, <<
            "<section role=\"note\" class=\"admonition tip egg-basket-bg\" id=\"egg-basket-tip\">",
            "<h3 class=\"admonition-title tip\">Eggs and baskets</h3>\n",
            "<p>Do not put all your eggs in one basket.</p>\n",
            "</section>\n"
        >>},
        markdown:to_html_with_options(
            <<
                "> ### Eggs and baskets {: .tip}\n",
                "> Do not put all your eggs in one basket.\n",
                "{: .egg-basket-bg #egg-basket-tip}\n"
            >>,
            ?ex_doc_admonition_options
        ),
        "should move blockquote IAL attributes onto the generated section"
    ).
