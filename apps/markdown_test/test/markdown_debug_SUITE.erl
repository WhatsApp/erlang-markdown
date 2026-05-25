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
-module(markdown_debug_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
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
    test_debug_type_record_reflection_contracts/1,
    test_rust_debug_string_contracts/1,
    test_walk_halt_contract/1,
    test_walk_structural_events/1,
    test_xform_contracts/1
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
            test_debug_type_record_reflection_contracts,
            test_rust_debug_string_contracts,
            test_walk_halt_contract,
            test_walk_structural_events,
            test_xform_contracts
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

-spec test_debug_type_record_reflection_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_debug_type_record_reflection_contracts(_Config) ->
    Names = record_names(),
    lists:foreach(
        fun(Name) ->
            Fields = markdown_debug_types:record_fields(Name),
            Size = markdown_debug_types:record_size(Name),
            RustName = markdown_debug_types:record_rust_name(Name),
            ?assertEqual(length(Fields), Size, "record size should match reflected field count"),
            ?assert(markdown_debug_types:is_record(Name, Size), "record name and size should be recognized"),
            ?assertNot(
                markdown_debug_types:is_record(Name, Size + 1),
                "record name with the wrong size should be rejected"
            ),
            ?assert(is_binary(RustName) andalso byte_size(RustName) > 0, "Rust record name should be printable")
        end,
        Names
    ),

    ?assertEqual([line, column, offset, virtual], markdown_debug_types:record_fields(markdown_point)),
    ?assertEqual(4, markdown_debug_types:record_size(markdown_point)),
    ?assertEqual(<<"Point">>, markdown_debug_types:record_rust_name(markdown_point)),
    ?assertEqual(<<"Event">>, markdown_debug_types:record_rust_name(markdown_event)),
    ?assertEqual(<<"Node">>, markdown_debug_types:record_rust_name(markdown_mdast_node)),
    ?assert(markdown_debug_types:is_rust_enum(markdown_mdast_node)),
    ?assertNot(markdown_debug_types:is_rust_enum(markdown_event)),
    ?assertNot(markdown_debug_types:is_record(not_a_record, 4)),
    ok.

-spec test_rust_debug_string_contracts(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_rust_debug_string_contracts(_Config) ->
    Point = markdown_point:new(1, 2, 3, 0),
    ?assertEqual(<<"AlphaBeta">>, rust_debug_binary(alpha_beta)),
    ?assertEqual(<<"[\n    A,\n    B,\n]">>, rust_debug_binary([a, b])),
    ?assertEqual(<<"(\n    A,\n    1,\n)">>, rust_debug_binary({a, 1})),
    ?assertEqual(<<"{\n    A: 1,\n    B: 2,\n}">>, rust_debug_binary(#{b => 2, a => 1})),
    ?assertEqual(
        <<"Point {\n    line: 1,\n    column: 2,\n    index: 3,\n    vs: 0,\n}">>,
        rust_debug_binary(Point)
    ),
    ?assertEqual(
        <<"Ok(\n    Point {\n        line: 1,\n        column: 2,\n        index: 3,\n        vs: 0,\n    },\n)">>,
        rust_debug_binary({ok, Point})
    ),
    ok.

-spec test_walk_halt_contract(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_walk_halt_contract(_Config) ->
    Fun = fun(Event, []) ->
        {halt, [Event]}
    end,
    ?assertEqual(
        {halt, [{proper_list_head, 2}]},
        markdown_debug:walk([a, b], [], Fun),
        "walk should stop immediately when the callback halts"
    ),
    ok.

-spec test_walk_structural_events(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_walk_structural_events(_Config) ->
    Point = markdown_point:new(1, 2, 3, 0),
    ?assertEqual([{term, 42}], walk_events(42)),
    ?assertEqual([none], walk_events(none)),
    ?assertEqual([{ok, Point}], walk_events({ok, Point})),
    ?assertEqual(
        [
            {proper_list_head, 2},
            {proper_list_elem, 1, a},
            {proper_list_elem, 2, b},
            {proper_list_tail, 3}
        ],
        walk_events([a, b])
    ),
    ?assertEqual(
        [
            improper_list_head,
            {improper_list_elem, 1, a},
            {improper_list_tail, 2, b}
        ],
        walk_events(improper_list())
    ),
    ?assertEqual(
        [
            {map_head, 2},
            {map_elem, 0, a, 1},
            {map_elem, 1, b, 2},
            {map_tail, 2}
        ],
        walk_events(#{b => 2, a => 1})
    ),
    ?assertEqual(
        [
            {tuple_head, 2},
            {tuple_elem, 1, a},
            {tuple_elem, 2, 1},
            {tuple_tail, 3}
        ],
        walk_events({a, 1})
    ),
    ?assertEqual(
        [
            {record_head, markdown_point, 4, [line, column, offset, virtual]},
            {record_elem, markdown_point, 2, line, 1},
            {record_elem, markdown_point, 3, column, 2},
            {record_elem, markdown_point, 4, offset, 3},
            {record_elem, markdown_point, 5, virtual, 0},
            {record_tail, markdown_point, 6}
        ],
        walk_events(Point)
    ),
    ok.

-spec test_xform_contracts(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_xform_contracts(_Config) ->
    Point = markdown_point:new(1, 2, 3, 0),
    ?assertEqual(
        {[alpha, beta], [
            {none, [a, b]},
            {{proper_list, 1}, a},
            {{proper_list, 2}, b}
        ]},
        xform_events([a, b])
    ),
    ?assertEqual(
        {#{alpha => 2}, [
            {none, #{a => 1}},
            {map_key, a},
            {{map_value, alpha}, 1}
        ]},
        xform_events(#{a => 1})
    ),
    ?assertEqual(
        {{alpha, 2}, [
            {none, {a, 1}},
            {{tuple, 1}, a},
            {{tuple, 2}, 1}
        ]},
        xform_events({a, 1})
    ),
    ?assertEqual(
        {Point#markdown_point{line = 2}, [
            {none, Point},
            {{record_tag, [line, column, offset, virtual]}, markdown_point},
            {{record_field, 2, line}, 1},
            {{record_field, 3, column}, 2},
            {{record_field, 4, offset}, 3},
            {{record_field, 5, virtual}, 0}
        ]},
        xform_events(Point)
    ),
    ?assertEqual(
        {2, [{{tuple, 9}, 1}]},
        xform_with_hint_events(1, {tuple, 9})
    ),
    ?assertEqual(
        {skipped, [root]},
        markdown_debug:xform({a, b}, [], fun skip_root/3),
        "skip should replace the current term without descending into children"
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec record_names() -> [markdown_debug_types:record_name()].
record_names() ->
    [
        array,
        markdown_attempt,
        markdown_construct_options,
        markdown_container,
        markdown_edit_map,
        markdown_event,
        markdown_event_link,
        markdown_html_media,
        markdown_index,
        markdown_indices,
        markdown_label_start,
        markdown_label,
        markdown_list_item,
        markdown_location,
        markdown_mdast_blockquote,
        markdown_mdast_emphasis,
        markdown_mdast_footnote_definition,
        markdown_mdast_footnote_reference,
        markdown_mdast_list,
        markdown_mdast_list_item,
        markdown_mdast_node,
        markdown_mdast_paragraph,
        markdown_mdast_reference,
        markdown_mdast_root,
        markdown_mdast_text,
        markdown_mdast_thematic_break,
        markdown_message,
        markdown_parse_options,
        markdown_parse_state,
        markdown_place,
        markdown_point,
        markdown_position,
        markdown_progress,
        markdown_sequence,
        markdown_slice,
        markdown_space_or_tab_options,
        markdown_subresult,
        markdown_tokenize_state,
        markdown_tokenizer,
        markdown_unist_point,
        markdown_unist_position,
        markdown_vec
    ].

%% @private
-spec rust_debug_binary(Term) -> Binary when Term :: term(), Binary :: binary().
rust_debug_binary(Term) ->
    chardata_to_binary(markdown_debug:rust_debug_string(Term)).

%% @private
-spec walk_events(Term) -> Events when Term :: term(), Events :: [markdown_debug:walk_event()].
walk_events(Term) ->
    {cont, Events} = markdown_debug:walk(Term, [], fun collect_walk_event/2),
    lists:reverse(Events).

%% @private
-spec improper_list() -> term().
improper_list() ->
    erlang:binary_to_term(<<131, 108, 0, 0, 0, 1, 119, 1, 97, 119, 1, 98>>).

%% @private
-spec collect_walk_event(Event, EventsIn) -> Result when
    Event :: markdown_debug:walk_event(),
    EventsIn :: [markdown_debug:walk_event()],
    Result :: markdown_debug:walk_result([markdown_debug:walk_event()]).
collect_walk_event(Event, Events) ->
    {cont, [Event | Events]}.

%% @private
-spec xform_events(Term) -> {Transformed, Events} when
    Term :: term(),
    Transformed :: term(),
    Events :: [{markdown_debug:xform_hint(), term()}].
xform_events(Term) ->
    {Transformed, Events} = markdown_debug:xform(Term, [], fun sample_xform/3),
    {Transformed, lists:reverse(Events)}.

%% @private
-spec xform_with_hint_events(Term, Hint) -> {Transformed, Events} when
    Term :: term(),
    Hint :: markdown_debug:xform_hint(),
    Transformed :: term(),
    Events :: [{markdown_debug:xform_hint(), term()}].
xform_with_hint_events(Term, Hint) ->
    {Transformed, Events} = markdown_debug:xform_with_hint(Term, Hint, [], fun sample_xform/3),
    {Transformed, lists:reverse(Events)}.

%% @private
-spec sample_xform(Term, Hint, Events) -> Result when
    Term :: term(),
    Hint :: markdown_debug:xform_hint(),
    Events :: [{markdown_debug:xform_hint(), term()}],
    Result :: markdown_debug:xform_result(term(), [{markdown_debug:xform_hint(), term()}]).
sample_xform(a, Hint, Events) ->
    {cont, alpha, [{Hint, a} | Events]};
sample_xform(b, Hint, Events) ->
    {cont, beta, [{Hint, b} | Events]};
sample_xform(1, Hint, Events) ->
    {cont, 2, [{Hint, 1} | Events]};
sample_xform(Term, Hint, Events) ->
    {cont, Term, [{Hint, Term} | Events]}.

%% @private
-spec skip_root(Term, Hint, Events) -> Result when
    Term :: term(),
    Hint :: markdown_debug:xform_hint(),
    Events :: [term()],
    Result :: markdown_debug:xform_result(term(), [term()]).
skip_root({a, b}, none, Events) ->
    {skip, skipped, [root | Events]};
skip_root(Term, Hint, Events) ->
    {cont, Term, [{Hint, Term} | Events]}.

%% @private
-spec chardata_to_binary(CharData) -> Binary when CharData :: unicode:chardata(), Binary :: binary().
chardata_to_binary(CharData) ->
    case unicode:characters_to_binary(CharData) of
        Binary when is_binary(Binary) ->
            Binary
    end.
