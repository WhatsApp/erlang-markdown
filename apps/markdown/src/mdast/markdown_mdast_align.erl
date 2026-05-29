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
-module(markdown_mdast_align).
-moduledoc """
GFM: alignment of phrasing content.

Used to align the contents of table cells within a table.

This module is the mdast-facing type surface for table alignment. The
underlying Erlang enum atoms are defined by `markdown_align_kind:t()`;
constructors live in `markdown_align_kind`.

The no-alignment value is the atom `none`. This module exposes that variant as
`nope/0` so it does not collide with Erlang's built-in `none()` type.

This type module does not perform JSON or external term conversion. If mdast
interchange codecs are added, conversion of `none` to or from null should live
at that codec boundary.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-06-26", modified => "2025-06-26"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

% -include_lib("markdown/include/markdown_mdast.hrl").

%% New API
-export([]).

%% Types
-doc """
Center alignment.

See the `center` value of the `text-align` CSS property.

```markdown
  | | aaa |
> | | :-: |
      ^^^
```
""".
-type center() :: center.
-doc """
GFM: alignment of phrasing content.

Used to align the contents of table cells within a table.

Alias for `markdown_align_kind:t()`, the underlying enum used by mdast table
alignment fields.
""".
-type kind() :: markdown_align_kind:t().
-doc """
Left alignment.

See the `left` value of the `text-align` CSS property.

```markdown
  | | aaa |
> | | :-- |
      ^^^
```
""".
-type left() :: left.
-doc """
No alignment.

Phrasing content is aligned as defined by the host environment.

Named `nope/0` in this module to avoid confusion with Erlang's built-in
`none()` type. Values of this type are represented by the `none` atom.

```markdown
  | | aaa |
> | | --- |
      ^^^
```
""".
-type nope() :: none.
-doc """
Right alignment.

See the `right` value of the `text-align` CSS property.

```markdown
  | | aaa |
> | | --: |
      ^^^
```
""".
-type right() :: right.

-export_type([
    center/0,
    kind/0,
    left/0,
    nope/0,
    right/0
]).

%% Macros
% -define(is_kind(X), ((X) =:= left orelse (X) =:= right orelse (X) =:= center orelse (X) =:= none)).

%%%=============================================================================
%%% API functions
%%%=============================================================================

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------
