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
-module(markdown_extension_html).
-moduledoc """
HTML hook helpers for markdown extensions.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-compile({no_auto_import, [exit/1]}).

-include_lib("markdown/include/markdown_html.hrl").
-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

%% API
-export([
    append_safe_html/2,
    append_text/2,
    attributes/1,
    code/1,
    code_block/1,
    default_code_block_html/1,
    default_document_html/1,
    default_heading_html/1,
    destination/1,
    document/1,
    document_html/1,
    enter/3,
    exit/3,
    handle/2,
    heading/1,
    heading_attributes/1,
    heading_content/1,
    heading_rank/1,
    heading_text/1,
    image_destination/1,
    kind/1,
    language/1,
    link_attribute/1,
    link_attributes/1,
    link_destination/1,
    pre_attributes/1,
    get_state/3,
    put_state/3,
    replace_code_block/2,
    replace_destination/2,
    replace_document/2,
    replace_heading/2,
    replace_link_attributes/2,
    rewrite_code_block/6,
    rewrite_destination/3,
    rewrite_document/2,
    rewrite_heading/6,
    rewrite_link_attributes/3,
    source/1
]).

%% Types
-record(markdown_extension_html_hook, {
    phase :: phase(),
    module :: module(),
    name :: atom(),
    run :: run()
}).

-record(markdown_extension_html_destination_hook, {
    media :: media(),
    run :: destination_run()
}).

-record(markdown_extension_html_link_hook, {
    run :: link_run()
}).

-record(markdown_extension_html_code_hook, {
    run :: code_run()
}).

-record(markdown_extension_html_heading_hook, {
    run :: heading_run()
}).

-record(markdown_extension_html_document_hook, {
    run :: document_run()
}).

-record(markdown_extension_html_context, {
    compile_context :: markdown_html_compile_context:t(),
    module :: module(),
    name :: atom(),
    event :: markdown_event:t()
}).

-record(markdown_extension_html_destination_context, {
    compile_context :: markdown_html_compile_context:t(),
    media :: media(),
    destination :: binary()
}).

-record(markdown_extension_html_link_context, {
    compile_context :: markdown_html_compile_context:t(),
    destination :: binary(),
    attributes :: binary()
}).

-record(markdown_extension_html_code_context, {
    compile_context :: markdown_html_compile_context:t(),
    kind :: code_kind(),
    code :: binary(),
    language :: markdown_option:t(binary()),
    pre_attributes :: binary(),
    default_html :: binary(),
    html :: binary()
}).

-record(markdown_extension_html_heading_context, {
    compile_context :: markdown_html_compile_context:t(),
    rank :: markdown_types:usize(),
    text :: unicode:unicode_binary(),
    content :: binary(),
    attributes :: binary(),
    default_html :: binary(),
    html :: binary()
}).

-record(markdown_extension_html_document_context, {
    compile_context :: markdown_html_compile_context:t(),
    default_html :: binary(),
    html :: binary()
}).

-opaque code_context() :: #markdown_extension_html_code_context{}.
-opaque context() :: #markdown_extension_html_context{}.
-opaque destination_context() :: #markdown_extension_html_destination_context{}.
-opaque document_context() :: #markdown_extension_html_document_context{}.
-opaque heading_context() :: #markdown_extension_html_heading_context{}.
-opaque link_context() :: #markdown_extension_html_link_context{}.
-type code_kind() :: code_fenced | code_indented.
-type code_result() :: pass | {ok, code_context()}.
-type code_run() :: fun((code_context()) -> code_result()).
-type destination_result() :: pass | {ok, destination_context()}.
-type destination_run() :: fun((destination_context()) -> destination_result()).
-type document_result() :: pass | {ok, document_context()}.
-type document_run() :: fun((document_context()) -> document_result()).
-type heading_result() :: pass | {ok, heading_context()}.
-type heading_run() :: fun((heading_context()) -> heading_result()).
-type link_result() :: pass | {ok, link_context()}.
-type link_run() :: fun((link_context()) -> link_result()).
-type hook() ::
    #markdown_extension_html_hook{}
    | #markdown_extension_html_destination_hook{}
    | #markdown_extension_html_code_hook{}
    | #markdown_extension_html_document_hook{}
    | #markdown_extension_html_heading_hook{}
    | #markdown_extension_html_link_hook{}.
-type media() :: link | image.
-type phase() :: enter | exit.
-type result() :: pass | {ok, context()}.
-type run() :: fun((context()) -> result()).

-export_type([
    code_context/0,
    code_kind/0,
    code_result/0,
    code_run/0,
    context/0,
    destination_context/0,
    destination_result/0,
    destination_run/0,
    document_context/0,
    document_result/0,
    document_run/0,
    heading_context/0,
    heading_result/0,
    heading_run/0,
    hook/0,
    link_context/0,
    link_result/0,
    link_run/0,
    media/0,
    phase/0,
    result/0,
    run/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Append trusted HTML to the current extension event output.

Use this for HTML that is already safe to emit. Untrusted text should be
appended with `append_text/2` so that it is encoded first.
""".
-spec append_safe_html(Context, Html) -> Result when
    Context :: context(), Html :: binary(), Result :: {ok, context()}.
