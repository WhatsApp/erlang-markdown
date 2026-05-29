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
-module(markdown_ial).
-moduledoc """
Kramdown-style inline attribute list extension for Mdast nodes.

This extension enables the `attribute_list_flow` and `attribute_list_text`
constructs with empty options. Parsed attributes are not native Mdast node
fields; they are stored as node annotations under this module's key and exposed
through `attributes/1` and `attributes_set/2`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").
-behaviour(markdown_extension).

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

%% API
-export([
    attributes/1,
    attributes_set/2,
    constructs/1,
    id/0,
    init/1
]).

%% Types
-type attributes() :: markdown_vec:t(markdown_mdast_attribute:t()).

-export_type([
    attributes/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Return the parser constructs enabled by the inline attribute list extension.
""".
-spec constructs(State) -> Constructs when
    State :: markdown_extension:state(),
    Constructs :: markdown_extension:constructs().
constructs(_State) ->
    #{attribute_list_flow => true, attribute_list_text => true}.

-doc """
Return the extension identifier used for option wiring and annotations.
""".
-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-doc """
Initialize the extension.

Only an empty options map is accepted. Non-empty options return
`{error, invalid_options}`.
""".
-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) when map_size(Options) =:= 0 ->
    {ok, #{}};
init(_Options) ->
    {error, invalid_options}.

-doc """
Get inline attribute list attributes attached to an Mdast node.

Returns an empty vector when the node has no `markdown_ial` annotation.
""".
-spec attributes(Node) -> Attributes when Node :: markdown_mdast_node:t(), Attributes :: attributes().
attributes(Node = #markdown_mdast_node{}) ->
    case markdown_mdast_node:annotation_get(Node, ?MODULE) of
        {some, Attributes = #markdown_vec{}} ->
            Attributes;
        none ->
            markdown_vec:new()
    end.

-doc """
Attach inline attribute list attributes to an Mdast node.
""".
-spec attributes_set(Node, Attributes) -> Node when
    Node :: markdown_mdast_node:t(), Attributes :: attributes().
attributes_set(Node = #markdown_mdast_node{}, Attributes = #markdown_vec{}) ->
    markdown_mdast_node:annotation_put(Node, ?MODULE, Attributes).
