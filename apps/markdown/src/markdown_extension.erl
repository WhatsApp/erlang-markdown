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
-module(markdown_extension).
-moduledoc """
Behaviour for markdown extensions.

An extension module is registered through `markdown_extension_registry:new/1`
as either `Module` or `{Module, Options}`. The registry calls the required
`id/0`, `init/1`, and `constructs/1` callbacks during normalization and stores
the returned state for later callbacks.

`init/1` receives the options map supplied with the extension. Returning
`{ok, State}` accepts the extension and makes `State` available to the other
callbacks. Returning `{error, Reason}` rejects that extension entry; registry
normalization reports the rejected entry as `badarg`.

`constructs/1` may return either a `markdown_construct_options:t()` value or a
castable construct-options map. Its result is merged over the current construct
options in registry order, so later extensions can override earlier construct
settings.

`parser_hooks/1`, `html_hooks/1`, and `mdast_hooks/1` are optional. When they
are absent, the registry treats them as returning `[]`. Hook lists are appended
in registry order. Parser hooks create extension events during tokenization;
HTML and Mdast hooks are then dispatched for matching extension events during
their respective compile passes.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-oncall("whatsapp_clr").

%% Types
-type state() :: dynamic().
-type init_result() :: {ok, state()} | {error, dynamic()}.
-type constructs() :: markdown_construct_options:t() | markdown_construct_options:castable().
-type parser_hooks() :: [markdown_extension_parser:hook()].
-type html_hooks() :: [markdown_extension_html:hook()].
-type mdast_hooks() :: [markdown_extension_mdast:hook()].

-export_type([
    constructs/0,
    html_hooks/0,
    init_result/0,
    mdast_hooks/0,
    parser_hooks/0,
    state/0
]).

%% Behaviour callbacks
-doc """
Return the extension identifier.

Implementations normally return `?MODULE`. The identifier must be a module atom
and is captured when the extension entry is normalized.
""".
-callback id() -> module().

-doc """
Initialize the extension from its options map.

Return `{ok, State}` to accept the extension. The returned state is passed to
`constructs/1` and to any optional hook callbacks. Return `{error, Reason}` to
reject the entry during registry normalization.
""".
-callback init(Options :: map()) -> init_result().

-doc """
Return construct options contributed by this extension.

The callback is required. The return value may be an already-normalized
`markdown_construct_options:t()` or a castable map. The registry merges this
value over the current construct options in extension order.
""".
-callback constructs(State :: state()) -> constructs().

-doc """
Return parser hooks for this extension.

This callback is optional. Hooks created with `markdown_extension_parser:flow/4`
or `markdown_extension_parser:text/4` can emit extension events. A hook start
function returns `none` to let later hooks try the same marker or `{ok,
Context}` to accept and update the tokenizer context.
""".
-callback parser_hooks(State :: state()) -> parser_hooks().

-doc """
Return HTML compile hooks for this extension.

This callback is optional. Event hooks created with
`markdown_extension_html:enter/3` and `markdown_extension_html:exit/3` run when
matching extension events are compiled to HTML. Rewrite hooks such as code,
heading, link, destination, and document hooks run in list order and return
`pass` or `{ok, Context}`.
""".
-callback html_hooks(State :: state()) -> html_hooks().

-doc """
Return Mdast compile hooks for this extension.

This callback is optional. Hooks created with
`markdown_extension_mdast:enter/3` and `markdown_extension_mdast:exit/3` run
when matching extension events are compiled to Mdast. Each hook returns `pass`
or `{ok, Context}`.
""".
-callback mdast_hooks(State :: state()) -> mdast_hooks().

-optional_callbacks([
    html_hooks/1,
    mdast_hooks/1,
    parser_hooks/1
]).
