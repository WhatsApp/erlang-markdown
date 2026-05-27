%%% % @format
%%%-----------------------------------------------------------------------------
%%% Copyright (c) Meta Platforms, Inc. and affiliates.
%%% Copyright (c) WhatsApp LLC
%%%
%%% This source code is licensed under the MIT license found in the
%%% LICENSE.md file in the root directory of this source tree.
%%%-----------------------------------------------------------------------------
-module(markdown_vec_spbt_SUITE).
-moduledoc """
Serial and Parallel Stateful Property-Based Test (SBPT) checking basic `markdown_vec` functionality.

These tests are broken down into several modules:

1. **Model:** deterministic data structure used to check the running system.
2. **StateM:** generator state machine that generates commands and state.
3. **Property-Based Test:** the actual test involving `?FORALL(...)`.
4. **Shim:** interface to commands that interact with the system.

- See `markdown_list_vec`
- See `markdown_vec_spbt_statem`
- See `markdown_vec_spbt_prop`
- See `markdown_vec_spbt_shim`
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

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
    prop_serial_statem/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        {group, default}
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        % ]},
        {default, [parallel], [
            prop_serial_statem
        ]}
    ].

-spec init_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:init_per_suite().
init_per_suite(Config) ->
    {ok, _} = application:ensure_all_started(markdown_test),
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

-spec prop_serial_statem(Config :: ct_suite:ct_config()) -> markdown_test:testcase().
prop_serial_statem(Config) ->
    markdown_proper:quickcheck(markdown_vec_spbt_prop:prop_serial_statem(Config), [
        verbose,
        {numtests, 100}
        % {max_shrinks, 10},
        % {numtests, 100}
    ]).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------
