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
-module(markdown_formatter_SUITE).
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
    test_do_action_ordering_contracts/1,
    test_env_contracts/1,
    test_io_device_output_contracts/1,
    test_string_output_contracts/1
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
            test_do_action_ordering_contracts,
            test_env_contracts,
            test_io_device_output_contracts,
            test_string_output_contracts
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

-spec test_do_action_ordering_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_do_action_ordering_contracts(_Config) ->
    Formatter0 = markdown_formatter:new_string(#{indent => 3}),
    Formatter1 = markdown_formatter:do(Formatter0, [
        {put, mode, active},
        {write, <<"start\n">>},
        shift_right,
        write_indent,
        {format, "~s", ["middle"]}
    ]),
    ?assertEqual(active, markdown_formatter:get(Formatter1, mode, missing)),

    Formatter2 = markdown_formatter:do(Formatter1, [
        shift_left,
        {write, <<"\n">>},
        write_indent,
        {write, <<"end">>},
        {erase, mode}
    ]),
    ?assertEqual(missing, markdown_formatter:get(Formatter2, mode, missing)),
    assert_string_output(<<"start\n   middle\nend">>, Formatter2),
    ok.

-spec test_env_contracts(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_env_contracts(_Config) ->
    Formatter0 = markdown_formatter:new_string(#{env => #{theme => dark}}),
    ?assertEqual(dark, markdown_formatter:get(Formatter0, theme, light)),
    ?assertEqual(missing, markdown_formatter:get(Formatter0, absent, missing)),

    Formatter1 = markdown_formatter:put(Formatter0, theme, light),
    Formatter2 = markdown_formatter:put(Formatter1, counter, 3),
    ?assertEqual(light, markdown_formatter:get(Formatter2, theme, missing)),
    ?assertEqual(3, markdown_formatter:get(Formatter2, counter, 0)),

    Formatter3 = markdown_formatter:erase(Formatter2, theme),
    Formatter4 = markdown_formatter:erase(Formatter3, absent),
    ?assertEqual(light, markdown_formatter:get(Formatter4, theme, light)),
    ?assertEqual(3, markdown_formatter:get(Formatter4, counter, 0)),
    ok.

-spec test_io_device_output_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_io_device_output_contracts(Config) ->
    Path = formatter_output_path(Config),
    {ok, IoDevice} = file:open(Path, [write, binary]),
    try
        Formatter0 = markdown_formatter:new_io_device(IoDevice, #{depth => 1, indent => 2}),
        Formatter1 = markdown_formatter:write(Formatter0, <<"line">>),
        Formatter2 = markdown_formatter:format(Formatter1, " ~s", ["one"]),
        Formatter3 = markdown_formatter:write(Formatter2, <<"\n">>),
        Formatter4 = markdown_formatter:shift_right(Formatter3),
        Formatter5 = markdown_formatter:write_indent(Formatter4),
        Formatter6 = markdown_formatter:write(Formatter5, <<"child">>),
        ?assertEqual(ok, markdown_formatter:finalize(Formatter6))
    after
        ok = file:close(IoDevice)
    end,
    ?assertEqual(<<"line one\n    child\n">>, read_file(Path)),
    ok.

-spec test_string_output_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_string_output_contracts(_Config) ->
    Formatter0 = markdown_formatter:new_string(#{depth => 1, indent => 2}),
    Formatter1 = markdown_formatter:write_indent(Formatter0),
    Formatter2 = markdown_formatter:write(Formatter1, <<"root">>),
    Formatter3 = markdown_formatter:format(Formatter2, " ~p", [1]),
    Formatter4 = markdown_formatter:write(Formatter3, <<"\n">>),
    Formatter5 = markdown_formatter:shift_right(Formatter4),
    Formatter6 = markdown_formatter:write_indent(Formatter5),
    Formatter7 = markdown_formatter:write(Formatter6, <<"child">>),
    Formatter8 = markdown_formatter:shift_left(Formatter7),
    Formatter9 = markdown_formatter:write(Formatter8, <<"\n">>),
    Formatter10 = markdown_formatter:write_indent(Formatter9),
    Formatter11 = markdown_formatter:write(Formatter10, <<"next">>),
    assert_string_output(<<"  root 1\n    child\n  next">>, Formatter11),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec assert_string_output(Expected, Formatter) -> ok when Expected :: binary(), Formatter :: markdown_formatter:t().
assert_string_output(Expected, Formatter) ->
    case markdown_formatter:finalize(Formatter) of
        Output when is_list(Output) ->
            ?assertEqual(Expected, chardata_to_binary(Output));
        ok ->
            ?assert(false, "string formatter should finalize to iodata")
    end.

%% @private
-spec chardata_to_binary(CharData) -> Binary when CharData :: unicode:chardata(), Binary :: binary().
chardata_to_binary(CharData) ->
    case unicode:characters_to_binary(CharData) of
        Binary when is_binary(Binary) ->
            Binary
    end.

%% @private
-spec formatter_output_path(Config) -> Path when Config :: ct_suite:ct_config(), Path :: file:filename().
formatter_output_path(Config) ->
    PrivDir = proplists:get_value(priv_dir, Config),
    Suffix = integer_to_list(erlang:unique_integer([positive])),
    filename:join(PrivDir, "formatter-" ++ Suffix ++ ".txt").

%% @private
-spec read_file(Path) -> Contents when Path :: file:filename(), Contents :: binary().
read_file(Path) ->
    {ok, Contents} = file:read_file(Path),
    Contents.
