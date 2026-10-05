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
-module(markdown_parse_options).
-moduledoc """
Parser configuration for markdown input.

This module builds `markdown_parse_options:t()` records from records, maps, or
keyword lists. The preset constructors select the construct set used by the
parser:

- `commonmark/0` and `default/0` use CommonMark constructs.
- `gfm/0` enables GitHub Flavored Markdown constructs.
- `mdx/0` enables MDX constructs and disables markdown constructs that conflict
  with MDX syntax.

Use `new/1`, `new/2`, or the preset overlay functions when accepting external
configuration. They cast nested `constructs`, MDX parser callbacks, and
extension registries to the records used by the parser.

## Examples

```erlang
CommonMark = markdown_parse_options:default(),

GfmNoSingleTilde = markdown_parse_options:gfm(#{
    gfm_strikethrough_single_tilde => false
}),

Mdx = markdown_parse_options:mdx([
    {mdx_expression_parse, none},
    {mdx_esm_parse, none}
]),

CustomConstructs = markdown_parse_options:default(#{
    constructs => markdown_construct_options:gfm(#{
        code_indented => false
    })
}).
```
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").

%% API
-export([
    cast_boolean/1,
    cast_constructs/1,
    cast_constructs/2,
    cast_key_value/2,
    cast_key_value/3,
    cast_mdx_esm_parse/1,
    cast_mdx_esm_parse/2,
    cast_mdx_expression_parse/1,
    cast_mdx_expression_parse/2,
    commonmark/0,
    commonmark/1,
    default/0,
    default/1,
    gfm/0,
    gfm/1,
    mdx/0,
    mdx/1,
    new/1,
    new/2,
    put/3,
    put/4
]).

%% Types
-type castable() ::
    castable_keyword()
    | castable_map().
-type castable_keyword() :: [{key(), castable_value()}].
-type castable_map() :: #{key() => castable_value()}.
-type castable_value() ::
    value()
    | markdown_construct_options:castable()
    | markdown_extension_registry:castable().
-type config() :: #{extend := extend()}.
-type extend() :: commonmark | default | gfm | mdx | t().
-type key() ::
    constructs
    | gfm_strikethrough_single_tilde
    | math_text_single_dollar
    | mdx_expression_parse
    | mdx_esm_parse
    | extensions.
-type mdx_esm_parse() :: markdown_mdx:esm_parse().
-type mdx_expression_parse() :: markdown_mdx:expression_parse().
-type t() :: #markdown_parse_options{}.
-type value() ::
    markdown_construct_options:t()
    | boolean()
    | markdown_types:option(mdx_expression_parse())
    | markdown_types:option(mdx_esm_parse())
    | markdown_extension_registry:t().

-export_type([
    castable/0,
    castable_keyword/0,
    castable_map/0,
    castable_value/0,
    config/0,
    extend/0,
    key/0,
    mdx_esm_parse/0,
    mdx_expression_parse/0,
    t/0,
    value/0
]).

%% Macros
-define(DEFAULT_CONFIG, #{extend => default}).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Cast an Erlang boolean parse option value.
""".
-spec cast_boolean(From) -> To when From :: boolean(), To :: boolean().
cast_boolean(From) when is_boolean(From) ->
    To = From,
    To.

-doc """
Cast construct options with the default parse-option overlay.

Maps and keyword lists are passed to `markdown_construct_options:new/2`. If the
overlay extends an existing `markdown_parse_options:t()` record, construct
options are overlaid on that record's `constructs` field.
""".
-spec cast_constructs(From) -> To when
    From :: markdown_construct_options:t() | markdown_construct_options:castable(),
    To :: markdown_construct_options:t().
cast_constructs(From) ->
    cast_constructs(From, ?DEFAULT_CONFIG).

-doc """
Cast construct options with an explicit parse-option overlay configuration.
""".
-spec cast_constructs(From, Config) -> To when
    From :: markdown_construct_options:t() | markdown_construct_options:castable(),
    Config :: config(),
    To :: markdown_construct_options:t().
