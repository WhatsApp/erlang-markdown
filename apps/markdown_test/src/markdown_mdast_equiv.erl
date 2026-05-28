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
-module(markdown_mdast_equiv).
-moduledoc """
Comparison helpers for MDAST nodes.

Normalization currently preserves node content and annotations while clearing
source positions recursively. This supports test comparisons between generated
nodes and parser output whose positions depend on the source document.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    equivalent/2,
    normalize/1,
    positionless/1
]).

%%%=============================================================================
%%% API
%%%=============================================================================

-spec normalize(Node) -> NormalizedNode when
    Node :: markdown_mdast_node:t(),
    NormalizedNode :: markdown_mdast_node:t().
normalize(Node) ->
    {NodeWithNormalizedChildren, ok} = markdown_mdast_node:children_mut(Node, ok, fun normalize_children/2),
    markdown_mdast_node:position_set(NodeWithNormalizedChildren, none).

-spec equivalent(NodeA, NodeB) -> Equivalent when
    NodeA :: markdown_mdast_node:t(),
    NodeB :: markdown_mdast_node:t(),
    Equivalent :: boolean().
equivalent(NodeA, NodeB) ->
    normalize(NodeA) =:= normalize(NodeB).

-spec positionless(Node) -> Positionless when
    Node :: markdown_mdast_node:t(),
    Positionless :: boolean().
positionless(Node) ->
    markdown_mdast_node:position(Node) =:= none andalso children_positionless(Node).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec normalize_children(Children, AccIn) -> {NormalizedChildren, AccOut} when
    Children :: markdown_mdast_node:children(),
    NormalizedChildren :: markdown_mdast_node:children(),
    AccIn :: ok,
    AccOut :: ok.
normalize_children(Children, ok) ->
    NormalizedChildren = markdown_vec:map(Children, fun normalize_child/2),
    {NormalizedChildren, ok}.

-spec normalize_child(Index, Node) -> NormalizedNode when
    Index :: markdown_vec:index(),
    Node :: markdown_mdast_node:t(),
    NormalizedNode :: markdown_mdast_node:t().
normalize_child(_Index, Node) ->
    normalize(Node).

-spec children_positionless(Node) -> Positionless when
    Node :: markdown_mdast_node:t(),
    Positionless :: boolean().
children_positionless(Node) ->
    case markdown_mdast_node:children(Node) of
        {some, Children} ->
            lists:all(fun positionless/1, markdown_vec:to_list(Children));
        none ->
            true
    end.
