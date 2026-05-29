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
-module(markdown_mdast_attribute).
-moduledoc """
HTML-compatible attribute attached to an Mdast block node.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-23", modified => "2026-05-23"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").

%% API
-export([
    new/2
]).

%% Types
-doc """
Name/value pair parsed from a kramdown-style inline attribute list.
""".
-type t() :: #markdown_mdast_attribute{}.

-export_type([
    t/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Construct an inline attribute list attribute.

`Name` and `Value` are UTF-8 binaries parsed by `markdown_attribute_list`.
These attributes are stored on Mdast nodes with `markdown_ial`; MDX JSX
attributes use `markdown_mdast_mdx_jsx_attribute` instead.
""".
-spec new(Name, Value) -> Attribute when
    Name :: binary(), Value :: binary(), Attribute :: t().
new(Name, Value) when is_binary(Name), is_binary(Value) ->
    #markdown_mdast_attribute{
        name = Name,
        value = Value
    }.