cast_constructs(From, Config) ->
    ConstructConfig =
        case Config of
            #{extend := #markdown_parse_options{constructs = Constructs}} -> Config#{extend := Constructs};
            _ -> Config
        end,
    To = markdown_construct_options:new(From, ConstructConfig),
    To.

-doc """
Cast one parse option key and value with the default overlay.
""".
-spec cast_key_value(key(), castable_value()) -> {key(), value()}.
cast_key_value(Key, Value) ->
    cast_key_value(Key, Value, ?DEFAULT_CONFIG).

-doc """
Cast one parse option key and value with an explicit overlay configuration.
""".
-spec cast_key_value(key(), castable_value(), config()) -> {key(), value()}.
cast_key_value(K = constructs, V, C) -> {K, cast_constructs(markdown_types:dynamic_cast(V), C)};
cast_key_value(K = gfm_strikethrough_single_tilde, V, _C) -> {K, cast_boolean(markdown_types:dynamic_cast(V))};
cast_key_value(K = math_text_single_dollar, V, _C) -> {K, cast_boolean(markdown_types:dynamic_cast(V))};
cast_key_value(K = mdx_expression_parse, V, C) -> {K, cast_mdx_expression_parse(markdown_types:dynamic_cast(V), C)};
cast_key_value(K = mdx_esm_parse, V, C) -> {K, cast_mdx_esm_parse(markdown_types:dynamic_cast(V), C)};
cast_key_value(K = extensions, V, _C) -> {K, cast_extensions(V)}.

-doc """
Cast an optional MDX ESM parser callback.

Use `none` to leave ESM syntax unparsed, or `{some, Fun}` where `Fun` accepts
one argument.
""".
-spec cast_mdx_esm_parse(markdown_types:option(From)) -> markdown_types:option(To) when
    From :: mdx_esm_parse(), To :: mdx_esm_parse().
cast_mdx_esm_parse(OptionFrom) ->
    cast_mdx_esm_parse(OptionFrom, ?DEFAULT_CONFIG).

-doc """
Cast an optional MDX ESM parser callback with an explicit overlay configuration.
""".
-spec cast_mdx_esm_parse(markdown_types:option(From), config()) -> markdown_types:option(To) when
    From :: mdx_esm_parse(), To :: mdx_esm_parse().
cast_mdx_esm_parse(none, _Config) ->
    none;
cast_mdx_esm_parse({some, From}, _Config) when is_function(From, 1) ->
    To = From,
    {some, To}.

-doc """
Cast an optional MDX expression parser callback.

Use `none` to leave expressions unparsed, or `{some, Fun}` where `Fun` accepts
two arguments.
""".
-spec cast_mdx_expression_parse(markdown_types:option(From)) -> markdown_types:option(To) when
    From :: mdx_expression_parse(), To :: mdx_expression_parse().
cast_mdx_expression_parse(OptionFrom) ->
    cast_mdx_expression_parse(OptionFrom, ?DEFAULT_CONFIG).

-doc """
Cast an optional MDX expression parser callback with an explicit overlay
configuration.
""".
-spec cast_mdx_expression_parse(markdown_types:option(From), config()) -> markdown_types:option(To) when
    From :: mdx_expression_parse(), To :: mdx_expression_parse().
cast_mdx_expression_parse(none, _Config) ->
    none;
cast_mdx_expression_parse({some, From}, _Config) when is_function(From, 2) ->
    To = From,
    {some, To}.

-doc """
Create CommonMark parse options.

This preset enables CommonMark constructs, keeps single-tilde strikethrough and
single-dollar math flags at their permissive defaults, disables MDX parser
callbacks, and starts with an empty extension registry.
""".
-spec commonmark() -> ParseOpts when ParseOpts :: t().
commonmark() ->
    #markdown_parse_options{
        constructs = markdown_construct_options:commonmark(),
        gfm_strikethrough_single_tilde = true,
        math_text_single_dollar = true,
        mdx_expression_parse = none,
        mdx_esm_parse = none,
        extensions = markdown_extension_registry:default()
    }.

