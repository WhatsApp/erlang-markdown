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
-include_lib("markdown/include/markdown_unist.hrl").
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
    test_diagnostics_message_formatting_contracts/1,
    test_diagnostics_point_conversion_contracts/1,
    test_diagnostics_position_contracts/1,
    test_diagnostics_unist_and_place_formatting_contracts/1,
    test_attempt_constructor_preserves_public_fields/1,
    test_subresult_default_contract/1,
    test_event_core_names_preserve_fields/1,
    test_event_void_classification/1,
    test_mdx_expression_kind_accessors/1,
    test_option_contracts/1,
    test_space_or_tab_eol_after_first_contentful_state/1,
    test_util_char_formatting_contracts/1,
    test_tokenize_state_default_contract/1,
    test_unicode_conversion_contracts/1,
    test_unicode_conversion_error_messages/1,
    test_unicode_identifier_contracts/1,
    test_unicode_next_contracts/1,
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
            test_diagnostics_message_formatting_contracts,
            test_diagnostics_point_conversion_contracts,
            test_diagnostics_position_contracts,
            test_diagnostics_unist_and_place_formatting_contracts,
            test_attempt_constructor_preserves_public_fields,
            test_subresult_default_contract,
            test_event_core_names_preserve_fields,
            test_event_void_classification,
            test_mdx_expression_kind_accessors,
            test_option_contracts,
            test_space_or_tab_eol_after_first_contentful_state,
            test_util_char_formatting_contracts,
            test_tokenize_state_default_contract,
            test_unicode_conversion_contracts,
            test_unicode_conversion_error_messages,
            test_unicode_identifier_contracts,
            test_unicode_next_contracts,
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

-spec test_diagnostics_message_formatting_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_diagnostics_message_formatting_contracts(_Config) ->
    Point = markdown_unist_point:new(3, 9, 17),
    Place = markdown_place:point(Point),
    Message = markdown_message:new(
        {some, Place},
        <<"Unexpected marker">>,
        <<"unexpected-marker">>,
        <<"markdown">>
    ),
    ?assertEqual(
        #markdown_message{
            place = {some, Place},
            reason = <<"Unexpected marker">>,
            rule_id = <<"unexpected-marker">>,
            source = <<"markdown">>
        },
        Message,
        "should preserve diagnostic message fields"
    ),
    ?assertEqual(
        <<"3:9: Unexpected marker (markdown:unexpected-marker)">>,
        markdown_message:format(Message),
        "should include point line and column when a point place is present"
    ),
    RangePlace = markdown_place:position(markdown_unist_position:new(3, 9, 17, 4, 2, 23)),
    RangeMessage = markdown_message:new(
        {some, RangePlace},
        <<"Unexpected marker">>,
        <<"unexpected-marker">>,
        <<"markdown">>
    ),
    ?assertEqual(
        <<"3:9-4:2: Unexpected marker (markdown:unexpected-marker)">>,
        markdown_message:format(RangeMessage),
        "should include range start and end coordinates when a range place is present"
    ),
    ?assertEqual(
        <<"Missing label (markdown:missing-label)">>,
        markdown_message:format(markdown_message:new(none, <<"Missing label">>, <<"missing-label">>, <<"markdown">>)),
        "should omit location prefix when no place is present"
    ),
    ok.

-spec test_diagnostics_point_conversion_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_diagnostics_point_conversion_contracts(_Config) ->
    Point = markdown_point:new(2, 4, 12, 3),
    ?assertEqual(
        #markdown_index{offset = 12, virtual = 3},
        markdown_point:to_index(Point),
        "should convert parser points to byte/virtual indices"
    ),
    ?assertEqual(
        markdown_unist_point:new(2, 4, 12),
        markdown_point:to_unist(Point),
        "should convert parser points to unist points without virtual bytes"
    ),

    Shifted = markdown_point:shift_to(markdown_point:new(1, 1, 0, 0), <<"a\tbc">>, 4),
    ?assertEqual(
        markdown_point:new(1, 7, 4, 0),
        Shifted,
        "should advance columns through tabs using tab stops"
    ),
    ok.