append_safe_html(Context1 = #markdown_extension_html_context{compile_context = CompileContext1}, Html) when
    is_binary(Html)
->
    CompileContext2 = markdown_html_compile_context:push(CompileContext1, Html),
    {ok, Context1#markdown_extension_html_context{compile_context = CompileContext2}}.

-doc """
Encode text as HTML and append it to the current extension event output.
""".
-spec append_text(Context, Text) -> Result when
    Context :: context(), Text :: unicode:unicode_binary(), Result :: {ok, context()}.
append_text(Context, Text) when is_binary(Text) ->
    Html = markdown_util_encode:encode(Text, true),
    append_safe_html(Context, Html).

-doc """
Return rendered HTML attributes from a following text IAL attached to the
current extension event.
""".
-spec attributes(Context) -> Attributes when Context :: context(), Attributes :: binary().
attributes(#markdown_extension_html_context{
    compile_context = #markdown_html_compile_context{
        bytes = Bytes,
        encode_html = EncodeHtml,
        events = Events,
        index = Index
    }
}) ->
    case markdown_attribute_list:collect_text_after_extension(Events, Bytes, Index) of
        {some, AttributeData} ->
            markdown_attribute_list:render(AttributeData, EncodeHtml);
        none ->
            <<>>
    end.

-doc """
Return the raw source code for the code block currently being rewritten.
""".
-spec code(Context) -> Code when Context :: code_context(), Code :: binary().
code(#markdown_extension_html_code_context{code = Code}) ->
    Code.

-doc """
Build a hook that can rewrite rendered fenced or indented code blocks.
""".
-spec code_block(Run) -> Hook when Run :: code_run(), Hook :: hook().
code_block(Run) ->
    new_code(Run).

-doc """
Return the default HTML for the code block currently being rewritten.
""".
-spec default_code_block_html(Context) -> Html when Context :: code_context(), Html :: binary().
default_code_block_html(#markdown_extension_html_code_context{default_html = Html}) ->
    Html.

-doc """
Return the original rendered HTML for the document currently being rewritten.
""".
-spec default_document_html(Context) -> Html when Context :: document_context(), Html :: binary().
default_document_html(#markdown_extension_html_document_context{default_html = Html}) ->
    Html.

-doc """
Return the default HTML for the heading currently being rewritten.
""".
-spec default_heading_html(Context) -> Html when Context :: heading_context(), Html :: binary().
default_heading_html(#markdown_extension_html_heading_context{default_html = Html}) ->
    Html.

-doc """
Return the destination currently being rewritten.
""".
-spec destination(Context) -> Destination when
    Context :: destination_context() | link_context(), Destination :: binary().
destination(#markdown_extension_html_destination_context{destination = Destination}) ->
    Destination;
destination(#markdown_extension_html_link_context{destination = Destination}) ->
    Destination.

-doc """
Build a hook that can rewrite the final rendered document HTML.
""".
-spec document(Run) -> Hook when Run :: document_run(), Hook :: hook().
document(Run) ->
    new_document(Run).

-doc """
Return the current rendered HTML for the document currently being rewritten.
""".
-spec document_html(Context) -> Html when Context :: document_context(), Html :: binary().
document_html(#markdown_extension_html_document_context{html = Html}) ->
    Html.

-doc """
Build an HTML hook for entering extension events named
`{extension, Module, Name}`.

The hook runner receives a `context()` and returns `pass` to leave output
unchanged or `{ok, Context}` after using helpers such as `append_text/2` or
`append_safe_html/2`.
""".
-spec enter(Module, Name, Run) -> Hook when
    Module :: module(), Name :: atom(), Run :: run(), Hook :: hook().
enter(Module, Name, Run) ->
    new(enter, Module, Name, Run).

-doc """
Build an HTML hook for exiting extension events named
`{extension, Module, Name}`.

Exit hooks can inspect the consumed source with `source/1` and append encoded
text or trusted HTML to the output context.
""".
-spec exit(Module, Name, Run) -> Hook when
    Module :: module(), Name :: atom(), Run :: run(), Hook :: hook().
exit(Module, Name, Run) ->
    new(exit, Module, Name, Run).

-doc """
Build a hook that can rewrite image destinations before URI sanitization.
""".
-spec image_destination(Run) -> Hook when Run :: destination_run(), Hook :: hook().
image_destination(Run) ->
    new_destination(image, Run).

-doc """
Return whether the current code block was fenced or indented.
""".
-spec kind(Context) -> Kind when Context :: code_context(), Kind :: code_kind().
kind(#markdown_extension_html_code_context{kind = Kind}) ->
    Kind.

-doc """
Return the explicit language for the current code block, if one was provided.
""".
-spec language(Context) -> Language when
    Context :: code_context(),
    Language :: markdown_option:t(binary()).
language(#markdown_extension_html_code_context{language = Language}) ->
    Language.

-doc """
Build a hook that can rewrite rendered link attributes.
""".
-spec link_attribute(Run) -> Hook when Run :: link_run(), Hook :: hook().
link_attribute(Run) ->
    new_link(Run).

-doc """
Return rendered attributes for the current link.
""".
-spec link_attributes(Context) -> Attributes when Context :: link_context(), Attributes :: binary().
link_attributes(#markdown_extension_html_link_context{attributes = Attributes}) ->
    Attributes.

-doc """
Build a hook that can rewrite link destinations before URI sanitization.
""".
-spec link_destination(Run) -> Hook when Run :: destination_run(), Hook :: hook().
link_destination(Run) ->
    new_destination(link, Run).

-doc """
Return rendered HTML attributes for the `<pre>` element.
""".
-spec pre_attributes(Context) -> Attributes when Context :: code_context(), Attributes :: binary().
pre_attributes(#markdown_extension_html_code_context{pre_attributes = Attributes}) ->
    Attributes.

-doc """
Replace the rendered HTML for the code block currently being rewritten.
""".
-spec replace_code_block(Context, Html) -> Result when
    Context :: code_context(), Html :: binary(), Result :: {ok, code_context()}.
replace_code_block(Context1 = #markdown_extension_html_code_context{}, Html) when is_binary(Html) ->
    {ok, Context1#markdown_extension_html_code_context{html = Html}}.

-doc """
Replace the destination currently being rewritten.
""".
-spec replace_destination(Context, Destination) -> Result when
    Context :: destination_context(), Destination :: binary(), Result :: {ok, destination_context()}.
replace_destination(Context1 = #markdown_extension_html_destination_context{}, Destination) when
    is_binary(Destination)
->
    {ok, Context1#markdown_extension_html_destination_context{destination = Destination}}.

-doc """
Replace the rendered HTML for the document currently being rewritten.
""".
-spec replace_document(Context, Html) -> Result when
    Context :: document_context(), Html :: binary(), Result :: {ok, document_context()}.
replace_document(Context1 = #markdown_extension_html_document_context{}, Html) when is_binary(Html) ->
    {ok, Context1#markdown_extension_html_document_context{html = Html}}.

-doc """
Dispatch matching extension event hooks for the current HTML compile event.

When the current event name is `{extension, Module, Name}`, hooks from
`markdown_extension_registry:html_hooks/1` are run in registry order if their
phase, module, and name match. Non-extension events are returned unchanged.
""".
-spec handle(Phase, CompileContext) -> CompileContext when
    Phase :: phase(), CompileContext :: markdown_html_compile_context:t().
handle(Phase, CompileContext1 = #markdown_html_compile_context{events = Events, index = Index}) ->
    Event = markdown_vec:get(Events, Index),
    case Event of
        #markdown_event{name = {extension, Module, Name}} ->
            Hooks = markdown_extension_registry:html_hooks(
                CompileContext1#markdown_html_compile_context.options#markdown_compile_options.extensions
            ),
            Context1 = #markdown_extension_html_context{
                compile_context = CompileContext1,
                module = Module,
                name = Name,
                event = Event
            },
            Context2 = run_hooks(Phase, Module, Name, Hooks, Context1),
            Context2#markdown_extension_html_context.compile_context;
        #markdown_event{} ->
            CompileContext1
    end.

-doc """
Build a hook that can rewrite rendered headings.
""".
-spec heading(Run) -> Hook when Run :: heading_run(), Hook :: hook().
heading(Run) ->
    new_heading(Run).

-doc """
Return rendered HTML attributes for the current heading.
""".
-spec heading_attributes(Context) -> Attributes when Context :: heading_context(), Attributes :: binary().
heading_attributes(#markdown_extension_html_heading_context{attributes = Attributes}) ->
    Attributes.

-doc """
Return the rendered inner HTML for the current heading.
""".
-spec heading_content(Context) -> Html when Context :: heading_context(), Html :: binary().
heading_content(#markdown_extension_html_heading_context{content = Html}) ->
    Html.

-doc """
Return the rank of the current heading.
""".
-spec heading_rank(Context) -> Rank when Context :: heading_context(), Rank :: markdown_types:usize().
heading_rank(#markdown_extension_html_heading_context{rank = Rank}) ->
    Rank.

-doc """
Return flattened visible text for the current heading.
""".
-spec heading_text(Context) -> Text when Context :: heading_context(), Text :: unicode:unicode_binary().
heading_text(#markdown_extension_html_heading_context{text = Text}) ->
    Text.

-doc """
Return heading-hook state for `Key` within the current document render.

The state is stored on the shared HTML compile context, but this public helper
currently accepts heading rewrite contexts only.
""".
-spec get_state(Context, Key, Default) -> Value when
    Context :: heading_context(),
    Key :: dynamic(),
    Default :: dynamic(),
    Value :: dynamic().
get_state(#markdown_extension_html_heading_context{compile_context = CompileContext}, Key, Default) ->
    #markdown_html_compile_context{extension_state = State} = CompileContext,
    maps:get(Key, State, Default).

-doc """
Set heading-hook state for `Key` within the current document render.

The state is stored on the shared HTML compile context, but this public helper
currently accepts heading rewrite contexts only.
""".
-spec put_state(Context, Key, Value) -> Result when
    Context :: heading_context(),
    Key :: dynamic(),
    Value :: dynamic(),
    Result :: {ok, heading_context()}.
put_state(Context1 = #markdown_extension_html_heading_context{compile_context = CompileContext1}, Key, Value) ->
    State1 = CompileContext1#markdown_html_compile_context.extension_state,
    State2 = maps:put(Key, Value, State1),
    CompileContext2 = CompileContext1#markdown_html_compile_context{extension_state = State2},
    {ok, Context1#markdown_extension_html_heading_context{compile_context = CompileContext2}}.

-doc """
Apply HTML code-block rewrite hooks.
""".
-spec rewrite_code_block(CompileContext, Kind, Code, Language, PreAttributes, DefaultHtml) -> Html when
    CompileContext :: markdown_html_compile_context:t(),
    Kind :: code_kind(),
    Code :: binary(),
    Language :: markdown_option:t(binary()),
    PreAttributes :: binary(),
    DefaultHtml :: binary(),
    Html :: binary().
rewrite_code_block(
    CompileContext = #markdown_html_compile_context{
        options = #markdown_compile_options{extensions = Extensions}
    },
    Kind,
    Code,
    Language,
    PreAttributes,
    DefaultHtml
) when
    (Kind =:= code_fenced orelse Kind =:= code_indented) andalso is_binary(Code) andalso
        is_binary(PreAttributes) andalso is_binary(DefaultHtml)
->
    Hooks = markdown_extension_registry:html_hooks(Extensions),
    Context1 = #markdown_extension_html_code_context{
        compile_context = CompileContext,
        kind = Kind,
        code = Code,
        language = Language,
        pre_attributes = PreAttributes,
        default_html = DefaultHtml,
        html = DefaultHtml
    },
    Context2 = run_code_hooks(Hooks, Context1),
    Context2#markdown_extension_html_code_context.html.

-doc """
Apply HTML destination rewrite hooks for a link or image.
""".
-spec rewrite_destination(CompileContext, Media, Destination) -> Destination when
    CompileContext :: markdown_html_compile_context:t(),
    Media :: media(),
    Destination :: binary().
rewrite_destination(
    CompileContext = #markdown_html_compile_context{
        options = #markdown_compile_options{extensions = Extensions}
    },
    Media,
    Destination
) when (Media =:= link orelse Media =:= image) andalso is_binary(Destination) ->
    Hooks = markdown_extension_registry:html_hooks(Extensions),
    Context1 = #markdown_extension_html_destination_context{
        compile_context = CompileContext,
        media = Media,
        destination = Destination
    },
    Context2 = run_destination_hooks(Media, Hooks, Context1),
    Context2#markdown_extension_html_destination_context.destination.

-doc """
Apply HTML document rewrite hooks.
""".
-spec rewrite_document(CompileContext, DefaultHtml) -> {CompileContext, Html} when
    CompileContext :: markdown_html_compile_context:t(), DefaultHtml :: binary(), Html :: binary().
rewrite_document(
    CompileContext = #markdown_html_compile_context{
        options = #markdown_compile_options{extensions = Extensions}
    },
    DefaultHtml
) when is_binary(DefaultHtml) ->
    Hooks = markdown_extension_registry:html_hooks(Extensions),
    Context1 = #markdown_extension_html_document_context{
        compile_context = CompileContext,
        default_html = DefaultHtml,
        html = DefaultHtml
    },
    Context2 = run_document_hooks(Hooks, Context1),
    {
        Context2#markdown_extension_html_document_context.compile_context,
        Context2#markdown_extension_html_document_context.html
    }.

-doc """
Replace the rendered HTML for the heading currently being rewritten.
""".
-spec replace_heading(Context, Html) -> Result when
    Context :: heading_context(), Html :: binary(), Result :: {ok, heading_context()}.
replace_heading(Context1 = #markdown_extension_html_heading_context{}, Html) when is_binary(Html) ->
    {ok, Context1#markdown_extension_html_heading_context{html = Html}}.

-doc """
Replace the rendered attributes for the current link.
""".
-spec replace_link_attributes(Context, Attributes) -> Result when
    Context :: link_context(), Attributes :: binary(), Result :: {ok, link_context()}.
replace_link_attributes(Context1 = #markdown_extension_html_link_context{}, Attributes) when is_binary(Attributes) ->
    {ok, Context1#markdown_extension_html_link_context{attributes = Attributes}}.

-doc """
Apply HTML heading rewrite hooks.
""".
-spec rewrite_heading(CompileContext, Rank, Text, Content, Attributes, DefaultHtml) -> {CompileContext, Html} when
    CompileContext :: markdown_html_compile_context:t(),
    Rank :: markdown_types:usize(),
    Text :: unicode:unicode_binary(),
    Content :: binary(),
    Attributes :: binary(),
    DefaultHtml :: binary(),
    Html :: binary().
rewrite_heading(
    CompileContext = #markdown_html_compile_context{
        options = #markdown_compile_options{extensions = Extensions}
    },
    Rank,
    Text,
    Content,
    Attributes,
    DefaultHtml
) when
    is_integer(Rank) andalso Rank >= 1 andalso Rank =< 6 andalso is_binary(Text) andalso is_binary(Content) andalso
        is_binary(Attributes) andalso is_binary(DefaultHtml)
->
    Hooks = markdown_extension_registry:html_hooks(Extensions),
    Context1 = #markdown_extension_html_heading_context{
        compile_context = CompileContext,
        rank = Rank,
        text = Text,
        content = Content,
        attributes = Attributes,
        default_html = DefaultHtml,
        html = DefaultHtml
    },
    Context2 = run_heading_hooks(Hooks, Context1),
    {
        Context2#markdown_extension_html_heading_context.compile_context,
        Context2#markdown_extension_html_heading_context.html
    }.

-doc """
Apply HTML link-attribute rewrite hooks.
""".
-spec rewrite_link_attributes(CompileContext, Destination, Attributes) -> Attributes when
    CompileContext :: markdown_html_compile_context:t(),
    Destination :: binary(),
    Attributes :: binary().
rewrite_link_attributes(
    CompileContext = #markdown_html_compile_context{
        options = #markdown_compile_options{extensions = Extensions}
    },
    Destination,
    Attributes
) when is_binary(Destination) andalso is_binary(Attributes) ->
    Hooks = markdown_extension_registry:html_hooks(Extensions),
    Context1 = #markdown_extension_html_link_context{
        compile_context = CompileContext,
        destination = Destination,
        attributes = Attributes
    },
    Context2 = run_link_hooks(Hooks, Context1),
    Context2#markdown_extension_html_link_context.attributes.

-doc """
Return the original source bytes consumed by the current extension exit event.
""".
-spec source(Context) -> Source when Context :: context(), Source :: binary().
source(#markdown_extension_html_context{
    compile_context = #markdown_html_compile_context{bytes = Bytes, events = Events, index = Index},
    event = #markdown_event{kind = 'exit'}
}) ->
    Position = markdown_position:from_exit_event(Events, Index),
    Slice = markdown_slice:from_position(Bytes, Position),
    markdown_slice:as_binary(Slice);
source(#markdown_extension_html_context{}) ->
    <<>>.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec new(Phase, Module, Name, Run) -> Hook when
    Phase :: phase(), Module :: module(), Name :: atom(), Run :: run(), Hook :: hook().
new(Phase, Module, Name, Run) when is_atom(Module) andalso is_atom(Name) andalso is_function(Run, 1) ->
    #markdown_extension_html_hook{
        phase = Phase,
        module = Module,
        name = Name,
        run = Run
    }.

-spec new_code(Run) -> Hook when Run :: code_run(), Hook :: hook().
new_code(Run) when is_function(Run, 1) ->
    #markdown_extension_html_code_hook{
        run = Run
    }.

-spec new_document(Run) -> Hook when Run :: document_run(), Hook :: hook().
new_document(Run) when is_function(Run, 1) ->
    #markdown_extension_html_document_hook{
        run = Run
    }.

-spec new_heading(Run) -> Hook when Run :: heading_run(), Hook :: hook().
new_heading(Run) when is_function(Run, 1) ->
    #markdown_extension_html_heading_hook{
        run = Run
    }.

-spec new_link(Run) -> Hook when Run :: link_run(), Hook :: hook().
new_link(Run) when is_function(Run, 1) ->
    #markdown_extension_html_link_hook{
        run = Run
    }.

-spec new_destination(Media, Run) -> Hook when Media :: media(), Run :: destination_run(), Hook :: hook().
new_destination(Media, Run) when (Media =:= link orelse Media =:= image) andalso is_function(Run, 1) ->
    #markdown_extension_html_destination_hook{
        media = Media,
        run = Run
    }.

-spec run_code_hooks(Hooks, Context) -> Context when
    Hooks :: [hook()],
    Context :: code_context().
run_code_hooks([], Context) ->
    Context;
run_code_hooks([#markdown_extension_html_code_hook{run = Run} | Rest], Context1) ->
    case Run(Context1) of
        pass ->
            run_code_hooks(Rest, Context1);
        {ok, Context2 = #markdown_extension_html_code_context{}} ->
            run_code_hooks(Rest, Context2)
    end;
run_code_hooks([_Hook | Rest], Context) ->
    run_code_hooks(Rest, Context).

-spec run_destination_hooks(Media, Hooks, Context) -> Context when
    Media :: media(),
    Hooks :: [hook()],
    Context :: destination_context().
run_destination_hooks(_Media, [], Context) ->
    Context;
run_destination_hooks(
    Media,
    [#markdown_extension_html_destination_hook{media = Media, run = Run} | Rest],
    Context1
) ->
    case Run(Context1) of
        pass ->
            run_destination_hooks(Media, Rest, Context1);
        {ok, Context2 = #markdown_extension_html_destination_context{}} ->
            run_destination_hooks(Media, Rest, Context2)
    end;
run_destination_hooks(Media, [_Hook | Rest], Context) ->
    run_destination_hooks(Media, Rest, Context).

-spec run_document_hooks(Hooks, Context) -> Context when
    Hooks :: [hook()],
    Context :: document_context().
run_document_hooks([], Context) ->
    Context;
run_document_hooks([#markdown_extension_html_document_hook{run = Run} | Rest], Context1) ->
    case Run(Context1) of
        pass ->
            run_document_hooks(Rest, Context1);
        {ok, Context2 = #markdown_extension_html_document_context{}} ->
            run_document_hooks(Rest, Context2)
    end;
run_document_hooks([_Hook | Rest], Context) ->
    run_document_hooks(Rest, Context).

-spec run_heading_hooks(Hooks, Context) -> Context when
    Hooks :: [hook()],
    Context :: heading_context().
run_heading_hooks([], Context) ->
    Context;
run_heading_hooks([#markdown_extension_html_heading_hook{run = Run} | Rest], Context1) ->
    case Run(Context1) of
        pass ->
            run_heading_hooks(Rest, Context1);
        {ok, Context2 = #markdown_extension_html_heading_context{}} ->
            run_heading_hooks(Rest, Context2)
    end;
run_heading_hooks([_Hook | Rest], Context) ->
    run_heading_hooks(Rest, Context).

-spec run_link_hooks(Hooks, Context) -> Context when
    Hooks :: [hook()],
    Context :: link_context().
run_link_hooks([], Context) ->
    Context;
run_link_hooks([#markdown_extension_html_link_hook{run = Run} | Rest], Context1) ->
    case Run(Context1) of
        pass ->
            run_link_hooks(Rest, Context1);
        {ok, Context2 = #markdown_extension_html_link_context{}} ->
            run_link_hooks(Rest, Context2)
    end;
run_link_hooks([_Hook | Rest], Context) ->
    run_link_hooks(Rest, Context).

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
    [#markdown_extension_html_hook{phase = Phase, module = Module, name = Name, run = Run} | Rest],
    Context1
) ->
    case Run(Context1) of
        pass ->
            run_hooks(Phase, Module, Name, Rest, Context1);
        {ok, Context2 = #markdown_extension_html_context{}} ->
            run_hooks(Phase, Module, Name, Rest, Context2)
    end;
run_hooks(Phase, Module, Name, [_Hook | Rest], Context) ->
    run_hooks(Phase, Module, Name, Rest, Context).
