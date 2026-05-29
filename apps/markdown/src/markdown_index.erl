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
-module(markdown_index).
-moduledoc """
A tokenizer range endpoint with byte-offset and virtual-space components.

Use `markdown_index:new/2` to create the `#markdown_index{}` records passed to
tokenizer APIs. The `offset` field identifies a byte in the source, and
`virtual` identifies a virtual step at that same byte.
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
    new/2
]).

%% Types
-doc "0-indexed integer representing a byte in a source file.".
-type offset() :: non_neg_integer().
-doc """
One place in a source file.
""".
-type t() :: #markdown_index{}.
-doc "0-indexed integer representing a virtual byte in a source file.".
-type virtual() :: non_neg_integer().

-export_type([
    offset/0,
    t/0,
    virtual/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Create a tokenizer range endpoint.

`Offset` and `Virtual` must both be non-negative integers.
""".
-spec new(Offset, Virtual) -> Point when
    Offset :: offset(), Virtual :: virtual(), Point :: t().
new(Offset, Virtual) when ?is_non_neg_integer(Offset) andalso ?is_non_neg_integer(Virtual) ->
    #markdown_index{offset = Offset, virtual = Virtual}.
