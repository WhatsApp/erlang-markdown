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
-module(markdown_tokenize_state).
-moduledoc """
Shared scratch state used while tokenizing markdown.

This module wraps the `#markdown_tokenize_state{}` record used by
`markdown_tokenizer`. The record holds temporary state that is reused by
document, whitespace, label, definition, MDX, and construct tokenizers while
they scan input and emit events.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").

%% API
-export([
    default/0
]).

%% Types

-doc """
Shared tokenizer scratch-state record.

Fields are updated by tokenizer state machines as they parse a document. Use
`default/0` when constructing a fresh tokenizer state instead of depending on
individual record defaults at call sites.
""".
-type t() :: #markdown_tokenize_state{}.

-export_type([
    t/0
]).

%% Macros

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Return a fresh tokenizer scratch-state record.

All counters, markers, option fields, event-name slots, and vectors start with
their record defaults, making the value suitable for a new tokenizer.
""".
-spec default() -> TokenizeState when TokenizeState :: t().
default() ->
    #markdown_tokenize_state{}.
