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
-module(markdown_util_unicode_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("stdlib/include/assert.hrl").
-include_lib("proper/include/proper.hrl").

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
    test_unicode_ascii_classifier_properties/1,
    test_unicode_sample_contracts/1,
    test_unicode_wrapper_split_properties/1,
    test_unicode_bad_input_contracts/1
]).

-type classification_sample() :: {integer(), boolean(), boolean(), boolean(), boolean()}.
-type classifier_name() ::
    is_id_start
    | is_id_start_ascii
    | is_id_start_unicode
    | is_id_continue
    | is_id_continue_ascii
    | is_id_continue_unicode
    | is_punctuation
    | is_whitespace.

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
            test_unicode_ascii_classifier_properties,
            test_unicode_sample_contracts,
            test_unicode_wrapper_split_properties,
            test_unicode_bad_input_contracts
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

-spec test_unicode_ascii_classifier_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_ascii_classifier_properties(_Config) ->
    ?assertEqual(
        true,
        proper:quickcheck(
            prop_ascii_classifier_contracts(),
            [{numtests, 150}, {to_file, user}]
        )
    ),
    ok.

-spec test_unicode_sample_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_sample_contracts(_Config) ->
    lists:foreach(fun assert_classification/1, unicode_samples()),
    ok.

-spec test_unicode_wrapper_split_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_wrapper_split_properties(_Config) ->
    ?assertEqual(
        true,
        proper:quickcheck(
            prop_wrapper_split_contracts(),
            [{numtests, 150}, {to_file, user}]
        )
    ),
    ok.

-spec test_unicode_bad_input_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_unicode_bad_input_contracts(_Config) ->
    lists:foreach(fun assert_rejected/1, bad_values()),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec prop_ascii_classifier_contracts() -> proper:outer_test().
prop_ascii_classifier_contracts() ->
    ?FORALL(Char, range(0, 127), ascii_classifier_contracts(Char)).

-spec prop_wrapper_split_contracts() -> proper:outer_test().
prop_wrapper_split_contracts() ->
    ?FORALL(Char, bounded_codepoint(), wrapper_split_contracts(Char)).

