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
-module(markdown_low_level_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").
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
    test_event_core_names_preserve_fields/1,
    test_event_void_classification/1,
    test_mdx_expression_kind_accessors/1,
    test_tokenize_state_default_contract/1,
    test_unicode_identifier_contracts/1,
    test_unicode_punctuation_and_whitespace_contracts/1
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
            test_event_core_names_preserve_fields,
            test_event_void_classification,
            test_mdx_expression_kind_accessors,
            test_tokenize_state_default_contract,
            test_unicode_identifier_contracts,
            test_unicode_punctuation_and_whitespace_contracts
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

-spec test_event_core_names_preserve_fields(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_event_core_names_preserve_fields(_Config) ->
    Point = markdown_point:new(2, 4, 12, 0),
    Link = markdown_event_link:new({some, 1}, {some, 3}, text),
    Event = markdown_event:new(exit, paragraph, Point, {some, Link}),
    ?assertEqual(
        #markdown_event{kind = exit, name = paragraph, point = Point, link = {some, Link}},
        Event,
        "should preserve core event fields"
    ),
    ?assertEqual(
        #markdown_event{kind = enter, name = data, point = Point, link = none},
        markdown_event:data(enter, Point, none),
        "should construct named events through generated helpers"
    ),
    ok.

-spec test_event_void_classification(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_event_void_classification(_Config) ->
    Point = markdown_point:new(1, 1, 0, 0),
    ?assert(markdown_event:is_void(data), "data is a void content event"),
    ?assert(markdown_event:is_void(markdown_event:data(enter, Point, none)), "event records should classify by name"),
    ?assertNot(markdown_event:is_void(paragraph), "paragraph has enter and exit structure"),
    ?assertNot(
        markdown_event:is_void(markdown_event:paragraph(enter, Point, none)),
        "non-void event records should classify by name"
    ),
    ok.

-spec test_mdx_expression_kind_accessors(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_expression_kind_accessors(_Config) ->
    ?assertEqual(attribute_expression, markdown_mdx_expression_kind:attribute_expression()),
    ?assertEqual(attribute_value_expression, markdown_mdx_expression_kind:attribute_value_expression()),
    ?assertEqual(expression, markdown_mdx_expression_kind:expression()),
    ok.

-spec test_tokenize_state_default_contract(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_tokenize_state_default_contract(_Config) ->
    State = markdown_tokenize_state:default(),
    ?assertEqual(none, State#markdown_tokenize_state.document_child),
    ?assertEqual(0, State#markdown_tokenize_state.document_continued),
    ?assertEqual(none, State#markdown_tokenize_state.document_data_index),
    ?assertEqual(false, State#markdown_tokenize_state.document_lazy_accepting_before),
    ?assertEqual(none, State#markdown_tokenize_state.space_or_tab_content),
    ?assertEqual(space_or_tab, State#markdown_tokenize_state.space_or_tab_token),
    ?assertEqual(none, State#markdown_tokenize_state.mdx_last_parse_error),
    ?assertEqual(false, State#markdown_tokenize_state.connect),
    ?assertEqual(data, State#markdown_tokenize_state.token_1),
    ?assertEqual(data, State#markdown_tokenize_state.token_6),
    ok.

-spec test_unicode_identifier_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_identifier_contracts(_Config) ->
    ?assert(markdown_util_unicode:is_id_start($A)),
    ?assert(markdown_util_unicode:is_id_start($z)),
    ?assert(markdown_util_unicode:is_id_start(16#03B1), "Greek alpha should start identifiers"),
    ?assertNot(markdown_util_unicode:is_id_start($0), "digits should not start identifiers"),
    ?assertNot(markdown_util_unicode:is_id_start($_), "underscore should not start identifiers"),
    ?assertNot(markdown_util_unicode:is_id_start($-), "punctuation should not start identifiers"),

    ?assert(markdown_util_unicode:is_id_continue($0)),
    ?assert(markdown_util_unicode:is_id_continue($_)),
    ?assert(markdown_util_unicode:is_id_continue(16#0301), "combining acute accent should continue identifiers"),
    ?assertNot(markdown_util_unicode:is_id_continue($-), "hyphen should not continue identifiers"),
    ok.

-spec test_unicode_punctuation_and_whitespace_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_punctuation_and_whitespace_contracts(_Config) ->
    ?assert(markdown_util_unicode:is_punctuation($!)),
    ?assert(markdown_util_unicode:is_punctuation($.)),
    ?assert(markdown_util_unicode:is_punctuation(16#2014), "em dash should be Unicode punctuation"),
    ?assertNot(markdown_util_unicode:is_punctuation($A)),

    ?assert(markdown_util_unicode:is_whitespace($\s)),
    ?assert(markdown_util_unicode:is_whitespace($\t)),
    ?assert(markdown_util_unicode:is_whitespace($\n)),
    ?assert(markdown_util_unicode:is_whitespace(16#1680), "Ogham space mark should be Unicode whitespace"),
    ?assert(markdown_util_unicode:is_whitespace(16#3000), "ideographic space should be Unicode whitespace"),
    ?assertNot(markdown_util_unicode:is_whitespace($A)),
    ok.
