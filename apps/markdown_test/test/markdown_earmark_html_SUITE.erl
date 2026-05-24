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
-module(markdown_earmark_html_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_util.hrl").
-include_lib("stdlib/include/assert.hrl").

-define(danger, markdown_options:new(#{compile => #{allow_dangerous_html => true}})).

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
    test_earmark_comment_fenced_line_html_flow/1,
    test_earmark_comment_fenced_line_mdast_html/1,
    test_earmark_html_block_closing_line_keeps_inline_text_raw/1,
    test_earmark_html_block_fenced_code_text_inside_div/1,
    test_earmark_html_block_void_element_interrupts_paragraph/1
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
            test_earmark_comment_fenced_line_html_flow,
            test_earmark_comment_fenced_line_mdast_html,
            test_earmark_html_block_closing_line_keeps_inline_text_raw,
            test_earmark_html_block_fenced_code_text_inside_div,
            test_earmark_html_block_void_element_interrupts_paragraph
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

-spec test_earmark_comment_fenced_line_html_flow(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_comment_fenced_line_html_flow(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/comment_test.exs
    ?assertEqual(
        {ok, <<"<!-- Hello\n```elixir\n World --> garbish\n"/utf8>>},
        markdown:to_html_with_options(<<"<!-- Hello\n```elixir\n World --> garbish\n"/utf8>>, ?danger),
        "should keep a fence-looking line inside an HTML comment"
    ),
    ok.

-spec test_earmark_comment_fenced_line_mdast_html(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_comment_fenced_line_mdast_html(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/comment_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:html(#markdown_mdast_html{
                        value = <<"<!-- Hello\n```elixir\n World --> garbish">>,
                        position = {some, markdown_unist_position:new(1, 1, 0, 3, 19, 39)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 4, 1, 40)}
            })},
        markdown:to_mdast(
            <<"<!-- Hello\n```elixir\n World --> garbish\n"/utf8>>, markdown_parse_options:default()
        ),
        "should keep a fence-looking line as Mdast HTML comment content"
    ),
    ok.

-spec test_earmark_html_block_closing_line_keeps_inline_text_raw(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_earmark_html_block_closing_line_keeps_inline_text_raw(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser
    %% test/acceptance/ast/html/block/unannotated_block_test.exs
    ?assertEqual(
        {ok, <<"<div>\nline\n</div> _garbage_"/utf8>>},
        markdown:to_html_with_options(<<"<div>\nline\n</div> _garbage_"/utf8>>, ?danger),
        "should keep same-line text after a closing HTML block tag raw"
    ),
    ok.

-spec test_earmark_html_block_fenced_code_text_inside_div(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_html_block_fenced_code_text_inside_div(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser
    %% test/acceptance/ast/html/block/unannotated_block_test.exs
    ?assertEqual(
        {ok, <<"<div>\n```elixir\ndefmodule Mine do\n```\n</div>"/utf8>>},
        markdown:to_html_with_options(<<"<div>\n```elixir\ndefmodule Mine do\n```\n</div>"/utf8>>, ?danger),
        "should keep a fence-looking sequence as raw HTML block content"
    ),
    ok.

-spec test_earmark_html_block_void_element_interrupts_paragraph(Config) ->
    markdown_test:testcase()
when
    Config :: ct_suite:ct_config().
test_earmark_html_block_void_element_interrupts_paragraph(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser
    %% test/acceptance/ast/html/block/unannotated_block_test.exs
    ?assertEqual(
        {ok, <<"<p>alpha</p>\n<hr>beta"/utf8>>},
        markdown:to_html_with_options(<<"alpha\n<hr>beta"/utf8>>, ?danger),
        "should let a void HTML block line interrupt a paragraph"
    ),
    ok.
