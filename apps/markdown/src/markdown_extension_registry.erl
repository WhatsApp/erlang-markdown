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
-module(markdown_extension_registry).
-moduledoc """
Normalized markdown extension registry.

The registry stores initialized extension modules in the order supplied by the
caller. Each entry is a module implementing the `markdown_extension` behaviour,
plus the state returned from `markdown_extension:init/1`.

`markdown_extension:constructs/1` is required and is used to extend parser
construct options. `markdown_extension:parser_hooks/1`,
`markdown_extension:html_hooks/1`, and `markdown_extension:mdast_hooks/1` are
optional callbacks; missing hook callbacks are treated as empty hook lists.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    default/0,
    html_hooks/1,
    mdast_hooks/1,
    merge_constructs/2,
    modules/1,
    new/1,
    parser_hooks/1
]).

%% Types
-record(markdown_extension_entry, {
    module :: module(),
    id :: module(),
    state :: markdown_extension:state()
}).

-record(markdown_extension_registry, {
    entries = [] :: [entry()]
}).

-type castable() :: t() | [castable_entry()].
-type castable_entry() :: module() | {module(), map()}.
-type entry() :: #markdown_extension_entry{}.
-type t() :: #markdown_extension_registry{}.

-export_type([
    castable/0,
    castable_entry/0,
    entry/0,
    t/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-compile({inline, [default/0]}).
-doc """
Return an empty extension registry.
""".
-spec default() -> Registry when Registry :: t().
default() ->
    #markdown_extension_registry{}.

-doc """
Apply extension construct options to an existing construct option record.

Extension modules are called in registry order. Each extension receives the
state returned by its `markdown_extension:init/1` callback, and each merged
construct option record becomes the base for the next extension.
""".
-spec merge_constructs(Constructs, Registry) -> Constructs when
    Constructs :: markdown_construct_options:t(), Registry :: t().
merge_constructs(Constructs, #markdown_extension_registry{entries = Entries}) ->
    lists:foldl(fun merge_constructs_fold/2, Constructs, Entries).

-doc """
Return HTML hooks exported by registered extensions.

Hooks are concatenated in registry order. Extensions that do not export
`markdown_extension:html_hooks/1` contribute no hooks.
""".
-spec html_hooks(Registry) -> Hooks when Registry :: t(), Hooks :: [markdown_extension_html:hook()].
html_hooks(#markdown_extension_registry{entries = Entries}) ->
    lists:append([html_hooks_entry(Entry) || Entry <- Entries]).

-doc """
Return Mdast hooks exported by registered extensions.

Hooks are concatenated in registry order. Extensions that do not export
`markdown_extension:mdast_hooks/1` contribute no hooks.
""".
-spec mdast_hooks(Registry) -> Hooks when Registry :: t(), Hooks :: [markdown_extension_mdast:hook()].
mdast_hooks(#markdown_extension_registry{entries = Entries}) ->
    lists:append([mdast_hooks_entry(Entry) || Entry <- Entries]).

-doc """
Return registered extension modules in registry order.
""".
-spec modules(Registry) -> Modules when Registry :: t(), Modules :: [module()].
modules(#markdown_extension_registry{entries = Entries}) ->
    [Module || #markdown_extension_entry{module = Module} <- Entries].

-doc """
Normalize extension configuration into a registry.

Accepted entries are `Module` and `{Module, Options}`. A bare module is
equivalent to `{Module, #{}}`. Each module must implement
`markdown_extension:id/0`, `markdown_extension:init/1`, and
`markdown_extension:constructs/1`; optional hook callbacks are discovered when
hooks are collected.

Duplicate modules are rejected with `erlang:error(badarg, [Entry])`, where
`Entry` is the duplicate input entry. If `Module:init(Options)` returns
`{error, Reason}`, the reason is not exposed and the registry raises
`erlang:error(badarg, [{Module, Options}])`.
""".
-spec new(Castable | Registry) -> Registry when Castable :: castable(), Registry :: t().
new(Registry = #markdown_extension_registry{}) ->
    Registry;
new(Castable) when is_list(Castable) ->
    Entries = new_entries(Castable),
    #markdown_extension_registry{entries = Entries}.

-doc """
Return parser hooks exported by registered extensions.

Hooks are concatenated in registry order. Extensions that do not export
`markdown_extension:parser_hooks/1` contribute no hooks.
""".
-spec parser_hooks(Registry) -> Hooks when Registry :: t(), Hooks :: [markdown_extension_parser:hook()].
parser_hooks(#markdown_extension_registry{entries = Entries}) ->
    lists:append([parser_hooks_entry(Entry) || Entry <- Entries]).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec html_hooks_entry(Entry) -> Hooks when Entry :: entry(), Hooks :: [markdown_extension_html:hook()].
html_hooks_entry(#markdown_extension_entry{module = Module, state = State}) ->
    case erlang:function_exported(Module, html_hooks, 1) of
        true ->
            Module:html_hooks(State);
        false ->
            []
    end.

-spec mdast_hooks_entry(Entry) -> Hooks when Entry :: entry(), Hooks :: [markdown_extension_mdast:hook()].
mdast_hooks_entry(#markdown_extension_entry{module = Module, state = State}) ->
    case erlang:function_exported(Module, mdast_hooks, 1) of
        true ->
            Module:mdast_hooks(State);
        false ->
            []
    end.

-spec merge_constructs_fold(Entry, Constructs) -> Constructs when
    Entry :: entry(), Constructs :: markdown_construct_options:t().
merge_constructs_fold(
    #markdown_extension_entry{module = Module, state = State},
    Constructs
) ->
    markdown_construct_options:new(Module:constructs(State), #{extend => Constructs}).

-spec new_entries(CastableEntries) -> Entries when CastableEntries :: [castable_entry()], Entries :: [entry()].
new_entries(CastableEntries) ->
    {Entries, _Seen} = lists:foldl(fun new_entries_fold/2, {[], #{}}, CastableEntries),
    lists:reverse(Entries).

-spec new_entries_fold(CastableEntry, {Entries, Seen}) -> {Entries, Seen} when
    CastableEntry :: castable_entry(),
    Entries :: [entry()],
    Seen :: #{module() => true}.
new_entries_fold(CastableEntry, {Entries, Seen}) ->
    Entry = normalize_entry(CastableEntry),
    Module = Entry#markdown_extension_entry.module,
    case Seen of
        #{Module := true} ->
            erlang:error(badarg, [CastableEntry]);
        #{} ->
            {[Entry | Entries], Seen#{Module => true}}
    end.

-spec normalize_entry(CastableEntry) -> Entry when CastableEntry :: castable_entry(), Entry :: entry().
normalize_entry(Module) when is_atom(Module) ->
    normalize_entry(Module, #{});
normalize_entry({Module, Options}) when is_atom(Module), is_map(Options) ->
    normalize_entry(Module, Options).

-spec normalize_entry(Module, Options) -> Entry when Module :: module(), Options :: map(), Entry :: entry().
normalize_entry(Module, Options) ->
    Id = Module:id(),
    case Module:init(Options) of
        {ok, State} ->
            #markdown_extension_entry{module = Module, id = Id, state = State};
        {error, _Reason} ->
            erlang:error(badarg, [{Module, Options}])
    end.

-spec parser_hooks_entry(Entry) -> Hooks when Entry :: entry(), Hooks :: [markdown_extension_parser:hook()].
parser_hooks_entry(#markdown_extension_entry{module = Module, state = State}) ->
    case erlang:function_exported(Module, parser_hooks, 1) of
        true ->
            Module:parser_hooks(State);
        false ->
            []
    end.
