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
-module(markdown_list_item).
-moduledoc """
Internal resolver state for adjacent markdown list items.

This module names the `#markdown_list_item{}` record used by
`markdown_construct_list_item:resolve/1` while it groups neighboring
`list_item` events into ordered and unordered list event spans. It is not the
mdast list item node type; mdast list items are represented by
`markdown_mdast_list_item:t()`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").

%% API
% -export([
% ]).

%% Types
-doc """
Resolver work item for a candidate list span.

The record stores the marker byte (`marker`), nesting balance (`balance`), and
start/end event indexes (`start` and `'end'`) used while resolving adjacent list
items.
""".
-type t() :: #markdown_list_item{}.

-export_type([
    t/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================
