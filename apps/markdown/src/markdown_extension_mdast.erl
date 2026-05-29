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
-module(markdown_extension_mdast).
-moduledoc """
Mdast hook helpers for markdown extensions.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-compile({no_auto_import, [exit/1]}).

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

%% API
-export([
    enter/3,
    exit/3,
    handle/2,
    put_annotation/2
]).

%% Types
-record(markdown_extension_mdast_hook, {
    phase :: phase(),
    module :: module(),
    name :: atom(),
    run :: run()
}).

-record(markdown_extension_mdast_context, {
    compile_context :: markdown_mdast_compile_context:t(),
    module :: module(),
    name :: atom(),
    event :: markdown_event:t()
}).

-opaque context() :: #markdown_extension_mdast_context{}.
-type hook() :: #markdown_extension_mdast_hook{}.
-type phase() :: enter | exit.
-type result() :: pass | {ok, context()}.
-type run() :: fun((context()) -> result()).

-export_type([
    context/0,
    hook/0,
    phase/0,
    result/0,
    run/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Build an Mdast hook for entering extension events named
`{extension, Module, Name}`.

The hook runner receives a `context()` and returns `pass` to leave the compile
context unchanged or `{ok, Context}` after updating it with helpers such as
`put_annotation/2`.
""".
-spec enter(Module, Name, Run) -> Hook when
    Module :: module(), Name :: atom(), Run :: run(), Hook :: hook().
enter(Module, Name, Run) ->
    new(enter, Module, Name, Run).

-doc """
Build an Mdast hook for exiting extension events named
`{extension, Module, Name}`.

Exit hooks run after the matching extension event has been compiled. They use
the same `pass | {ok, Context}` result contract as enter hooks.
""".
-spec exit(Module, Name, Run) -> Hook when
    Module :: module(), Name :: atom(), Run :: run(), Hook :: hook().
exit(Module, Name, Run) ->
    new(exit, Module, Name, Run).

-doc """
Dispatch matching extension event hooks for the current Mdast compile event.

When the current event name is `{extension, Module, Name}`, hooks from
`markdown_extension_registry:mdast_hooks/1` are run in registry order if their
phase, module, and name match. Non-extension events are returned unchanged.
""".
-spec handle(Phase, CompileContext) -> {ok, CompileContext} when
    Phase :: phase(), CompileContext :: markdown_mdast_compile_context:t().
handle(
    Phase, CompileContext1 = #markdown_mdast_compile_context{events = Events, extensions = Extensions, index = Index}
) ->
    Event = markdown_vec:get(Events, Index),
    case Event of
        #markdown_event{name = {extension, Module, Name}} ->
            Hooks = markdown_extension_registry:mdast_hooks(Extensions),
            Context1 = #markdown_extension_mdast_context{
                compile_context = CompileContext1,
                module = Module,
                name = Name,
                event = Event
            },
            Context2 = run_hooks(Phase, Module, Name, Hooks, Context1),
            {ok, Context2#markdown_extension_mdast_context.compile_context};
        #markdown_event{} ->
            {ok, CompileContext1}
    end.

-doc """
Store an annotation on the current Mdast tail node.

The annotation is written under the extension module key from the hook context,
so later Mdast consumers can retrieve data contributed by that extension.
""".
-spec put_annotation(Context, Value) -> Result when
    Context :: context(),
    Value :: markdown_mdast_node:annotation_value(),
    Result :: {ok, context()}.
put_annotation(
    Context1 = #markdown_extension_mdast_context{
        compile_context = CompileContext1,
        module = Module
    },
    Value
) ->
    NodeMutFunc = fun(Node, ok) ->
        {markdown_mdast_node:annotation_put(Node, Module, Value), ok}
    end,
    {CompileContext2, ok} = markdown_mdast_compile_context:tail_mut(CompileContext1, ok, NodeMutFunc),
    {ok, Context1#markdown_extension_mdast_context{compile_context = CompileContext2}}.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec new(Phase, Module, Name, Run) -> Hook when
    Phase :: phase(), Module :: module(), Name :: atom(), Run :: run(), Hook :: hook().
new(Phase, Module, Name, Run) when is_atom(Module) andalso is_atom(Name) andalso is_function(Run, 1) ->
    #markdown_extension_mdast_hook{
        phase = Phase,
        module = Module,
        name = Name,
        run = Run
    }.

-spec run_hooks(Phase, Module, Name, Hooks, Context) -> Context when
    Phase :: phase(),
    Module :: module(),
    Name :: atom(),
    Hooks :: [hook()],
    Context :: context().
run_hooks(_Phase, _Module, _Name, [], Context) ->
    Context;
run_hooks(
    Phase,
    Module,
    Name,
    [#markdown_extension_mdast_hook{phase = Phase, module = Module, name = Name, run = Run} | Rest],
    Context1
) ->
    case Run(Context1) of
        pass ->
            run_hooks(Phase, Module, Name, Rest, Context1);
        {ok, Context2 = #markdown_extension_mdast_context{}} ->
            run_hooks(Phase, Module, Name, Rest, Context2)
    end;
run_hooks(Phase, Module, Name, [_Hook | Rest], Context) ->
    run_hooks(Phase, Module, Name, Rest, Context).
