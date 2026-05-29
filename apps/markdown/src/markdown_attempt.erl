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
-module(markdown_attempt).
-moduledoc """
How to handle [`markdown_state:ok()`][] or [`markdown_state:nok()`][].
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_util.hrl").

%% API
-export([
    new/4
]).
%% Kind API
-export([
    attempt/3,
    check/3
]).

%% Types

-doc "Different kinds of attempts.".
-type kind() ::
    %% Discard that was tokenized when unsuccessful.
    attempt
    %% Discard always.
    | check.

-doc """
How to handle [`markdown_state:ok()`][] or [`markdown_state:nok()`][].
""".
-type t() :: #markdown_attempt{}.

-export_type([
    kind/0,
    t/0
]).

%% Macros
-define(is_kind(X), ((X) =:= attempt orelse (X) =:= check)).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Construct a `#markdown_attempt{}` record.

`Ok` and `Nok` are tokenizer continuation states. `Kind` selects whether saved
progress is restored only when the attempt returns `nok` (`attempt`) or
regardless of the result (`check`). `OptionProgress` is the optional progress
snapshot prepared by `markdown_tokenizer:attempt/3` or
`markdown_tokenizer:check/3`.
""".
-spec new(Ok, Nok, Kind, OptionProgress) -> Attempt when
    Ok :: markdown_state:t(),
    Nok :: markdown_state:t(),
    Kind :: kind(),
    OptionProgress :: markdown_types:option(Progress),
    Progress :: markdown_progress:t(),
    Attempt :: t().
new(Ok, Nok, Kind, OptionProgress) when ?is_kind(Kind) andalso ?is_option_record(OptionProgress, markdown_progress) ->
    #markdown_attempt{ok = Ok, nok = Nok, kind = Kind, progress = OptionProgress}.

%%%=============================================================================
%%% Kind API functions
%%%=============================================================================

-doc """
Construct a `#markdown_attempt{}` record with kind `attempt`.

This function only builds the record. Use `markdown_tokenizer:attempt/3` to push
an attempt onto a tokenizer and prepare the optional progress snapshot.
""".
-spec attempt(Ok, Nok, OptionProgress) -> Attempt when
    Ok :: markdown_state:t(),
    Nok :: markdown_state:t(),
    OptionProgress :: markdown_types:option(Progress),
    Progress :: markdown_progress:t(),
    Attempt :: t().
attempt(Ok, Nok, OptionProgress) when ?is_option_record(OptionProgress, markdown_progress) ->
    #markdown_attempt{ok = Ok, nok = Nok, kind = ?FUNCTION_NAME, progress = OptionProgress}.

-doc """
Construct a `#markdown_attempt{}` record with kind `check`.

This function only builds the record. Use `markdown_tokenizer:check/3` to push a
check onto a tokenizer and prepare the progress snapshot restored after either
result.
""".
-spec check(Ok, Nok, OptionProgress) -> Attempt when
    Ok :: markdown_state:t(),
    Nok :: markdown_state:t(),
    OptionProgress :: markdown_types:option(Progress),
    Progress :: markdown_progress:t(),
    Attempt :: t().
check(Ok, Nok, OptionProgress) when ?is_option_record(OptionProgress, markdown_progress) ->
    #markdown_attempt{ok = Ok, nok = Nok, kind = ?FUNCTION_NAME, progress = OptionProgress}.
