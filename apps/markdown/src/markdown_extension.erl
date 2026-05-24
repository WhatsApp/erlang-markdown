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
-module(markdown_extension).
-moduledoc """
Behaviour for markdown extensions.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-oncall("whatsapp_clr").

%% Types
-type state() :: dynamic().
-type init_result() :: {ok, state()} | {error, dynamic()}.
-type constructs() :: markdown_construct_options:t() | markdown_construct_options:castable().
-type parser_hooks() :: [markdown_extension_parser:hook()].
-type html_hooks() :: [markdown_extension_html:hook()].
-type mdast_hooks() :: [markdown_extension_mdast:hook()].

-export_type([
    constructs/0,
    html_hooks/0,
    init_result/0,
    mdast_hooks/0,
    parser_hooks/0,
    state/0
]).

%% Behaviour callbacks
-callback id() -> module().
-callback init(Options :: map()) -> init_result().
-callback constructs(State :: state()) -> constructs().
-callback parser_hooks(State :: state()) -> parser_hooks().
-callback html_hooks(State :: state()) -> html_hooks().
-callback mdast_hooks(State :: state()) -> mdast_hooks().

-optional_callbacks([
    html_hooks/1,
    mdast_hooks/1,
    parser_hooks/1
]).
