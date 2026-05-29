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
-module(markdown_mdast_attribute_value_expression).
-moduledoc """
MDX: JSX attribute value expression.

This record stores the expression part of an MDX JSX attribute value, without
the wrapping braces. Use `markdown_mdast_attribute_value:expression/1` to place
it in an attribute value.

```markdown
> | <a b={c} />
         ^^^
```
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

%% API
-export([
    new/2
]).

%% Types
-doc """
Attribute value expression record.

The `value` field is the expression source as a `binary()`. The `stops` field
contains `markdown_mdast_stop:t()` values for line-ending offsets inside the
expression source.
""".
-type t() :: #markdown_mdast_attribute_value_expression{}.

-export_type([
    t/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Create an attribute value expression.

`Value` is the expression source without the surrounding braces. `Stops`
contains line-ending offset metadata for `Value`.
""".
-spec new(Value, Stops) -> AttributeValueExpression when
    Value :: binary(), Stops :: markdown_vec:t(Stop), Stop :: markdown_mdast_stop:t(), AttributeValueExpression :: t().
new(Value, Stops = #markdown_vec{}) when is_binary(Value) ->
    #markdown_mdast_attribute_value_expression{
        value = Value,
        stops = Stops
    }.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------
