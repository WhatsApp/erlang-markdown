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
-module(markdown_vec_spbt_prop).
-moduledoc """
Common Test-facing PropEr property for the stateful `markdown_vec` contract.

This module generates serial `markdown_vec_spbt_statem` command sequences,
runs them against the list-backed model and `markdown_vec` implementation, and
reports the state-machine result through `markdown_proper`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-26", modified => "2026-05-26"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_serial_statem/1
]).

%% Macros
-define(STATEM, markdown_vec_spbt_statem).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-doc """
Generate and run a serial `markdown_vec_spbt_statem` command sequence.

The property reports the generated commands, final state, and run result using
the supplied Common Test configuration.
""".
-spec prop_serial_statem(ct_suite:ct_config()) -> proper:test().
prop_serial_statem(Config) ->
    ?FORALL(
        Commands,
        commands(?STATEM),
        begin
            RunResult = {_History, _State, _Result} = run_commands(?STATEM, Commands),
            markdown_proper:present_result(?MODULE, Commands, RunResult, Config)
        end
    ).
