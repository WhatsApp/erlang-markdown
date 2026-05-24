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
-module(markdown_extension_test_reject).
-moduledoc false.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").
-behaviour(markdown_extension).

%% API
-export([
    constructs/1,
    id/0,
    init/1
]).

-spec constructs(State) -> Constructs when
    State :: markdown_extension:state(),
    Constructs :: markdown_extension:constructs().
constructs(_State) ->
    #{}.

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(#{allow := true} = Options) ->
    {ok, Options};
init(_Options) ->
    {error, invalid_options}.