-spec test_diagnostics_position_contracts(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_diagnostics_position_contracts(_Config) ->
    Start = markdown_point:new(2, 4, 10, 0),
    End = markdown_point:new(2, 9, 15, 0),
    Position = markdown_position:new(Start, End),
    ?assertEqual(
        Position,
        markdown_position:new(2, 4, 10, 2, 9, 15),
        "should build the same internal position from points or coordinates"
    ),
    ?assertEqual(
        <<"2:4-2:9 (10-15)">>,
        format_io(markdown_position:fmt(Position)),
        "should format internal positions as line/column and byte range"
    ),
    ?assertEqual(
        #markdown_indices{start = 10, 'end' = 15},
        markdown_position:to_indices(Position),
        "should expose the byte offsets as indices"
    ),

    ChildStart = markdown_point:new(2, 5, 11, 0),
    ChildEnd = markdown_point:new(2, 8, 14, 0),
    Events = markdown_vec:from_list([
        markdown_event:paragraph(enter, Start, none),
        markdown_event:emphasis(enter, ChildStart, none),
        markdown_event:emphasis(exit, ChildEnd, none),
        markdown_event:paragraph(exit, End, none)
    ]),
    ?assertEqual(
        markdown_position:new(ChildStart, ChildEnd),
        markdown_position:from_exit_event(Events, 2),
        "should find the matching enter event for a nested child exit"
    ),
    ?assertEqual(
        Position,
        markdown_position:from_exit_event(Events, 3),
        "should skip nested child events when locating the parent enter event"
    ),
    ok.

-spec test_diagnostics_unist_and_place_formatting_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_diagnostics_unist_and_place_formatting_contracts(_Config) ->
    Start = markdown_unist_point:new(4, 2, 20),
    End = markdown_unist_point:new(5, 7, 31),
    Position = markdown_unist_position:new(Start, End),
    ?assertEqual(#markdown_unist_point{line = 4, column = 2, offset = 20}, Start),
    ?assertEqual(Position, markdown_unist_position:new(4, 2, 20, 5, 7, 31)),
    ?assertEqual(
        <<"4:2 (20)">>,
        format_io(markdown_unist_point:fmt(Start)),
        "should format unist points as line/column and offset"
    ),
    ?assertEqual(
        <<"4:2-5:7 (20-31)">>,
        format_io(markdown_unist_position:fmt(Position)),
        "should format unist positions as start/end points"
    ),
    ?assertEqual(
        <<"4:2">>,
        format_io(markdown_place:fmt(markdown_place:point(Start))),
        "should format point places without offsets"
    ),
    ?assertEqual(
        <<"4:2-5:7">>,
        format_io(markdown_place:fmt(markdown_place:position(Position))),
        "should format position places as a start/end range without offsets"
    ),
    ok.

-spec test_attempt_constructor_preserves_public_fields(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_attempt_constructor_preserves_public_fields(_Config) ->
    Ok = markdown_state:ok(),
    Nok = markdown_state:nok(),
    Point = markdown_point:new(1, 2, 3, 0),
    Progress = markdown_progress:new(4, 5, {some, $a}, {some, $b}, Point),
    ?assertEqual(
        #markdown_attempt{ok = Ok, nok = Nok, kind = attempt, progress = {some, Progress}},
        markdown_attempt:new(Ok, Nok, attempt, {some, Progress}),
        "should preserve the public attempt constructor fields"
    ),
    ok.

-spec test_subresult_default_contract(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_subresult_default_contract(_Config) ->
    Subresult = markdown_subresult:default(),
    ?assertEqual(false, Subresult#markdown_subresult.done, "default subresults should not stop subtokenizing"),
    ?assertEqual(
        [],
        markdown_vec:to_list(Subresult#markdown_subresult.gfm_footnote_definitions),
        "default subresults should not carry GFM footnote definitions"
    ),
    ?assertEqual(
        [],
        markdown_vec:to_list(Subresult#markdown_subresult.definitions),
        "default subresults should not carry link definitions"
    ),
    ok.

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

-spec test_option_contracts(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_option_contracts(_Config) ->
    ?assertEqual(none, markdown_option:none()),
    ?assertEqual({some, value}, markdown_option:some(value)),
    ?assertEqual(
        none,
        markdown_option:map(none, fun(_Value) ->
            error(unexpected_option_mapping)
        end),
        "none should not call the mapper"
    ),
    ?assertEqual(
        {some, 6},
        markdown_option:map({some, 3}, fun(Value) ->
            Value * 2
        end),
        "some should map exactly the wrapped value"
    ),
    ok.

-spec test_space_or_tab_eol_after_first_contentful_state(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_space_or_tab_eol_after_first_contentful_state(_Config) ->
    TokenizeState1 = #markdown_tokenize_state{
        space_or_tab_eol_content = {some, string},
        space_or_tab_eol_connect = false,
        space_or_tab_eol_ok = false
    },
    Tokenizer0 = markdown_tokenizer:new(
        markdown_point:new(1, 1, 0, 0),
        markdown_parse_state:new(none, markdown_parse_options:default(), <<>>)
    ),
    Tokenizer1 = Tokenizer0#markdown_tokenizer{tokenize_state = TokenizeState1},
    {Tokenizer2, State} = markdown_construct_partial_space_or_tab_eol:after_first(Tokenizer1),
    TokenizeState2 = Tokenizer2#markdown_tokenizer.tokenize_state,
    ?assertEqual(
        markdown_state:retry(space_or_tab_eol_at_eol),
        State,
        "should continue to the optional line-ending state"
    ),
    ?assertEqual(
        true,
        TokenizeState2#markdown_tokenize_state.space_or_tab_eol_ok,
        "should mark the preceding whitespace as sufficient"
    ),
    ?assertEqual(
        true,
        TokenizeState2#markdown_tokenize_state.space_or_tab_eol_connect,
        "should keep contentful whitespace connected to following content events"
    ),
    ?assertEqual(
        {some, string},
        TokenizeState2#markdown_tokenize_state.space_or_tab_eol_content,
        "should leave content cleanup to the later at_eol state"
    ),
    ok.

-spec test_util_char_formatting_contracts(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_util_char_formatting_contracts(_Config) ->
    ?assertEqual(<<"`!` (U+0021)">>, markdown_util_char:format($!)),
    ?assertEqual(<<"`` ` `` (U+0060)">>, markdown_util_char:format($`)),
    ?assertEqual(<<"U+0020">>, markdown_util_char:format($\s)),
    ?assertEqual(<<"U+1F600">>, markdown_util_char:format(16#1F600)),
    ?assertEqual(<<"`!` (U+0021)">>, markdown_util_char:format_byte($!)),
    ?assertEqual(<<"end of file">>, markdown_util_char:format_opt(none)),
    ?assertEqual(<<"character `!` (U+0021)">>, markdown_util_char:format_opt({some, $!})),
    ?assertEqual(<<"end of file">>, markdown_util_char:format_byte_opt(none)),
    ?assertEqual(<<"byte `!` (U+0021)">>, markdown_util_char:format_byte_opt({some, $!})),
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

-spec test_unicode_conversion_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_conversion_contracts(_Config) ->
    ?assertEqual(#{ok => true}, markdown_types:dynamic_cast(#{ok => true})),

    Chardata = [<<"A"/utf8>>, [16#03B1], <<"z"/utf8>>],
    ?assertEqual(<<"Aαz"/utf8>>, markdown_types:unicode_binary(Chardata)),
    ?assertEqual([65, 16#03B1, 122], markdown_types:unicode_string(Chardata)),
    ?assertEqual(<<"ok�tail"/utf8>>, markdown_types:unicode_binary_lossy(<<"ok", 16#C2, "tail">>)),
    ?assertEqual(<<"ok�"/utf8>>, markdown_types:unicode_binary_lossy([<<"ok"/utf8>>, 16#110000])),
    ?assertEqual([$o, $k, 16#FFFD], markdown_types:unicode_string_lossy(<<"ok", 16#C2>>)),
    ?assertEqual([$o, $k, 16#FFFD], markdown_types:unicode_string_lossy(["ok", 16#110000])),
    ?assertEqual(
        [$o, $k, 16#FFFD, $t, $a, $i, $l],
        markdown_types:unicode_string_lossy(["ok", 16#110000, "tail"])
    ),
    ?assertEqual(3, markdown_types:unicode_length(<<"Aαz"/utf8>>)),
    ?assertEqual(3, markdown_types:unicode_length([65, 16#03B1, 122])),
    ?assertEqual(16#FFFFFFFFFFFFFFFF, markdown_types:usize_max()),
    ok.

-spec test_unicode_conversion_error_messages(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_conversion_error_messages(_Config) ->
    BinaryError = format_badarg(fun() ->
        markdown_types:unicode_binary([<<"ab"/utf8>>, 16#110000, <<"cd"/utf8>>])
    end),
    assert_error_message_prefix(<<"invalid Unicode chardata at position 2:">>, BinaryError),

    BinaryIncomplete = format_badarg(fun() ->
        markdown_types:unicode_binary(<<"ab", 16#C2>>)
    end),
    assert_error_message_prefix(<<"incomplete Unicode chardata at position 2:">>, BinaryIncomplete),

    StringInvalid = format_badarg(fun() ->
        markdown_types:unicode_string([<<"ab"/utf8>>, 16#110000])
    end),
    assert_error_message_prefix(<<"invalid Unicode chardata at position 2:">>, StringInvalid),

    StringError = format_badarg(fun() ->
        markdown_types:unicode_string(<<"ab", 16#C2>>)
    end),
    assert_error_message_prefix(<<"incomplete Unicode chardata at position 2:">>, StringError),

    LengthError = format_badarg(fun() ->
        markdown_types:unicode_length(<<"ab", 16#C2>>)
    end),
    assert_error_message_prefix(<<"invalid length calculation of Unicode chardata at position 2:">>, LengthError),

    ListLengthError = format_badarg(fun() ->
        markdown_types:unicode_length([$a, 16#110000])
    end),
    assert_error_message_prefix(<<"invalid length calculation of Unicode chardata at position 1:">>, ListLengthError),

    ?assertEqual(
        #{1 => unchanged},
        markdown_types:format_error(badarg, [{module, function, [], [{error_info, #{cause => #{1 => unchanged}}}]}]),
        "format_error/2 should leave unknown error descriptions unchanged"
    ),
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

-spec test_unicode_next_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_next_contracts(_Config) ->
    ?assertEqual({<<>>, {ok, none}}, markdown_types:unicode_next(<<>>)),
    ?assertEqual({[], {ok, none}}, markdown_types:unicode_next([])),
    ?assertEqual({<<"z"/utf8>>, {ok, {some, 16#03B1}}}, markdown_types:unicode_next(<<"αz"/utf8>>)),
    ?assertEqual({<<"x"/utf8>>, {ok, {some, 16#00A2}}}, markdown_types:unicode_next(<<16#C2, 16#A2, $x>>)),
    ?assertEqual({<<"x"/utf8>>, {error, {invalid_codepoint, 0}}}, markdown_types:unicode_next(<<16#C0, 16#80, $x>>)),
    ?assertEqual({<<"x"/utf8>>, {ok, {some, 16#20AC}}}, markdown_types:unicode_next(<<16#E2, 16#82, 16#AC, $x>>)),
    ?assertEqual(
        {<<"x"/utf8>>, {ok, {some, 16#1F600}}},
        markdown_types:unicode_next(<<16#F0, 16#9F, 16#98, 16#80, $x>>)
    ),
    ?assertEqual(
        {<<"x"/utf8>>, {error, {invalid_codepoint, 16#110000}}},
        markdown_types:unicode_next(<<16#F4, 16#90, 16#80, 16#80, $x>>)
    ),
    ?assertEqual(
        {[[16#03B1], <<"z"/utf8>>], {ok, {some, $A}}},
        markdown_types:unicode_next([<<"A"/utf8>>, [16#03B1], <<"z"/utf8>>])
    ),
    ?assertEqual(
        {[<<"tail"/utf8>>], {error, {invalid_codepoint, 16#110000}}},
        markdown_types:unicode_next([16#110000, <<"tail"/utf8>>])
    ),
    ?assertEqual(
        {<<"x"/utf8>>, {error, {invalid_codepoint, 16#D800}}}, markdown_types:unicode_next(<<16#ED, 16#A0, 16#80, $x>>)
    ),
    ?assertEqual(
        {<<"x"/utf8>>, {error, {unexpected_continuation_byte, 16#80}}}, markdown_types:unicode_next(<<16#80, $x>>)
    ),
    ?assertEqual({<<"x"/utf8>>, {error, {overlong_encoding, 1}}}, markdown_types:unicode_next(<<16#C0, $x>>)),
    ?assertEqual({<<"x"/utf8>>, {error, {overlong_encoding, 2}}}, markdown_types:unicode_next(<<16#E0, 16#80, $x>>)),
    ?assertEqual(
        {<<"x"/utf8>>, {error, {overlong_encoding, 3}}}, markdown_types:unicode_next(<<16#F0, 16#80, 16#80, $x>>)
    ),
    ?assertEqual({<<>>, {error, {incomplete_sequence, 2}}}, markdown_types:unicode_next(<<16#C2>>)),
    ?assertEqual({<<>>, {error, {incomplete_sequence, 3}}}, markdown_types:unicode_next(<<16#E2, 16#82>>)),
    ?assertEqual({<<>>, {error, {incomplete_sequence, 4}}}, markdown_types:unicode_next(<<16#F0>>)),
    ?assertEqual({<<>>, {error, {incomplete_sequence, 4}}}, markdown_types:unicode_next(<<16#F0, 16#9F>>)),
    ?assertEqual({<<>>, {error, {incomplete_sequence, 4}}}, markdown_types:unicode_next(<<16#F0, 16#9F, 16#98>>)),
    ?assertEqual({<<"x"/utf8>>, {error, {malformed_utf8_byte, 16#F8}}}, markdown_types:unicode_next(<<16#F8, $x>>)),
    ?assertEqual({[], {ok, {some, $A}}}, markdown_types:unicode_next([<<>>, $A])),
    ?assertEqual({[], {ok, {some, $A}}}, markdown_types:unicode_next([[], $A])),
    BinaryTail = [<<"A"/utf8>> | markdown_test:dynamic_cast(<<"tail"/utf8>>)],
    ?assertEqual({<<"tail"/utf8>>, {ok, {some, $A}}}, markdown_types:unicode_next(BinaryTail)),
    ?assertEqual(
        {[<<"B"/utf8>>, <<"tail"/utf8>>], {ok, {some, $A}}},
        markdown_types:unicode_next([<<"AB"/utf8>>, <<"tail"/utf8>>])
    ),
    ?assertEqual({[<<"tail"/utf8>>], {ok, {some, $A}}}, markdown_types:unicode_next([[$A], <<"tail"/utf8>>])),
    ?assertEqual({["B", <<"tail"/utf8>>], {ok, {some, $A}}}, markdown_types:unicode_next([[$A, $B], <<"tail"/utf8>>])),
    ?assertEqual({[$B], {ok, {some, $A}}}, markdown_types:unicode_next([$A, <<>>, $B])),
    ?assertEqual({[$B], {ok, {some, $A}}}, markdown_types:unicode_next([$A, [], $B])),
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

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec format_io({io:format(), [term()]}) -> binary().
format_io({Format, Data}) ->
    iolist_to_binary(io_lib:format(Format, Data)).

-spec format_badarg(fun(() -> term())) -> map().
format_badarg(Fun) ->
    try Fun() of
        Value ->
            ct:fail({expected_badarg, Value})
    catch
        error:badarg:Stack ->
            markdown_types:format_error(badarg, Stack)
    end.

-spec assert_error_message_prefix(binary(), map()) -> ok.
assert_error_message_prefix(Prefix, #{1 := Message}) ->
    case unicode:characters_to_binary(Message) of
        MessageBinary when is_binary(MessageBinary) ->
            ?assertMatch({0, _}, binary:match(MessageBinary, Prefix)),
            ok;
        Error ->
            ct:fail({invalid_error_message, Error})
    end.
