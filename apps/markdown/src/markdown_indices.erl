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
-module(markdown_indices).
-moduledoc """
Start and end byte indices for a source range.

An index is a zero-based byte offset. Unlike `markdown_index:t()`, this record
does not carry virtual-space information, so it can only describe ranges that
exist in the source bytes.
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
A source range represented by start and end byte offsets.

Use `#markdown_indices.start` for the first byte offset and
`#markdown_indices.'end'` for the ending byte offset.
""".
-type t() :: #markdown_indices{}.

-export_type([
    offset/0,
    t/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Create a byte-index range.

`Start` and `End` must be non-negative byte offsets, and `Start` must be less
than or equal to `End`.
""".
-spec new(Start, End) -> Indices when
    Start :: offset(), End :: offset(), Indices :: t().
new(Start, End) when ?is_non_neg_integer(Start) andalso ?is_non_neg_integer(End) andalso Start =< End ->
    #markdown_indices{start = Start, 'end' = End}.