-doc """
Create CommonMark parse options and overlay castable options.
""".
-spec commonmark(Castable) -> ParseOpts when ParseOpts :: t(), Castable :: castable().
commonmark(Castable) ->
    new(Castable, #{extend => commonmark}).

-compile({inline, [default/0]}).
-doc """
Create the default parse options.

The default parse preset is currently the CommonMark preset.
""".
-spec default() -> ParseOpts when ParseOpts :: t().
default() ->
    commonmark().

-doc """
Create default parse options and overlay castable options.
""".
-spec default(Castable) -> ParseOpts when ParseOpts :: t(), Castable :: castable().
default(Castable) ->
    new(Castable, #{extend => default}).

-doc """
Create GitHub Flavored Markdown parse options.

This preset uses `markdown_construct_options:gfm/0` and leaves MDX parser
callbacks disabled.
""".
-spec gfm() -> ParseOpts when ParseOpts :: t().
gfm() ->
    #markdown_parse_options{
        constructs = markdown_construct_options:gfm(),
        gfm_strikethrough_single_tilde = true,
        math_text_single_dollar = true,
        mdx_expression_parse = none,
        mdx_esm_parse = none,
        extensions = markdown_extension_registry:default()
    }.

-doc """
Create GitHub Flavored Markdown parse options and overlay castable options.
""".
-spec gfm(Castable) -> ParseOpts when ParseOpts :: t(), Castable :: castable().
gfm(Castable) ->
    new(Castable, #{extend => gfm}).

-doc """
Create MDX parse options.

This preset uses `markdown_construct_options:mdx/0`, which enables MDX
constructs and disables markdown constructs that conflict with MDX syntax. MDX
parser callbacks still default to `none`; pass `{some, Fun}` for
`mdx_expression_parse` or `mdx_esm_parse` when producing an mdast that should
include parsed JavaScript-like subtrees.
""".
-spec mdx() -> ParseOpts when ParseOpts :: t().
mdx() ->
    #markdown_parse_options{
        constructs = markdown_construct_options:mdx(),
        gfm_strikethrough_single_tilde = true,
        math_text_single_dollar = true,
        mdx_expression_parse = none,
        mdx_esm_parse = none,
        extensions = markdown_extension_registry:default()
    }.

-doc """
Create MDX parse options and overlay castable options.
""".
-spec mdx(Castable) -> ParseOpts when ParseOpts :: t(), Castable :: castable().
mdx(Castable) ->
    new(Castable, #{extend => mdx}).

-doc """
Return a parse options record from a record, map, or keyword list.

Maps and keyword lists are applied over `default/0`. Nested `constructs` values
are cast with `markdown_construct_options:new/2`. `extensions` values are cast
to a registry and merged into `constructs` before the record is returned.
""".
-spec new(ParseOpts | Castable) -> ParseOpts when ParseOpts :: t(), Castable :: castable().
new(ParseOpts = #markdown_parse_options{}) ->
    ParseOpts;
new(Castable) ->
    new(Castable, ?DEFAULT_CONFIG).

-doc """
Return a parse options record with an explicit base preset or record.

`Config` chooses the base through the `extend` key: `commonmark`, `default`,
`gfm`, `mdx`, or an existing `markdown_parse_options:t()` record. Use this when
an overlay should build on a preset other than `default/0`.
""".
-spec new(ParseOpts | Castable, Config) -> ParseOpts when ParseOpts :: t(), Castable :: castable(), Config :: config().
new(ParseOpts = #markdown_parse_options{}, _Config) ->
    ParseOpts;
new(Castable, Config = #{extend := Extend}) ->
    ParseOpts =
        case Extend of
            #markdown_parse_options{} ->
                Extend;
            commonmark ->
                commonmark();
            default ->
                default();
            gfm ->
                gfm();
            mdx ->
                mdx()
        end,
    case Castable of
        _Keyword = [] ->
            ParseOpts;
        Keyword = [{_, _} | _] ->
            {ParseOpts2, Config} = lists:foldl(
                fun cast_from_keyword_fold/2, {ParseOpts, Config}, markdown_types:dynamic_cast(Keyword)
            ),
            apply_extensions(ParseOpts2);
        Map when is_map(Map) ->
            {ParseOpts2, Config} = maps:fold(
                fun cast_from_maps_fold/3, {ParseOpts, Config}, markdown_types:dynamic_cast(Map)
            ),
            apply_extensions(ParseOpts2);
        _ ->
            erlang:error(badarg, [Castable, Config])
    end.

-doc """
Set one parse option on an existing record.

Setting `extensions` casts the value and immediately merges extension-provided
construct changes into the returned record.
""".
-spec put(ParseOpts, Key, Value) -> ParseOpts when
    ParseOpts :: t(), Key :: key(), Value :: castable_value().
put(ParseOpts = #markdown_parse_options{}, Key, Value) ->
    put(ParseOpts, Key, Value, ?DEFAULT_CONFIG).

-doc """
Set one parse option on an existing record with an explicit overlay
configuration.
""".
-spec put(ParseOpts, Key, Value, Config) -> ParseOpts when
    ParseOpts :: t(), Key :: key(), Value :: castable_value(), Config :: config().
put(ParseOpts = #markdown_parse_options{}, extensions, Value, _Config) ->
    apply_extensions(ParseOpts#markdown_parse_options{extensions = cast_extensions(Value)});
put(ParseOpts = #markdown_parse_options{}, Key, Value, Config) ->
    {CastKey, CastValue} = cast_key_value(Key, Value, Config),
    Index = key_to_index(CastKey),
    #markdown_parse_options{} = setelement(Index, ParseOpts, CastValue).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec cast_from_keyword_fold({Key, Value}, {ParseOpts, Config}) -> {ParseOpts, Config} when
    Key :: key(), Value :: castable_value(), ParseOpts :: t(), Config :: config().
cast_from_keyword_fold({Key, Value}, {ParseOpts, Config}) ->
    ParseOpts2 = put(ParseOpts, Key, Value, Config),
    {ParseOpts2, Config}.

-spec cast_from_maps_fold(Key, Value, {ParseOpts, Config}) -> {ParseOpts, Config} when
    Key :: key(), Value :: castable_value(), ParseOpts :: t(), Config :: config().
cast_from_maps_fold(Key, Value, {ParseOpts, Config}) ->
    ParseOpts2 = put(ParseOpts, Key, Value, Config),
    {ParseOpts2, Config}.

-compile({inline, [key_to_index/1]}).
-spec key_to_index(Key) -> Index when Key :: key(), Index :: pos_integer().
key_to_index(constructs) -> #markdown_parse_options.constructs;
key_to_index(gfm_strikethrough_single_tilde) -> #markdown_parse_options.gfm_strikethrough_single_tilde;
key_to_index(math_text_single_dollar) -> #markdown_parse_options.math_text_single_dollar;
key_to_index(mdx_expression_parse) -> #markdown_parse_options.mdx_expression_parse;
key_to_index(mdx_esm_parse) -> #markdown_parse_options.mdx_esm_parse.

-spec apply_extensions(ParseOpts) -> ParseOpts when ParseOpts :: t().
apply_extensions(
    ParseOpts = #markdown_parse_options{constructs = Constructs, extensions = Extensions}
) ->
    ParseOpts#markdown_parse_options{
        constructs = markdown_extension_registry:merge_constructs(Constructs, Extensions)
    }.

-spec cast_extensions(Value) -> Extensions when
    Value :: dynamic(), Extensions :: markdown_extension_registry:t().
cast_extensions(Value) ->
    markdown_extension_registry:new(markdown_types:dynamic_cast(Value)).
