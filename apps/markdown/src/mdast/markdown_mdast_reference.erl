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
-module(markdown_mdast_reference).
-moduledoc """
Compile-time helper for media or link references.

The mdast compiler keeps this record on its media reference stack while it
decides whether the current image or link is a shortcut, collapsed, full, or
resource form.  `none` means the parsed media used a resource destination and
must not be emitted as a reference node.  `{some, Kind}` carries the
`reference_kind` used later by `markdown_mdast_node:link_reference/1` or
`markdown_mdast_node:image_reference/1`.

`identifier` is the normalized reference identifier as a UTF-8 binary. `label`
is the parsed label text as a UTF-8 binary.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").

%% New API
-export([
    default/0,
    new/3
]).

%% Types
-doc """
The reference is explicit, its identifier inferred from its content.
""".
-type collapsed() :: collapsed.
-doc """
The reference is explicit, its identifier explicitly set.
""".
-type full() :: full.
-doc """
Explicitness of a reference.
""".
-type kind() :: shortcut() | collapsed() | full().
-doc """
The reference is implicit, its identifier inferred from its content.
""".
-type shortcut() :: shortcut.
-doc """
Reference helper record used while compiling image and link media.

The `kind` field is `markdown_option:t(kind())`: `none` represents resource
media, and `{some, shortcut | collapsed | full}` represents reference media.
`identifier` stores the normalized identifier and `label` stores the parsed
label text, both as UTF-8 binaries.
""".
-type t() :: #markdown_mdast_reference{}.

-export_type([
    collapsed/0,
    full/0,
    kind/0,
    shortcut/0,
    t/0
]).

%% Macros
-define(is_kind(X), ((X) =:= shortcut orelse (X) =:= collapsed orelse (X) =:= full)).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Create the default reference helper.

Compilation starts by assuming a shortcut reference. Entering a resource changes
`kind` to `none`; entering an explicit reference changes it to `collapsed` or
`full` once the syntax is known.
""".
-spec default() -> Reference when Reference :: t().
default() ->
    #markdown_mdast_reference{
        kind = {some, shortcut},
        identifier = <<>>,
        label = <<>>
    }.

-doc """
Create a reference helper with explicit field values.

Use `none` for resource media that should become a normal link or image. Use
`{some, Kind}` for reference media, where `Kind` is copied to the resulting
link-reference or image-reference node. `Identifier` is the normalized
reference identifier and `Label` is the parsed label text.
""".
-spec new(OptionKind, Identifier, Label) -> Reference when
    OptionKind :: markdown_option:t(Kind), Kind :: kind(), Identifier :: binary(), Label :: binary(), Reference :: t().
new(OptionKind = none, Identifier, Label) when is_binary(Identifier) andalso is_binary(Label) ->
    #markdown_mdast_reference{
        kind = OptionKind,
        identifier = Identifier,
        label = Label
    };
new(OptionKind = {some, Kind}, Identifier, Label) when
    ?is_kind(Kind) andalso is_binary(Identifier) andalso is_binary(Label)
->
    #markdown_mdast_reference{
        kind = OptionKind,
        identifier = Identifier,
        label = Label
    }.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------
