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
-module(markdown_event_SUITE).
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
    test_generated_constructors_preserve_fields/1,
    test_link_preservation/1,
    test_new_accepts_core_and_extension_names/1,
    test_void_classification_samples/1
]).

%% Types
-type generated_name_sample() ::
    data
    | line_ending
    | space_or_tab
    | mdx_expression_data
    | gfm_task_list_item_value_checked
    | paragraph
    | link
    | resource
    | mdx_jsx_flow_tag
    | gfm_table.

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
            test_generated_constructors_preserve_fields,
            test_link_preservation,
            test_new_accepts_core_and_extension_names,
            test_void_classification_samples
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

-spec test_generated_constructors_preserve_fields(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_generated_constructors_preserve_fields(_Config) ->
    Point = markdown_point:new(7, 3, 42, 0),
    Names = constructor_names(),
    ?assert(lists:member(paragraph, Names), "constructor sweep should include block event helpers"),
    ?assert(lists:member(data, Names), "constructor sweep should include void event helpers"),
    lists:foreach(
        fun(Name) ->
            assert_constructor(Name, enter, Point, none),
            assert_constructor(Name, exit, Point, none)
        end,
        Names
    ),
    ok.

-spec test_link_preservation(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_link_preservation(_Config) ->
    Point = markdown_point:new(2, 5, 9, 0),
    Link = markdown_event_link:new({some, 1}, {some, 7}, text),
    Event = markdown_event:link(enter, Point, {some, Link}),
    ?assertEqual(#markdown_event_link{previous = {some, 1}, next = {some, 7}, content = text}, Link),
    assert_event(Event, enter, link, Point, {some, Link}),
    ok.

-spec test_new_accepts_core_and_extension_names(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_new_accepts_core_and_extension_names(_Config) ->
    Point = markdown_point:new(1, 1, 0, 0),
    Core = markdown_event:new(enter, paragraph, Point, none),
    assert_event(Core, enter, paragraph, Point, none),

    ExtensionName = {extension, ?MODULE, custom},
    Extension = markdown_event:new(exit, ExtensionName, Point, none),
    assert_event(Extension, exit, ExtensionName, Point, none),
    ?assertNot(markdown_event:is_void(ExtensionName), "extension names should be non-void by default"),
    ?assertNot(markdown_event:is_void(Extension), "extension events should classify by name"),
    ok.

-spec test_void_classification_samples(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_void_classification_samples(_Config) ->
    Point = markdown_point:new(4, 2, 17, 0),
    lists:foreach(
        fun(Name) ->
            assert_void_classification(Name, true, Point)
        end,
        void_samples()
    ),
    lists:foreach(
        fun(Name) ->
            assert_void_classification(Name, false, Point)
        end,
        nonvoid_samples()
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec constructor_names() -> [atom()].
constructor_names() ->
    lists:sort([Name || {Name, 3} <- markdown_event:module_info(exports)]).

%% @private
-spec void_samples() -> [generated_name_sample()].
void_samples() ->
    [
        data,
        line_ending,
        space_or_tab,
        mdx_expression_data,
        gfm_task_list_item_value_checked
    ].

%% @private
-spec nonvoid_samples() -> [generated_name_sample()].
nonvoid_samples() ->
    [
        paragraph,
        link,
        resource,
        mdx_jsx_flow_tag,
        gfm_table
    ].

%% @private
-spec assert_constructor(Name, Kind, Point, OptionLink) -> ok when
    Name :: atom(),
    Kind :: markdown_event:kind(),
    Point :: markdown_point:t(),
    OptionLink :: markdown_types:option(markdown_event_link:t()).
assert_constructor(Name, Kind, Point, OptionLink) ->
    assert_event(call_constructor(Name, Kind, Point, OptionLink), Kind, Name, Point, OptionLink).

%% @private
-spec assert_void_classification(Name, Expected, Point) -> ok when
    Name :: generated_name_sample(),
    Expected :: boolean(),
    Point :: markdown_point:t().
assert_void_classification(Name, Expected, Point) ->
    Event = call_constructor(Name, enter, Point, none),
    ?assertEqual(Expected, markdown_event:is_void(Name), "name void classification should match the sample set"),
    ?assertEqual(Expected, markdown_event:is_void(Event), "event void classification should delegate to the name"),
    ok.

%% @private
-spec call_constructor(Name, Kind, Point, OptionLink) -> Event when
    Name :: atom(),
    Kind :: markdown_event:kind(),
    Point :: markdown_point:t(),
    OptionLink :: markdown_types:option(markdown_event_link:t()),
    Event :: markdown_event:t().
call_constructor(Name, Kind, Point, OptionLink) ->
    case markdown_test:dynamic_cast(erlang:apply(markdown_event, Name, [Kind, Point, OptionLink])) of
        Event = #markdown_event{} ->
            Event;
        Other ->
            ct:fail({expected_markdown_event, Name, Other})
    end.

%% @private
-spec assert_event(Event, ExpectedKind, ExpectedName, ExpectedPoint, ExpectedLink) -> ok when
    Event :: markdown_event:t(),
    ExpectedKind :: markdown_event:kind(),
    ExpectedName :: term(),
    ExpectedPoint :: markdown_point:t(),
    ExpectedLink :: markdown_types:option(markdown_event_link:t()).
assert_event(Event, ExpectedKind, ExpectedName, ExpectedPoint, ExpectedLink) ->
    ?assertEqual(ExpectedKind, Event#markdown_event.kind, "event kind should be preserved"),
    ?assertEqual(ExpectedName, Event#markdown_event.name, "event name should be preserved"),
    ?assertEqual(ExpectedPoint, Event#markdown_event.point, "event point should be preserved"),
    ?assertEqual(ExpectedLink, Event#markdown_event.link, "event link should be preserved"),
    ok.