-spec bounded_codepoint() -> proper_types:type().
bounded_codepoint() ->
    range(-16, 16#110010).

-spec ascii_classifier_contracts(Value) -> boolean() when Value :: term().
ascii_classifier_contracts(Value) when is_integer(Value) ->
    markdown_util_unicode:is_id_start_ascii(Value) =:= expected_ascii_id_start(Value) andalso
        markdown_util_unicode:is_id_start(Value) =:= expected_ascii_id_start(Value) andalso
        markdown_util_unicode:is_id_start_unicode(Value) =:= false andalso
        markdown_util_unicode:is_id_continue_ascii(Value) =:= expected_ascii_id_continue(Value) andalso
        markdown_util_unicode:is_id_continue(Value) =:= expected_ascii_id_continue(Value) andalso
        markdown_util_unicode:is_id_continue_unicode(Value) =:= false andalso
        markdown_util_unicode:is_punctuation(Value) =:= expected_ascii_punctuation(Value) andalso
        markdown_util_unicode:is_whitespace(Value) =:= expected_ascii_whitespace(Value);
ascii_classifier_contracts(_Value) ->
    false.

-spec wrapper_split_contracts(Value) -> boolean() when Value :: term().
wrapper_split_contracts(Value) when is_integer(Value) ->
    markdown_util_unicode:is_id_start(Value) =:=
        (markdown_util_unicode:is_id_start_ascii(Value) orelse markdown_util_unicode:is_id_start_unicode(Value)) andalso
        markdown_util_unicode:is_id_continue(Value) =:=
            (markdown_util_unicode:is_id_continue_ascii(Value) orelse
                markdown_util_unicode:is_id_continue_unicode(Value));
wrapper_split_contracts(_Value) ->
    false.

-spec unicode_samples() -> [classification_sample()].
unicode_samples() ->
    [
        {$A, true, true, false, false},
        {$z, true, true, false, false},
        {$0, false, true, false, false},
        {$_, false, true, true, false},
        {$!, false, false, true, false},
        {$\s, false, false, false, true},
        {$\t, false, false, false, true},
        {$\n, false, false, false, true},
        {$\r, false, false, false, true},
        {16#03B1, true, true, false, false},
        {16#05D0, true, true, false, false},
        {16#4E00, true, true, false, false},
        {16#0301, false, true, false, false},
        {16#200C, false, true, false, false},
        {16#200D, false, true, false, false},
        {16#2014, false, false, true, false},
        {16#3001, false, false, true, false},
        {16#1F600, false, false, true, false},
        {16#00A0, false, false, false, true},
        {16#1680, false, false, false, true},
        {16#2028, false, false, false, true},
        {16#2029, false, false, false, true},
        {16#202F, false, false, false, true},
        {16#3000, false, false, false, true},
        {127, false, false, false, false},
        {128, false, false, false, false},
        {16#10FFFF, false, false, false, false},
        {16#110000, false, false, false, false},
        {-1, false, false, false, false}
    ].

-spec assert_classification(Sample) -> ok when Sample :: classification_sample().
assert_classification({Code, Start, Continue, Punctuation, Whitespace}) ->
    ?assertEqual(Start, markdown_util_unicode:is_id_start(Code)),
    ?assertEqual(Continue, markdown_util_unicode:is_id_continue(Code)),
    ?assertEqual(Punctuation, markdown_util_unicode:is_punctuation(Code)),
    ?assertEqual(Whitespace, markdown_util_unicode:is_whitespace(Code)),
    ok.

-spec bad_values() -> [term()].
bad_values() ->
    [
        atom,
        <<"binary">>,
        [],
        {},
        {codepoint, 65},
        fun erlang:self/0
    ].

-spec assert_rejected(Value) -> ok when Value :: term().
assert_rejected(Value) ->
    lists:foreach(
        fun(Function) ->
            ?assertNot(call_classifier(Function, Value))
        end,
        classifier_names()
    ),
    ok.

-spec classifier_names() -> [classifier_name()].
classifier_names() ->
    [
        is_id_start,
        is_id_start_ascii,
        is_id_start_unicode,
        is_id_continue,
        is_id_continue_ascii,
        is_id_continue_unicode,
        is_punctuation,
        is_whitespace
    ].

-spec call_classifier(Function, Value) -> boolean() when
    Function :: classifier_name(), Value :: term().
call_classifier(Function, Value) ->
    case apply(markdown_util_unicode, Function, [Value]) of
        true -> true;
        false -> false
    end.

-spec expected_ascii_id_start(Value) -> boolean() when Value :: integer().
expected_ascii_id_start(Value) ->
    (Value >= $A andalso Value =< $Z) orelse
        (Value >= $a andalso Value =< $z).

-spec expected_ascii_id_continue(Value) -> boolean() when Value :: integer().
expected_ascii_id_continue(Value) ->
    expected_ascii_id_start(Value) orelse
        (Value >= $0 andalso Value =< $9) orelse
        Value =:= $_.

-spec expected_ascii_punctuation(Value) -> boolean() when Value :: integer().
expected_ascii_punctuation(Value) ->
    (Value >= $! andalso Value =< $/) orelse
        (Value >= $: andalso Value =< $@) orelse
        (Value >= $[ andalso Value =< $`) orelse
        (Value >= ${ andalso Value =< $~).

-spec expected_ascii_whitespace(Value) -> boolean() when Value :: integer().
expected_ascii_whitespace($\s) ->
    true;
expected_ascii_whitespace(Value) when Value >= 16#09 andalso Value =< 16#0D ->
    true;
expected_ascii_whitespace(_Value) ->
    false.
