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
-module(markdown_doc).
-moduledoc """
Generate static documentation pages with this markdown renderer.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    config/1,
    generate/2,
    generate/3,
    modules/0,
    render_options/0
]).

%% Types
-type doc_config() :: #{
    source_url := binary() | undefined,
    extras := [binary()],
    main := binary() | undefined
}.
-type options() :: #{
    app_dir => file:filename_all(),
    extras => [binary()],
    modules => [module()],
    render_options => markdown_options:t() | markdown_options:castable(),
    source_dir => file:filename_all()
}.
-type page_kind() :: api_reference | extra | index | module | not_found | search.
-type page() :: #{
    kind := page_kind(),
    source := file:filename_all(),
    output := file:filename_all(),
    title := binary()
}.
-type function_id() :: {atom(), arity()}.
-type type_id() :: {atom(), arity()}.
-type spec_kind() :: spec | type | opaque | callback.
-type api_spec() :: #{
    kind := spec_kind(),
    source := binary()
}.
-type api_function() :: #{
    name := atom(),
    arity := arity(),
    doc := binary(),
    source_line := pos_integer() | undefined,
    specs := [api_spec()]
}.
-type api_type() :: #{
    kind := type | opaque,
    name := atom(),
    arity := arity(),
    doc := binary(),
    source_line := pos_integer() | undefined,
    declaration := api_spec()
}.
-type api_callback() :: #{
    name := atom(),
    arity := arity(),
    doc := binary(),
    optional := boolean(),
    source_line := pos_integer() | undefined,
    specs := [api_spec()]
}.
-type module_model() :: #{
    doc := binary(),
    source_line := pos_integer() | undefined,
    callbacks := [api_callback()],
    functions := [api_function()],
    types := [api_type()]
}.
-type module_page_input() :: #{
    module := module(),
    source := file:filename_all(),
    output := file:filename_all(),
    title := binary(),
    model := module_model()
}.
-type type_declaration() :: #{
    id := type_id(),
    refs := [type_id()],
    api := api_type()
}.
-type record_field() :: #{
    name := atom(),
    type => parsed_form()
}.
-type record_index() :: #{atom() => [record_field()]}.
-type type_index() :: #{module() => #{type_id() => true}}.
-type spec_link_context() :: #{
    module := module(),
    source_url := binary() | undefined,
    types := type_index()
}.
-type rendered_page() :: #{
    kind := page_kind(),
    source := file:filename_all(),
    output := file:filename_all(),
    title := binary(),
    body := binary(),
    search_entries := [search_entry()],
    source_path => binary(),
    module => module(),
    model => module_model()
}.
-type search_entry() :: #{
    type := binary(),
    title := binary(),
    doc := binary(),
    ref := binary()
}.
-type asset_paths() :: #{
    stylesheet := binary(),
    search_data := binary(),
    sidebar_data := binary(),
    html_runtime := binary()
}.
-type epub_asset_paths() :: #{
    stylesheet := binary(),
    script := binary()
}.
-type source_doc_mode() :: intro | section.
-type font_asset_key() ::
    lato_latin_400_normal
    | lato_latin_ext_400_normal
    | lato_latin_700_normal
    | lato_latin_ext_700_normal
    | remixicon.
-type font_asset_spec() :: {font_asset_key(), binary(), file:filename_all()}.
-type font_asset() :: {font_asset_key(), binary(), binary()}.
-type font_asset_names() :: #{font_asset_key() => binary()}.
-type parsed_form() :: dynamic().
-type result(T) :: {ok, T} | {error, dynamic()}.

-export_type([
    doc_config/0,
    options/0,
    page/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Read the documentation metadata from an application `rebar.config`.
""".
-spec config(AppDir) -> result(doc_config()) when AppDir :: file:filename_all().
config(AppDir) ->
    ConfigPath = filename:join(path_string(AppDir), "rebar.config"),
    case file:consult(ConfigPath) of
        {ok, Terms} ->
            ExDoc = proplists:get_value(ex_doc, Terms, []),
            {ok, #{
                source_url => binary_value(source_url, ExDoc, undefined),
                extras => [path_binary(Extra) || Extra <- proplists:get_value(extras, ExDoc, [])],
                main => binary_value(main, ExDoc, undefined)
            }};
        {error, Reason} ->
            {error, {config, ConfigPath, Reason}}
    end.

-doc """
Generate static documentation for this project into `OutputDir`.
""".
-spec generate(ProjectRoot, OutputDir) -> result([page()]) when
    ProjectRoot :: file:filename_all(),
    OutputDir :: file:filename_all().
generate(ProjectRoot, OutputDir) ->
    generate(ProjectRoot, OutputDir, #{}).

-doc """
Generate static documentation for this project with explicit options.

The generator reads extras from `apps/markdown/rebar.config` by default and
renders them through `markdown:to_html_with_options/2`. Pass `modules` to add
module documentation pages rendered from source `-moduledoc`, `-doc`, `-spec`,
and type attributes.
""".
-spec generate(ProjectRoot, OutputDir, Options) -> result([page()]) when
    ProjectRoot :: file:filename_all(),
    OutputDir :: file:filename_all(),
    Options :: options().
generate(ProjectRoot0, OutputDir0, Options) when is_map(Options) ->
    ProjectRoot = normalize_path(filename:absname(path_string(ProjectRoot0))),
    OutputDir = normalize_path(filename:absname(path_string(OutputDir0))),
    AppDir = app_dir(ProjectRoot, Options),
    SourceDir = normalize_path(maps:get(source_dir, Options, filename:join(AppDir, "src"))),
    RenderOptions = maps:get(render_options, Options, render_options()),
    case config(AppDir) of
        {ok, Config} ->
            case modules_for_options(Options, SourceDir) of
                {ok, Modules} ->
                    Extras = maps:get(extras, Options, maps:get(extras, Config)),
                    case ensure_output_dir(OutputDir) of
                        ok ->
                            generate_pages(
                                Extras, Modules, ProjectRoot, AppDir, SourceDir, OutputDir, RenderOptions, Config
                            );
                        {error, Reason} ->
                            {error, {output_dir, OutputDir, Reason}}
                    end;
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

-doc """
Return a small curated module list for targeted documentation renders.
""".
-spec modules() -> [module()].
modules() ->
    [
        markdown_doc,
        markdown_doc_heading_anchor,
        markdown_extension,
        markdown_extension_html,
        markdown_extension_mdast,
        markdown_extension_parser,
        markdown_ial,
        markdown_options
    ].

-doc """
Return the markdown render options used by generated documentation.
""".
-spec render_options() -> markdown_options:t().
render_options() ->
    markdown_options:gfm(#{
        compile => #{allow_dangerous_html => true},
        extensions => [markdown_ial, markdown_doc_heading_anchor]
    }).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec app_dir(ProjectRoot, Options) -> AppDir when
    ProjectRoot :: file:filename_all(), Options :: options(), AppDir :: string().
app_dir(ProjectRoot, Options) ->
    normalize_path(maps:get(app_dir, Options, filename:join([ProjectRoot, "apps", "markdown"]))).

%% @private
-spec modules_for_options(Options, SourceDir) -> result([module()]) when
    Options :: options(), SourceDir :: file:filename_all().
modules_for_options(Options, SourceDir) ->
    case maps:find(modules, Options) of
        {ok, Modules} ->
            {ok, Modules};
        error ->
            source_modules(SourceDir)
    end.

%% @private
-spec source_modules(SourceDir) -> result([module()]) when SourceDir :: file:filename_all().
source_modules(SourceDir) ->
    case source_module_files(path_string(SourceDir)) of
        {ok, Files} ->
            {ok, lists:sort([source_module(File) || File <- Files])};
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec source_module(ModuleFile) -> Module when ModuleFile :: file:filename(), Module :: module().
source_module(ModuleFile) ->
    list_to_atom(path_string(filename:basename(ModuleFile, ".erl"))).

%% @private
-spec source_module_files(Dir) -> result([file:filename()]) when Dir :: file:filename().
source_module_files(Dir) ->
    case file:list_dir(Dir) of
        {ok, Entries} ->
            source_module_entries(Dir, lists:sort(Entries), []);
        {error, Reason} ->
            {error, {source_dir, Dir, Reason}}
    end.

%% @private
-spec source_module_entries(Dir, Entries, Acc) -> result([file:filename()]) when
    Dir :: file:filename(), Entries :: [file:filename()], Acc :: [file:filename()].
source_module_entries(Dir, [Entry | Entries], Acc) ->
    Path = filename:join(Dir, Entry),
    case filelib:is_dir(Path) of
        true ->
            case source_module_files(Path) of
                {ok, Files} ->
                    source_module_entries(Dir, Entries, Files ++ Acc);
                Error = {error, _Reason} ->
                    Error
            end;
        false ->
            source_module_entries(Dir, Entries, maybe_add_source_module_file(Entry, Path, Acc))
    end;
source_module_entries(_Dir, [], Acc) ->
    {ok, Acc}.

%% @private
-spec maybe_add_source_module_file(Entry, Path, Acc) -> Acc2 when
    Entry :: file:filename(), Path :: file:filename(), Acc :: [file:filename()], Acc2 :: [file:filename()].
maybe_add_source_module_file(Entry, Path, Acc) ->
    case filename:extension(Entry) of
        ".erl" ->
            [Path | Acc];
        _Other ->
            Acc
    end.

%% @private
-spec generate_pages(Extras, Modules, ProjectRoot, AppDir, SourceDir, OutputDir, RenderOptions, Config) ->
    result([page()])
when
    Extras :: [binary()],
    Modules :: [module()],
    ProjectRoot :: file:filename_all(),
    AppDir :: file:filename_all(),
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Config :: doc_config().
generate_pages(Extras, Modules, ProjectRoot, AppDir, SourceDir, OutputDir, RenderOptions, Config) ->
    case render_extra_pages(Extras, AppDir, OutputDir, RenderOptions) of
        {ok, ExtraPages} ->
            case render_module_pages(Modules, SourceDir, OutputDir, RenderOptions, ProjectRoot, Config) of
                {ok, ModulePages} ->
                    Pages = maybe_add_index(Config, OutputDir, ExtraPages ++ ModulePages),
                    PagesWithAuxiliary = add_auxiliary_pages(OutputDir, Pages, RenderOptions),
                    write_pages(add_search_page(OutputDir, PagesWithAuxiliary), ProjectRoot, Config);
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec render_extra_pages(Extras, AppDir, OutputDir, RenderOptions) -> result([rendered_page()]) when
    Extras :: [binary()],
    AppDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_extra_pages([], _AppDir, _OutputDir, _RenderOptions) ->
    {ok, []};
render_extra_pages([Extra | Rest], AppDir, OutputDir, RenderOptions) ->
    case render_extra_page(Extra, AppDir, OutputDir, RenderOptions) of
        {ok, Page} ->
            case render_extra_pages(Rest, AppDir, OutputDir, RenderOptions) of
                {ok, Pages} ->
                    {ok, [Page | Pages]};
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec render_extra_page(Extra, AppDir, OutputDir, RenderOptions) -> result(rendered_page()) when
    Extra :: binary(),
    AppDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_extra_page(Extra, AppDir, OutputDir, RenderOptions) ->
    Source = normalize_path(filename:absname(binary_to_list(Extra), path_string(AppDir))),
    case file:read_file(Source) of
        {ok, Markdown} ->
            Title = title_from_path(Source),
            Output = filename:join(OutputDir, slug_from_path(Source) ++ ".html"),
            {ok, Page} = render_markdown_page(extra, Source, Output, Title, Markdown, RenderOptions),
            Body = maps:get(body, Page),
            PageDoc = source_or_rendered_doc(source_doc_intro(Markdown), page_search_doc(Page)),
            {ok, Page#{
                source_path => Extra,
                search_entries =>
                    [page_search_entry(<<"extras">>, Output, Title, PageDoc)] ++
                    source_section_search_entries(
                        output_ref(Output), page_section_title(Title, Body), <<"extras">>, Body, Markdown
                    )
            }};
        {error, Reason} ->
            {error, {extra, Source, Reason}}
    end.

%% @private
-spec render_module_pages(Modules, SourceDir, OutputDir, RenderOptions, ProjectRoot, Config) ->
    result([rendered_page()])
when
    Modules :: [module()],
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    ProjectRoot :: file:filename_all(),
    Config :: doc_config().
render_module_pages(Modules, SourceDir, OutputDir, RenderOptions, ProjectRoot, Config) ->
    case module_page_inputs(Modules, SourceDir, OutputDir) of
        {ok, Inputs} ->
            TypeIndex = type_index(Inputs),
            render_module_page_inputs(Inputs, RenderOptions, TypeIndex, ProjectRoot, Config, []);
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec module_page_inputs(Modules, SourceDir, OutputDir) -> result([module_page_input()]) when
    Modules :: [module()],
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all().
module_page_inputs(Modules, SourceDir, OutputDir) ->
    IncludeDir = filename:join(filename:dirname(path_string(SourceDir)), "include"),
    HeaderRecords = record_header_declarations(IncludeDir),
    module_page_inputs(Modules, SourceDir, OutputDir, HeaderRecords).

%% @private
-spec module_page_inputs(Modules, SourceDir, OutputDir, HeaderRecords) -> result([module_page_input()]) when
    Modules :: [module()],
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    HeaderRecords :: record_index().
module_page_inputs([], _SourceDir, _OutputDir, _HeaderRecords) ->
    {ok, []};
module_page_inputs([Module | Rest], SourceDir, OutputDir, HeaderRecords) ->
    case module_page_input(Module, SourceDir, OutputDir, HeaderRecords) of
        {ok, Input} ->
            case module_page_inputs(Rest, SourceDir, OutputDir, HeaderRecords) of
                {ok, Inputs} ->
                    {ok, [Input | Inputs]};
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

-spec module_page_input(Module, SourceDir, OutputDir, HeaderRecords) -> result(module_page_input()) when
    Module :: module(),
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    HeaderRecords :: record_index().
module_page_input(Module, SourceDir, OutputDir, HeaderRecords) ->
    case source_file(SourceDir, Module) of
        {ok, Source} ->
            case module_model(Source, SourceDir, HeaderRecords) of
                {ok, Model} ->
                    ModuleName = atom_to_binary(Module),
                    Output = filename:join(OutputDir, atom_to_list(Module) ++ ".html"),
                    {ok, #{
                        module => Module,
                        source => Source,
                        output => Output,
                        title => ModuleName,
                        model => Model
                    }};
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec render_module_page_inputs(Inputs, RenderOptions, TypeIndex, ProjectRoot, Config, Acc) ->
    result([rendered_page()])
when
    Inputs :: [module_page_input()],
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    TypeIndex :: type_index(),
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    Acc :: [rendered_page()].
render_module_page_inputs(
    [#{module := Module, source := Source, output := Output, title := ModuleName, model := Model} | Inputs],
    RenderOptions,
    TypeIndex,
    ProjectRoot,
    Config,
    Acc
) ->
    LinkContext = #{module => Module, source_url => source_file_link(Source, ProjectRoot, Config), types => TypeIndex},
    Markdown = module_markdown(Module, Model, RenderOptions, LinkContext),
    {ok, Page} = render_markdown_page(module, Source, Output, ModuleName, Markdown, RenderOptions),
    render_module_page_inputs(
        Inputs,
        RenderOptions,
        TypeIndex,
        ProjectRoot,
        Config,
        [
            Page#{
                search_entries => module_search_entries(
                    Module, Model, Output, module_doc_search_body(Page), RenderOptions
                ),
                module => Module,
                model => Model
            }
            | Acc
        ]
    );
render_module_page_inputs([], _RenderOptions, _TypeIndex, _ProjectRoot, _Config, Acc) ->
    {ok, lists:reverse(Acc)}.

%% @private
-spec type_index(Inputs) -> Index when Inputs :: [module_page_input()], Index :: type_index().
type_index(Inputs) ->
    maps:from_list([{Module, public_type_index(Types)} || #{module := Module, model := #{types := Types}} <- Inputs]).

%% @private
-spec public_type_index(Types) -> Index when Types :: [api_type()], Index :: #{type_id() => true}.
public_type_index(Types) ->
    maps:from_list([{{Name, Arity}, true} || #{name := Name, arity := Arity} <- Types]).

%% @private
-spec render_markdown_page(Kind, Source, Output, Title, Markdown, RenderOptions) -> {ok, rendered_page()} when
    Kind :: page_kind(),
    Source :: file:filename_all(),
    Output :: file:filename_all(),
    Title :: binary(),
    Markdown :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_markdown_page(Kind, Source, Output, Title, Markdown, RenderOptions) ->
    {ok, Body} = markdown:to_html_with_options(Markdown, RenderOptions),
    {ok, #{kind => Kind, source => Source, output => Output, title => Title, body => Body, search_entries => []}}.

%% @private
-spec maybe_add_index(Config, OutputDir, Pages) -> PagesWithIndex when
    Config :: doc_config(),
    OutputDir :: file:filename_all(),
    Pages :: [rendered_page()],
    PagesWithIndex :: [rendered_page()].
maybe_add_index(#{main := Main}, OutputDir, Pages) when is_binary(Main) ->
    case main_page(Main, Pages) of
        {ok, MainPage = #{source := Source, title := Title, body := Body}} ->
            Output = filename:join(OutputDir, "index.html"),
            IndexPage = #{
                kind => index,
                source => Source,
                output => Output,
                title => Title,
                body => Body,
                search_entries => []
            },
            [maybe_copy_source_path(MainPage, IndexPage) | Pages];
        not_found ->
            Pages
    end;
maybe_add_index(_Config, _OutputDir, Pages) ->
    Pages.

%% @private
-spec maybe_copy_source_path(SourcePage, TargetPage) -> Page when
    SourcePage :: rendered_page(), TargetPage :: rendered_page(), Page :: rendered_page().
maybe_copy_source_path(SourcePage, TargetPage) ->
    case maps:find(source_path, SourcePage) of
        {ok, SourcePath} ->
            TargetPage#{source_path => SourcePath};
        error ->
            TargetPage
    end.

%% @private
-spec add_auxiliary_pages(OutputDir, Pages, RenderOptions) -> PagesWithAuxiliary when
    OutputDir :: file:filename_all(),
    Pages :: [rendered_page()],
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    PagesWithAuxiliary :: [rendered_page()].
add_auxiliary_pages(OutputDir, Pages, RenderOptions) ->
    Pages ++ [api_reference_page(OutputDir, Pages, RenderOptions), not_found_page(OutputDir)].

%% @private
-spec api_reference_page(OutputDir, Pages, RenderOptions) -> Page when
    OutputDir :: file:filename_all(),
    Pages :: [rendered_page()],
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Page :: rendered_page().
api_reference_page(OutputDir, Pages, RenderOptions) ->
    Output = filename:join(OutputDir, "api-reference.html"),
    Title = <<"API Reference">>,
    Doc = <<"List of modules in this documentation.">>,
    #{
        kind => api_reference,
        source => Output,
        output => Output,
        title => Title,
        body => api_reference_body(Pages, RenderOptions),
        search_entries => [page_search_entry(<<"extras">>, Output, Title, Doc)]
    }.

%% @private
-spec api_reference_body(Pages, RenderOptions) -> Html when
    Pages :: [rendered_page()],
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Html :: binary().
api_reference_body(Pages, RenderOptions) ->
    Rows = [
        api_reference_module_row(Page, RenderOptions)
     || Page = #{kind := module} <- Pages
    ],
    iolist_to_binary([
        "<h1>API Reference <small class=\"app-vsn\">markdown v#1.0.0</small></h1>\n",
        "<section class=\"details-list\">\n",
        "<h2 id=\"modules\" class=\"section-heading\">Modules</h2>\n",
        "<div class=\"summary\">\n",
        Rows,
        "</div>\n",
        "</section>\n"
    ]).

%% @private
-spec api_reference_module_row(Page, RenderOptions) -> Html when
    Page :: rendered_page(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Html :: iodata().
api_reference_module_row(#{title := Title, output := Output, model := #{doc := Doc}}, RenderOptions) ->
    Href = markdown_util_encode:encode(path_binary(filename:basename(path_string(Output))), true),
    EscapedTitle = markdown_util_encode:encode(Title, true),
    [
        "<div class=\"summary-row\">\n",
        "<div class=\"summary-signature\"><a href=\"",
        Href,
        "\" translate=\"no\">",
        EscapedTitle,
        "</a></div>\n",
        summary_synopsis_html(Doc, RenderOptions),
        "</div>\n"
    ].

%% @private
-spec not_found_page(OutputDir) -> Page when OutputDir :: file:filename_all(), Page :: rendered_page().
not_found_page(OutputDir) ->
    Output = filename:join(OutputDir, "404.html"),
    #{
        kind => not_found,
        source => Output,
        output => Output,
        title => <<"404">>,
        body => not_found_body(),
        search_entries => []
    }.

%% @private
-spec not_found_body() -> Html when Html :: binary().
not_found_body() ->
    <<
        "<h1><span>Page not found</span></h1>\n",
        "<p>Sorry, but the page you were trying to get to does not exist. ",
        "You may want to try searching this site using the sidebar or using our ",
        "<a href=\"api-reference.html\">API Reference</a> page to find what you were looking for.</p>\n"
    >>.

%% @private
-spec add_search_page(OutputDir, Pages) -> PagesWithSearch when
    OutputDir :: file:filename_all(),
    Pages :: [rendered_page()],
    PagesWithSearch :: [rendered_page()].
add_search_page(OutputDir, Pages) ->
    Output = filename:join(OutputDir, "search.html"),
    Pages ++
        [
            #{
                kind => search,
                source => Output,
                output => Output,
                title => <<"Search">>,
                body => search_page_body(),
                search_entries => []
            }
        ].

%% @private
-spec search_entries(Pages) -> Entries when Pages :: [rendered_page()], Entries :: [search_entry()].
search_entries(Pages) ->
    lists:flatmap(fun search_entries_for_page/1, kind_pages(module, Pages)) ++
        lists:flatmap(fun search_entries_for_page/1, [Page || Page = #{kind := Kind} <- Pages, Kind =/= module]).

%% @private
-spec search_entries_for_page(Page) -> Entries when Page :: rendered_page(), Entries :: [search_entry()].
search_entries_for_page(#{kind := index}) ->
    [];
search_entries_for_page(#{kind := search}) ->
    [];
search_entries_for_page(#{search_entries := Entries}) ->
    Entries.

%% @private
-spec page_search_entry(Type, Output, Title, Doc) -> Entry when
    Type :: binary(),
    Output :: file:filename_all(),
    Title :: binary(),
    Doc :: binary(),
    Entry :: search_entry().
page_search_entry(Type, Output, Title, Doc) ->
    #{
        type => Type,
        title => Title,
        doc => Doc,
        ref => output_ref(Output)
    }.

%% @private
-spec module_search_entries(Module, Model, Output, Body, RenderOptions) -> Entries when
    Module :: module(),
    Model :: module_model(),
    Output :: file:filename_all(),
    Body :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Entries :: [search_entry()].
module_search_entries(Module, Model, Output, Body, RenderOptions) ->
    #{callbacks := Callbacks, doc := Doc, functions := Functions, types := Types} = Model,
    BaseRef = output_ref(Output),
    ModuleName = atom_to_binary(Module),
    ModuleEntry = #{
        type => module_search_type(Callbacks),
        title => ModuleName,
        doc => source_or_rendered_doc(source_doc_intro(Doc), module_search_intro(Body)),
        ref => BaseRef
    },
    [ModuleEntry] ++
        source_section_search_entries(BaseRef, ModuleName, <<"module">>, Body, Doc) ++
        lists:flatmap(
            fun(Function) -> function_search_entries(BaseRef, Module, Function, RenderOptions) end, Functions
        ) ++
        lists:flatmap(fun(Type) -> type_search_entries(BaseRef, Module, Type, RenderOptions) end, Types) ++
        lists:flatmap(
            fun(Callback) -> callback_search_entries(BaseRef, Module, Callback, RenderOptions) end, Callbacks
        ).

%% @private
-spec module_search_type(Callbacks) -> Type when Callbacks :: [api_callback()], Type :: binary().
module_search_type([]) ->
    <<"module">>;
module_search_type([_Callback | _Callbacks]) ->
    <<"behaviour">>.

%% @private
-spec module_search_intro(Body) -> Intro when Body :: binary(), Intro :: binary().
module_search_intro(Body) ->
    {IntroHtml, _Rest} = section_html_until_next_heading(html_after_first_h1(Body)),
    clean_search_html(IntroHtml).

%% @private
-spec page_search_doc(Page) -> Doc when Page :: rendered_page(), Doc :: binary().
page_search_doc(#{body := Body}) ->
    {IntroHtml, _Rest} = section_html_until_next_heading(Body),
    clean_search_html(IntroHtml).

%% @private
-spec module_doc_search_body(Page) -> Body when Page :: rendered_page(), Body :: binary().
module_doc_search_body(#{body := Body}) ->
    case first_generated_api_section(Body) of
        {Pos, _Length} ->
            binary:part(Body, 0, Pos);
        nomatch ->
            Body
    end.

%% @private
-spec first_generated_api_section(Body) -> Match when
    Body :: binary(), Match :: {non_neg_integer(), pos_integer()} | nomatch.
first_generated_api_section(Body) ->
    first_binary_match(
        [
            binary:match(Body, <<"<section id=\"summary\"">>),
            binary:match(Body, <<"<section id=\"types\"">>),
            binary:match(Body, <<"<section id=\"functions\"">>)
        ]
    ).

%% @private
-spec first_binary_match(Matches) -> Match when
    Matches :: [{non_neg_integer(), pos_integer()} | nomatch],
    Match :: {non_neg_integer(), pos_integer()} | nomatch.
first_binary_match(Matches) ->
    case [Match || Match = {_Pos, _Length} <- Matches] of
        [] ->
            nomatch;
        [First | Rest] ->
            lists:foldl(fun earlier_binary_match/2, First, Rest)
    end.

%% @private
-spec earlier_binary_match(Left, Right) -> Match when
    Left :: {non_neg_integer(), pos_integer()},
    Right :: {non_neg_integer(), pos_integer()},
    Match :: {non_neg_integer(), pos_integer()}.
earlier_binary_match({LeftPos, _LeftLength} = Left, {RightPos, _RightLength}) when LeftPos < RightPos ->
    Left;
earlier_binary_match(_Left, Right) ->
    Right.

%% @private
-spec page_section_title(Fallback, Body) -> Title when Fallback :: binary(), Body :: binary(), Title :: binary().
page_section_title(Fallback, Body) ->
    case first_h1_title(Body) of
        <<>> ->
            Fallback;
        Title ->
            Title
    end.

%% @private
-spec first_h1_title(Body) -> Title when Body :: binary(), Title :: binary().
first_h1_title(Body) ->
    case binary:match(Body, <<"<h1">>) of
        {Start, _StartLength} ->
            AfterStart = binary:part(Body, Start, byte_size(Body) - Start),
            case binary:match(AfterStart, <<"</h1>">>) of
                {End, CloseLength} ->
                    Heading = binary:part(AfterStart, 0, End + CloseLength),
                    clean_search_html(Heading);
                nomatch ->
                    <<>>
            end;
        nomatch ->
            <<>>
    end.

%% @private
-spec html_section_search_entries(BaseRef, ParentTitle, Type, Body) -> Entries when
    BaseRef :: binary(),
    ParentTitle :: binary(),
    Type :: binary(),
    Body :: binary(),
    Entries :: [search_entry()].
html_section_search_entries(BaseRef, ParentTitle, Type, Body) ->
    html_section_search_entries(BaseRef, ParentTitle, Type, Body, []).

%% @private
-spec html_section_search_entries(BaseRef, ParentTitle, Type, Body, Acc) -> Entries when
    BaseRef :: binary(),
    ParentTitle :: binary(),
    Type :: binary(),
    Body :: binary(),
    Acc :: [search_entry()],
    Entries :: [search_entry()].
html_section_search_entries(BaseRef, ParentTitle, Type, Body, Acc) ->
    case first_section_heading(Body) of
        {ok, Anchor, Title, AfterHeading} ->
            {SectionHtml, Rest} = section_html_until_next_heading(AfterHeading),
            Entry = #{
                type => Type,
                title => <<Title/bytes, " - ", ParentTitle/bytes>>,
                doc => clean_search_html(SectionHtml),
                ref => search_ref(BaseRef, Anchor)
            },
            html_section_search_entries(BaseRef, ParentTitle, Type, Rest, [Entry | Acc]);
        not_found ->
            lists:reverse(Acc)
    end.

%% @private
-spec source_section_search_entries(BaseRef, ParentTitle, Type, Body, SourceDoc) -> Entries when
    BaseRef :: binary(),
    ParentTitle :: binary(),
    Type :: binary(),
    Body :: binary(),
    SourceDoc :: binary(),
    Entries :: [search_entry()].
source_section_search_entries(BaseRef, ParentTitle, Type, Body, SourceDoc) ->
    HtmlEntries = html_section_search_entries(BaseRef, ParentTitle, Type, Body),
    source_section_search_entries(HtmlEntries, source_section_docs(SourceDoc)).

%% @private
-spec source_section_search_entries(HtmlEntries, SourceDocs) -> Entries when
    HtmlEntries :: [search_entry()], SourceDocs :: [binary()], Entries :: [search_entry()].
source_section_search_entries([Entry | Entries], [Doc | Docs]) ->
    [Entry#{doc => Doc} | source_section_search_entries(Entries, Docs)];
source_section_search_entries(Entries, []) ->
    Entries;
source_section_search_entries([], _Docs) ->
    [].

%% @private
-spec source_or_rendered_doc(SourceDoc, RenderedDoc) -> Doc when
    SourceDoc :: binary(), RenderedDoc :: binary(), Doc :: binary().
source_or_rendered_doc(SourceDoc, RenderedDoc) ->
    case trim_whitespace(SourceDoc) of
        <<>> ->
            RenderedDoc;
        Doc ->
            Doc
    end.

%% @private
-spec source_doc_intro(Doc) -> Intro when Doc :: binary(), Intro :: binary().
source_doc_intro(Doc) ->
    {Intro, _Sections} = source_doc_sections(Doc),
    Intro.

%% @private
-spec source_section_docs(Doc) -> Sections when Doc :: binary(), Sections :: [binary()].
source_section_docs(Doc) ->
    {_Intro, Sections} = source_doc_sections(Doc),
    Sections.

%% @private
-spec source_doc_sections(Doc) -> {Intro, Sections} when
    Doc :: binary(), Intro :: binary(), Sections :: [binary()].
source_doc_sections(Doc) ->
    Lines = binary:split(Doc, <<"\n">>, [global]),
    source_doc_sections(Lines, false, intro, [], [], []).

%% @private
-spec source_doc_sections(Lines, InFence, Mode, Current, Intro, Sections) -> {IntroDoc, SectionDocs} when
    Lines :: [binary()],
    InFence :: boolean(),
    Mode :: source_doc_mode(),
    Current :: [binary()],
    Intro :: [binary()],
    Sections :: [binary()],
    IntroDoc :: binary(),
    SectionDocs :: [binary()].
source_doc_sections([], _InFence, intro, Current, _Intro, Sections) ->
    {source_doc_text(lists:reverse(Current)), lists:reverse(Sections)};
source_doc_sections([], _InFence, section, Current, Intro, Sections) ->
    {source_doc_text(Intro), lists:reverse([source_doc_text(lists:reverse(Current)) | Sections])};
source_doc_sections([Line | Lines], InFence, Mode, Current, Intro, Sections) ->
    IsHeading = not InFence andalso source_section_heading(Line),
    InFence2 = source_fence_state(Line, InFence),
    case {IsHeading, Mode} of
        {true, intro} ->
            source_doc_sections(Lines, InFence2, section, [], lists:reverse(Current), Sections);
        {true, section} ->
            source_doc_sections(Lines, InFence2, section, [], Intro, [
                source_doc_text(lists:reverse(Current)) | Sections
            ]);
        {false, _Mode} ->
            source_doc_sections(Lines, InFence2, Mode, [Line | Current], Intro, Sections)
    end.

%% @private
-spec source_doc_text(Lines) -> Text when Lines :: [binary()], Text :: binary().
source_doc_text(Lines) ->
    trim_whitespace(iolist_to_binary(lists:join(<<"\n">>, normalize_source_search_lines(Lines)))).

%% @private
-spec normalize_source_search_lines(Lines) -> Normalized when Lines :: [binary()], Normalized :: [binary()].
normalize_source_search_lines(Lines) ->
    normalize_source_search_lines(Lines, false, []).

%% @private
-spec normalize_source_search_lines(Lines, InFence, Acc) -> Normalized when
    Lines :: [binary()],
    InFence :: boolean(),
    Acc :: [binary()],
    Normalized :: [binary()].
normalize_source_search_lines([Line | Lines], InFence, Acc) ->
    IsFenceLine = source_fence_line(Line),
    Line2 =
        case InFence orelse IsFenceLine of
            true ->
                Line;
            false ->
                normalize_source_search_line(Line)
        end,
    normalize_source_search_lines(Lines, source_fence_state(Line, InFence), [Line2 | Acc]);
normalize_source_search_lines([], _InFence, Acc) ->
    lists:reverse(Acc).

%% @private
-spec source_fence_line(Line) -> boolean() when Line :: binary().
source_fence_line(Line) ->
    case source_line_content(Line) of
        {ok, <<"```", _Rest/binary>>} ->
            true;
        {ok, <<"~~~", _Rest/binary>>} ->
            true;
        _Other ->
            false
    end.

%% @private
-spec normalize_source_search_line(Line) -> Normalized when Line :: binary(), Normalized :: binary().
normalize_source_search_line(Line) ->
    Stripped = strip_source_html_tags(Line),
    case Stripped =:= Line of
        true ->
            Line;
        false ->
            normalize_inline_whitespace(Stripped)
    end.

%% @private
-spec strip_source_html_tags(Line) -> Stripped when Line :: binary(), Stripped :: binary().
strip_source_html_tags(Line) ->
    iolist_to_binary(strip_source_html_tags(Line, [])).

%% @private
-spec strip_source_html_tags(Line, Acc) -> Stripped when
    Line :: binary(), Acc :: [byte()], Stripped :: [byte()].
strip_source_html_tags(<<>>, Acc) ->
    lists:reverse(Acc);
strip_source_html_tags(<<$<, Rest/binary>>, Acc) ->
    case source_html_tag(Rest) of
        {ok, AfterTag} ->
            strip_source_html_tags(AfterTag, [$\s | Acc]);
        error ->
            strip_source_html_tags(Rest, [$< | Acc])
    end;
strip_source_html_tags(<<Char, Rest/binary>>, Acc) ->
    strip_source_html_tags(Rest, [Char | Acc]).

%% @private
-spec source_html_tag(Binary) -> {ok, Rest} | error when Binary :: binary(), Rest :: binary().
source_html_tag(<<$/, Rest/binary>>) ->
    source_html_tag_name(Rest);
source_html_tag(Binary) ->
    source_html_tag_name(Binary).

%% @private
-spec source_html_tag_name(Binary) -> {ok, Rest} | error when Binary :: binary(), Rest :: binary().
source_html_tag_name(<<Char, Rest/binary>>) ->
    case html_tag_name_start(Char) of
        true ->
            source_html_tag_after_name(Rest);
        false ->
            error
    end;
source_html_tag_name(<<>>) ->
    error.

%% @private
-spec source_html_tag_after_name(Binary) -> {ok, Rest} | error when Binary :: binary(), Rest :: binary().
source_html_tag_after_name(<<Char, Rest/binary>>) ->
    case html_tag_name_char(Char) of
        true ->
            source_html_tag_after_name(Rest);
        false ->
            source_html_tag_tail(Char, Rest)
    end;
source_html_tag_after_name(<<>>) ->
    error.

%% @private
-spec source_html_tag_tail(Char, Rest) -> {ok, AfterTag} | error when
    Char :: byte(), Rest :: binary(), AfterTag :: binary().
source_html_tag_tail($>, Rest) ->
    {ok, Rest};
source_html_tag_tail($/, <<$>, Rest/binary>>) ->
    {ok, Rest};
source_html_tag_tail(Char, Rest) when Char =:= $\s orelse Char =:= $\t ->
    source_html_tag_until_close(Rest);
source_html_tag_tail(Char, Rest) when Char =:= $\n orelse Char =:= $\r ->
    source_html_tag_until_close(Rest);
source_html_tag_tail(_Char, _Rest) ->
    error.

%% @private
-spec source_html_tag_until_close(Binary) -> {ok, Rest} | error when Binary :: binary(), Rest :: binary().
source_html_tag_until_close(<<$>, Rest/binary>>) ->
    {ok, Rest};
source_html_tag_until_close(<<_Char, Rest/binary>>) ->
    source_html_tag_until_close(Rest);
source_html_tag_until_close(<<>>) ->
    error.

%% @private
-spec html_tag_name_start(Char) -> boolean() when Char :: byte().
html_tag_name_start(Char) when Char >= $A andalso Char =< $Z ->
    true;
html_tag_name_start(Char) when Char >= $a andalso Char =< $z ->
    true;
html_tag_name_start(_Char) ->
    false.

%% @private
-spec html_tag_name_char(Char) -> boolean() when Char :: byte().
html_tag_name_char(Char) when Char >= $A andalso Char =< $Z ->
    true;
html_tag_name_char(Char) when Char >= $a andalso Char =< $z ->
    true;
html_tag_name_char(Char) when Char >= $0 andalso Char =< $9 ->
    true;
html_tag_name_char($-) ->
    true;
html_tag_name_char(_Char) ->
    false.

%% @private
-spec source_section_heading(Line) -> boolean() when Line :: binary().
source_section_heading(Line) ->
    case source_line_content(Line) of
        {ok, Content} ->
            source_heading_level(Content) =:= 2 orelse source_heading_level(Content) =:= 3;
        indented_code ->
            false
    end.

%% @private
-spec source_heading_level(Line) -> Level when Line :: binary(), Level :: non_neg_integer().
source_heading_level(Line) ->
    source_heading_level(Line, 0).

%% @private
-spec source_heading_level(Line, Count) -> Level when
    Line :: binary(), Count :: non_neg_integer(), Level :: non_neg_integer().
source_heading_level(<<"#", Rest/binary>>, Count) when Count < 6 ->
    source_heading_level(Rest, Count + 1);
source_heading_level(<<>>, Count) ->
    Count;
source_heading_level(<<Char, _Rest/binary>>, Count) when Char =:= $\s orelse Char =:= $\t ->
    Count;
source_heading_level(_Line, _Count) ->
    0.

%% @private
-spec source_fence_state(Line, InFence) -> InFence2 when
    Line :: binary(), InFence :: boolean(), InFence2 :: boolean().
source_fence_state(Line, InFence) ->
    case source_line_content(Line) of
        {ok, <<"```", _Rest/binary>>} ->
            not InFence;
        {ok, <<"~~~", _Rest/binary>>} ->
            not InFence;
        _Other ->
            InFence
    end.

%% @private
-spec source_line_content(Line) -> {ok, Content} | indented_code when Line :: binary(), Content :: binary().
source_line_content(Line) ->
    source_line_content(Line, 0).

%% @private
-spec source_line_content(Line, Indent) -> {ok, Content} | indented_code when
    Line :: binary(), Indent :: non_neg_integer(), Content :: binary().
source_line_content(<<" ", Rest/binary>>, Indent) when Indent < 3 ->
    source_line_content(Rest, Indent + 1);
source_line_content(<<" ", _Rest/binary>>, 3) ->
    indented_code;
source_line_content(Line, _Indent) ->
    {ok, Line}.

%% @private
-spec first_section_heading(Body) -> Result when
    Body :: binary(),
    Result :: {ok, Anchor :: binary(), Title :: binary(), AfterHeading :: binary()} | not_found.
first_section_heading(Body) ->
    case first_section_heading_match(Body) of
        {Pos, Prefix, CloseTag} ->
            AfterPrefix = binary:part(Body, Pos + byte_size(Prefix), byte_size(Body) - Pos - byte_size(Prefix)),
            case binary:split(AfterPrefix, <<"\"">>) of
                [Anchor, AfterId] ->
                    case binary:match(AfterId, CloseTag) of
                        {End, CloseLength} ->
                            Title = heading_title(AfterId, Anchor),
                            AfterHeading = binary:part(
                                AfterId, End + CloseLength, byte_size(AfterId) - End - CloseLength
                            ),
                            {ok, Anchor, Title, AfterHeading};
                        nomatch ->
                            not_found
                    end;
                [_Unclosed] ->
                    not_found
            end;
        not_found ->
            not_found
    end.

%% @private
-spec first_section_heading_match(Body) -> Match when
    Body :: binary(),
    Match :: {non_neg_integer(), binary(), binary()} | not_found.
first_section_heading_match(Body) ->
    H2 = section_heading_match(Body, <<"<h2 id=\"">>, <<"</h2>">>),
    H3 = section_heading_match(Body, <<"<h3 id=\"">>, <<"</h3>">>),
    case {H2, H3} of
        {not_found, not_found} ->
            not_found;
        {{H2Pos, _H2Prefix, _H2Close} = Match, not_found} when is_integer(H2Pos) ->
            Match;
        {not_found, {H3Pos, _H3Prefix, _H3Close} = Match} when is_integer(H3Pos) ->
            Match;
        {{H2Pos, _H2Prefix, _H2Close} = Match, {H3Pos, _H3Prefix, _H3Close}} when H2Pos =< H3Pos ->
            Match;
        {_H2, Match} ->
            Match
    end.

%% @private
-spec section_heading_match(Body, Prefix, CloseTag) -> Match when
    Body :: binary(),
    Prefix :: binary(),
    CloseTag :: binary(),
    Match :: {non_neg_integer(), binary(), binary()} | not_found.
section_heading_match(Body, Prefix, CloseTag) ->
    case binary:match(Body, Prefix) of
        {Pos, _Length} ->
            {Pos, Prefix, CloseTag};
        nomatch ->
            not_found
    end.

%% @private
-spec section_html_until_next_heading(Body) -> {SectionHtml, Rest} when
    Body :: binary(), SectionHtml :: binary(), Rest :: binary().
section_html_until_next_heading(Body) ->
    case first_section_heading_match(Body) of
        {Pos, _Prefix, _CloseTag} ->
            {binary:part(Body, 0, Pos), binary:part(Body, Pos, byte_size(Body) - Pos)};
        not_found ->
            {Body, <<>>}
    end.

%% @private
-spec function_search_entries(BaseRef, Module, Function, RenderOptions) -> Entries when
    BaseRef :: binary(),
    Module :: module(),
    Function :: api_function(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Entries :: [search_entry()].
function_search_entries(BaseRef, Module, #{name := Name, arity := Arity, doc := Doc}, RenderOptions) ->
    Label = api_label(Name, Arity),
    api_search_entries(BaseRef, Module, <<"function">>, function_anchor(Name, Arity), Label, Doc, RenderOptions).

%% @private
-spec type_search_entries(BaseRef, Module, Type, RenderOptions) -> Entries when
    BaseRef :: binary(),
    Module :: module(),
    Type :: api_type(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Entries :: [search_entry()].
type_search_entries(BaseRef, Module, #{kind := Kind, name := Name, arity := Arity, doc := Doc}, RenderOptions) ->
    Label = api_label(Name, Arity),
    Type = api_type_search_type(Kind),
    api_search_entries(BaseRef, Module, Type, type_anchor(Name, Arity), Label, Doc, RenderOptions).

%% @private
-spec callback_search_entries(BaseRef, Module, Callback, RenderOptions) -> Entries when
    BaseRef :: binary(),
    Module :: module(),
    Callback :: api_callback(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Entries :: [search_entry()].
callback_search_entries(BaseRef, Module, #{name := Name, arity := Arity, doc := Doc}, RenderOptions) ->
    Label = api_label(Name, Arity),
    api_search_entries(BaseRef, Module, <<"callback">>, callback_anchor(Name, Arity), Label, Doc, RenderOptions).

%% @private
-spec api_type_search_type(Kind) -> Type when Kind :: type | opaque, Type :: binary().
api_type_search_type(type) ->
    <<"type">>;
api_type_search_type(opaque) ->
    <<"opaque">>.

%% @private
-spec api_search_entries(BaseRef, Module, Type, Anchor, Label, Doc, RenderOptions) -> Entries when
    BaseRef :: binary(),
    Module :: module(),
    Type :: binary(),
    Anchor :: binary(),
    Label :: binary(),
    Doc :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Entries :: [search_entry()].
api_search_entries(BaseRef, Module, Type, Anchor, Label, Doc, RenderOptions) ->
    ParentTitle = <<(atom_to_binary(Module))/bytes, ".", Label/bytes>>,
    Html = prefixed_doc_html(Doc, Anchor, RenderOptions),
    {IntroHtml, _Rest} = section_html_until_next_heading(Html),
    Entry = #{
        type => Type,
        title => ParentTitle,
        doc => source_or_rendered_doc(source_doc_intro(Doc), clean_search_html(IntroHtml)),
        ref => search_ref(BaseRef, Anchor)
    },
    [Entry | source_section_search_entries(BaseRef, ParentTitle, Type, Html, Doc)].

%% @private
-spec prefixed_doc_html(Doc, Prefix, RenderOptions) -> Html when
    Doc :: binary(),
    Prefix :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Html :: binary().
prefixed_doc_html(<<>>, _Prefix, _RenderOptions) ->
    <<>>;
prefixed_doc_html(Doc, Prefix, RenderOptions) ->
    {ok, Html} = markdown:to_html_with_options(Doc, RenderOptions),
    prefix_heading_ids(Html, Prefix).

%% @private
-spec html_after_first_h1(Body) -> Html when Body :: binary(), Html :: binary().
html_after_first_h1(Body) ->
    case binary:match(Body, <<"</h1>">>) of
        {End, CloseLength} ->
            binary:part(Body, End + CloseLength, byte_size(Body) - End - CloseLength);
        nomatch ->
            Body
    end.

%% @private
-spec prefix_heading_ids(Html, Prefix) -> Prefixed when Html :: binary(), Prefix :: binary(), Prefixed :: binary().
prefix_heading_ids(Html, Prefix) ->
    prefix_heading_ids(
        prefix_heading_ids(Html, <<"<h2 id=\"">>, <<"</h2>">>, Prefix), <<"<h3 id=\"">>, <<"</h3>">>, Prefix
    ).

%% @private
-spec prefix_heading_ids(Html, OpenTag, CloseTag, Prefix) -> Prefixed when
    Html :: binary(), OpenTag :: binary(), CloseTag :: binary(), Prefix :: binary(), Prefixed :: binary().
prefix_heading_ids(Html, OpenTag, CloseTag, Prefix) ->
    prefix_heading_ids(Html, OpenTag, CloseTag, Prefix, []).

%% @private
-spec prefix_heading_ids(Html, OpenTag, CloseTag, Prefix, Acc) -> Prefixed when
    Html :: binary(),
    OpenTag :: binary(),
    CloseTag :: binary(),
    Prefix :: binary(),
    Acc :: [iodata()],
    Prefixed :: binary().
prefix_heading_ids(Html, OpenTag, CloseTag, Prefix, Acc) ->
    case binary:match(Html, OpenTag) of
        {Start, OpenLength} ->
            BeforeAndOpen = binary:part(Html, 0, Start + OpenLength),
            AfterOpen = binary:part(Html, Start + OpenLength, byte_size(Html) - Start - OpenLength),
            case prefixed_heading_tail(AfterOpen, CloseTag, Prefix) of
                {ok, PrefixedId, Tail, Rest} ->
                    prefix_heading_ids(Rest, OpenTag, CloseTag, Prefix, [Tail, PrefixedId, BeforeAndOpen | Acc]);
                error ->
                    iolist_to_binary(lists:reverse([Html | Acc]))
            end;
        nomatch ->
            iolist_to_binary(lists:reverse([Html | Acc]))
    end.

%% @private
-spec prefixed_heading_tail(Html, CloseTag, Prefix) -> Result when
    Html :: binary(),
    CloseTag :: binary(),
    Prefix :: binary(),
    Result :: {ok, PrefixedId :: binary(), Tail :: binary(), Rest :: binary()} | error.
prefixed_heading_tail(Html, CloseTag, Prefix) ->
    case binary:split(Html, <<"\"">>) of
        [Id, AfterId] ->
            PrefixedId = <<Prefix/bytes, "-", Id/bytes>>,
            case binary:match(AfterId, CloseTag) of
                {CloseStart, CloseLength} ->
                    Tail = <<$", (binary:part(AfterId, 0, CloseStart + CloseLength))/bytes>>,
                    Rest = binary:part(
                        AfterId, CloseStart + CloseLength, byte_size(AfterId) - CloseStart - CloseLength
                    ),
                    {ok, PrefixedId, prefixed_heading_links(Tail, Id, PrefixedId), Rest};
                nomatch ->
                    error
            end;
        [_Unclosed] ->
            error
    end.

%% @private
-spec prefixed_heading_links(Html, Id, PrefixedId) -> Html2 when
    Html :: binary(), Id :: binary(), PrefixedId :: binary(), Html2 :: binary().
prefixed_heading_links(Html, Id, PrefixedId) ->
    binary:replace(Html, <<"href=\"#", Id/bytes, "\"">>, <<"href=\"#", PrefixedId/bytes, "\"">>, [global]).

%% @private
-spec output_ref(Output) -> Ref when Output :: file:filename_all(), Ref :: binary().
output_ref(Output) ->
    path_binary(filename:basename(path_string(Output))).

%% @private
-spec output_id(Output) -> Id when Output :: file:filename_all(), Id :: binary().
output_id(Output) ->
    path_binary(filename:basename(path_string(Output), ".html")).

%% @private
-spec search_ref(BaseRef, Anchor) -> Ref when BaseRef :: binary(), Anchor :: binary(), Ref :: binary().
search_ref(BaseRef, Anchor) ->
    <<BaseRef/bytes, "#", Anchor/bytes>>.

%% @private
-spec search_page_body() -> Html when Html :: binary().
search_page_body() ->
    iolist_to_binary([
        "<div id=\"search\">\n",
        "<h1><span></span></h1>\n",
        "<div class=\"loading\"><div></div><div></div><div></div><div></div></div>\n",
        "</div>\n"
    ]).

%% @private
-spec search_data_json(Entries) -> Json when Entries :: [search_entry()], Json :: binary().
search_data_json(Entries) ->
    iolist_to_binary(["{\"items\":[", json_entries(Entries), "]}"]).

%% @private
-spec sidebar_nodes_json(Pages) -> Json when Pages :: [rendered_page()], Json :: binary().
sidebar_nodes_json(Pages) ->
    iolist_to_binary([
        "{\"modules\":[",
        json_items([sidebar_module_node_json(Page) || Page <- kind_pages(module, Pages)]),
        "],\"extras\":[",
        json_items([sidebar_extra_node_json(Page) || Page <- sidebar_extra_pages(Pages)]),
        "],\"tasks\":[]}"
    ]).

%% @private
-spec sidebar_module_node_json(Page) -> Json when Page :: rendered_page(), Json :: iodata().
sidebar_module_node_json(#{
    module := Module,
    title := Title,
    model := #{callbacks := Callbacks, functions := Functions, types := Types}
}) ->
    Id = atom_to_binary(Module),
    [
        "{\"id\":",
        json_string(Id),
        ",\"deprecated\":false,\"group\":\"\",\"title\":",
        json_string(Title),
        ",\"sections\":[",
        json_items(module_sidebar_sections(Functions, Types, Callbacks)),
        "],\"nodeGroups\":[",
        json_items(module_sidebar_node_groups(Functions, Types, Callbacks)),
        "]}"
    ].

%% @private
-spec module_sidebar_sections(Functions, Types, Callbacks) -> Sections when
    Functions :: [api_function()],
    Types :: [api_type()],
    Callbacks :: [api_callback()],
    Sections :: [iodata()].
module_sidebar_sections([], [], []) ->
    [];
module_sidebar_sections(Functions, Types, Callbacks) ->
    [sidebar_section_json(<<"Summary">>, <<"summary">>)] ++
        module_sidebar_section(Types, <<"Types">>, <<"types">>) ++
        module_sidebar_section(Callbacks, <<"Callbacks">>, <<"callbacks">>) ++
        module_sidebar_section(Functions, <<"Functions">>, <<"functions">>).

%% @private
-spec module_sidebar_section(Items, Title, Anchor) -> Sections when
    Items :: [dynamic()], Title :: binary(), Anchor :: binary(), Sections :: [iodata()].
module_sidebar_section([], _Title, _Anchor) ->
    [];
module_sidebar_section(_Items, Title, Anchor) ->
    [sidebar_section_json(Title, Anchor)].

%% @private
-spec sidebar_section_json(Title, Anchor) -> Json when Title :: binary(), Anchor :: binary(), Json :: iodata().
sidebar_section_json(Title, Anchor) ->
    ["{\"id\":", json_string(Title), ",\"anchor\":", json_string(Anchor), "}"].

%% @private
-spec module_sidebar_node_groups(Functions, Types, Callbacks) -> Groups when
    Functions :: [api_function()],
    Types :: [api_type()],
    Callbacks :: [api_callback()],
    Groups :: [iodata()].
module_sidebar_node_groups(Functions, Types, Callbacks) ->
    module_sidebar_type_group(Types) ++ module_sidebar_callback_group(Callbacks) ++
        module_sidebar_function_group(Functions).

%% @private
-spec module_sidebar_type_group(Types) -> Groups when Types :: [api_type()], Groups :: [iodata()].
module_sidebar_type_group([]) ->
    [];
module_sidebar_type_group(Types) ->
    [sidebar_node_group_json(<<"Types">>, <<"types">>, [sidebar_type_node_json(Type) || Type <- Types])].

%% @private
-spec module_sidebar_function_group(Functions) -> Groups when
    Functions :: [api_function()], Groups :: [iodata()].
module_sidebar_function_group([]) ->
    [];
module_sidebar_function_group(Functions) ->
    [
        sidebar_node_group_json(
            <<"Functions">>, <<"functions">>, [sidebar_function_node_json(Function) || Function <- Functions]
        )
    ].

%% @private
-spec module_sidebar_callback_group(Callbacks) -> Groups when
    Callbacks :: [api_callback()], Groups :: [iodata()].
module_sidebar_callback_group([]) ->
    [];
module_sidebar_callback_group(Callbacks) ->
    [
        sidebar_node_group_json(
            <<"Callbacks">>, <<"callbacks">>, [sidebar_callback_node_json(Callback) || Callback <- Callbacks]
        )
    ].

%% @private
-spec sidebar_node_group_json(Name, Key, Nodes) -> Json when
    Name :: binary(), Key :: binary(), Nodes :: [iodata()], Json :: iodata().
sidebar_node_group_json(Name, Key, Nodes) ->
    [
        "{\"name\":",
        json_string(Name),
        ",\"nodes\":[",
        json_items(Nodes),
        "],\"key\":",
        json_string(Key),
        "}"
    ].

%% @private
-spec sidebar_type_node_json(Type) -> Json when Type :: api_type(), Json :: iodata().
sidebar_type_node_json(#{name := Name, arity := Arity}) ->
    sidebar_api_node_json(api_label(Name, Arity), type_summary_signature(Name, Arity), type_anchor(Name, Arity)).

%% @private
-spec sidebar_callback_node_json(Callback) -> Json when Callback :: api_callback(), Json :: iodata().
sidebar_callback_node_json(#{name := Name, arity := Arity, specs := Specs}) ->
    sidebar_api_node_json(
        api_label(Name, Arity), callback_summary_signature(Name, Arity, Specs), callback_anchor(Name, Arity)
    ).

%% @private
-spec sidebar_function_node_json(Function) -> Json when Function :: api_function(), Json :: iodata().
sidebar_function_node_json(#{name := Name, arity := Arity, specs := Specs}) ->
    sidebar_api_node_json(
        api_label(Name, Arity), function_summary_signature(Name, Arity, Specs), function_anchor(Name, Arity)
    ).

%% @private
-spec sidebar_api_node_json(Id, Title, Anchor) -> Json when
    Id :: binary(), Title :: binary(), Anchor :: binary(), Json :: iodata().
sidebar_api_node_json(Id, Title, Anchor) ->
    [
        "{\"id\":",
        json_string(Id),
        ",\"deprecated\":false,\"title\":",
        json_string(Title),
        ",\"anchor\":",
        json_string(Anchor),
        "}"
    ].

%% @private
-spec sidebar_extra_pages(Pages) -> Extras when Pages :: [rendered_page()], Extras :: [rendered_page()].
sidebar_extra_pages(Pages) ->
    [Page || Page = #{kind := api_reference} <- Pages] ++ [Page || Page = #{kind := extra} <- Pages].

%% @private
-spec sidebar_extra_node_json(Page) -> Json when Page :: rendered_page(), Json :: iodata().
sidebar_extra_node_json(#{output := Output, title := Title, body := Body} = Page) ->
    Id = output_id(Output),
    [
        "{\"id\":",
        json_string(Id),
        ",\"group\":\"\",\"title\":",
        json_string(Title),
        ",\"headers\":[",
        json_items(sidebar_extra_headers(Page, Body)),
        "]}"
    ].

%% @private
-spec sidebar_extra_headers(Page, Body) -> Headers when
    Page :: rendered_page(), Body :: binary(), Headers :: [iodata()].
sidebar_extra_headers(#{kind := api_reference}, _Body) ->
    [sidebar_section_json(<<"Modules">>, <<"modules">>)];
sidebar_extra_headers(_Page, Body) ->
    html_heading_headers(Body).

%% @private
-spec html_heading_headers(Body) -> Headers when Body :: binary(), Headers :: [iodata()].
html_heading_headers(Body) ->
    html_heading_headers(Body, []).

%% @private
-spec html_heading_headers(Body, Acc) -> Headers when Body :: binary(), Acc :: [iodata()], Headers :: [iodata()].
html_heading_headers(Body, Acc) ->
    case first_heading_body(Body) of
        {ok, Anchor, Rest} ->
            Title = heading_title(Rest, Anchor),
            html_heading_headers(Rest, [sidebar_section_json(Title, Anchor) | Acc]);
        not_found ->
            lists:reverse(Acc)
    end.

%% @private
-spec first_heading_body(Body) -> {ok, Anchor, Rest} | not_found when
    Body :: binary(), Anchor :: binary(), Rest :: binary().
first_heading_body(Body) ->
    H2 = binary:match(Body, <<"<h2 id=\"">>),
    H3 = binary:match(Body, <<"<h3 id=\"">>),
    case first_heading_match(H2, H3) of
        {Pos, PrefixLength} ->
            AfterPrefix = binary_part(Body, Pos + PrefixLength, byte_size(Body) - Pos - PrefixLength),
            case binary:split(AfterPrefix, <<"\"">>) of
                [Anchor, Rest] ->
                    {ok, Anchor, Rest};
                [_Unclosed] ->
                    not_found
            end;
        not_found ->
            not_found
    end.

%% @private
-spec first_heading_match(H2, H3) -> {Pos, Length} | not_found when
    H2 :: nomatch | {non_neg_integer(), pos_integer()},
    H3 :: nomatch | {non_neg_integer(), pos_integer()},
    Pos :: non_neg_integer(),
    Length :: pos_integer().
first_heading_match(nomatch, nomatch) ->
    not_found;
first_heading_match({Pos, Length}, nomatch) ->
    {Pos, Length};
first_heading_match(nomatch, {Pos, Length}) ->
    {Pos, Length};
first_heading_match({H2Pos, H2Length}, {H3Pos, _H3Length}) when H2Pos =< H3Pos ->
    {H2Pos, H2Length};
first_heading_match({_H2Pos, _H2Length}, {H3Pos, H3Length}) ->
    {H3Pos, H3Length}.

%% @private
-spec heading_title(Rest, Anchor) -> Title when Rest :: binary(), Anchor :: binary(), Title :: binary().
heading_title(Rest, Anchor) ->
    case binary:split(Rest, <<"<span class=\"text\">">>) of
        [_Before, SpanRest] ->
            case binary:split(SpanRest, <<"</span>">>) of
                [TitleHtml, _After] ->
                    strip_html_tags(TitleHtml);
                [_Unclosed] ->
                    Anchor
            end;
        [_NoSpan] ->
            Anchor
    end.

%% @private
-spec strip_html_tags(Html) -> Text when Html :: binary(), Text :: binary().
strip_html_tags(Html) ->
    iolist_to_binary(strip_html_tags(Html, [])).

%% @private
-spec strip_html_tags(Html, Acc) -> Text when Html :: binary(), Acc :: [byte()], Text :: [byte()].
strip_html_tags(<<>>, Acc) ->
    lists:reverse(Acc);
strip_html_tags(<<$<, Rest/binary>>, Acc) ->
    case binary:match(Rest, <<">">>) of
        {Pos, 1} ->
            AfterTag = binary_part(Rest, Pos + 1, byte_size(Rest) - Pos - 1),
            strip_html_tags(AfterTag, Acc);
        nomatch ->
            lists:reverse(Acc)
    end;
strip_html_tags(<<Char, Rest/binary>>, Acc) ->
    strip_html_tags(Rest, [Char | Acc]).

%% @private
-spec clean_search_html(Html) -> Text when Html :: binary(), Text :: binary().
clean_search_html(Html) ->
    normalize_search_whitespace(strip_html_tags_with_spaces(Html)).

%% @private
-spec strip_html_tags_with_spaces(Html) -> Text when Html :: binary(), Text :: binary().
strip_html_tags_with_spaces(Html) ->
    iolist_to_binary(strip_html_tags_with_spaces(Html, [])).

%% @private
-spec strip_html_tags_with_spaces(Html, Acc) -> Text when
    Html :: binary(), Acc :: [byte()], Text :: [byte()].
strip_html_tags_with_spaces(<<>>, Acc) ->
    lists:reverse(Acc);
strip_html_tags_with_spaces(<<$<, Rest/binary>>, Acc) ->
    case binary:match(Rest, <<">">>) of
        {Pos, 1} ->
            AfterTag = binary_part(Rest, Pos + 1, byte_size(Rest) - Pos - 1),
            strip_html_tags_with_spaces(AfterTag, [$\s | Acc]);
        nomatch ->
            lists:reverse(Acc)
    end;
strip_html_tags_with_spaces(<<Char, Rest/binary>>, Acc) ->
    strip_html_tags_with_spaces(Rest, [Char | Acc]).

%% @private
-spec normalize_search_whitespace(Text) -> Normalized when Text :: binary(), Normalized :: binary().
normalize_search_whitespace(Text) ->
    trim_whitespace(re:replace(Text, <<"\\s+">>, <<" ">>, [global, unicode, {return, binary}])).

%% @private
-spec json_entries(Entries) -> Json when Entries :: [search_entry()], Json :: iodata().
json_entries([Entry]) ->
    json_entry(Entry);
json_entries([Entry | Entries]) ->
    [json_entry(Entry), ",", json_entries(Entries)];
json_entries([]) ->
    [].

%% @private
-spec json_items(Items) -> Json when Items :: [iodata()], Json :: iodata().
json_items([Item]) ->
    Item;
json_items([Item | Items]) ->
    [Item, ",", json_items(Items)];
json_items([]) ->
    [].

%% @private
-spec json_entry(Entry) -> Json when Entry :: search_entry(), Json :: iodata().
json_entry(#{type := Type, title := Title, doc := Doc, ref := Ref}) ->
    [
        "{\"type\":",
        json_string(Type),
        ",\"title\":",
        json_string(Title),
        ",\"doc\":",
        json_string(Doc),
        ",\"ref\":",
        json_string(Ref),
        "}"
    ].

%% @private
-spec json_string(Value) -> Json when Value :: binary(), Json :: iodata().
json_string(Value) ->
    [$", json_string_bytes(Value), $"].

%% @private
-spec json_string_bytes(Value) -> Json when Value :: binary(), Json :: iodata().
json_string_bytes(<<>>) ->
    [];
json_string_bytes(<<$", Rest/binary>>) ->
    [$\\, $", json_string_bytes(Rest)];
json_string_bytes(<<$\\, Rest/binary>>) ->
    [$\\, $\\, json_string_bytes(Rest)];
json_string_bytes(<<$\b, Rest/binary>>) ->
    [$\\, $b, json_string_bytes(Rest)];
json_string_bytes(<<$\f, Rest/binary>>) ->
    [$\\, $f, json_string_bytes(Rest)];
json_string_bytes(<<$\n, Rest/binary>>) ->
    [$\\, $n, json_string_bytes(Rest)];
json_string_bytes(<<$\r, Rest/binary>>) ->
    [$\\, $r, json_string_bytes(Rest)];
json_string_bytes(<<$\t, Rest/binary>>) ->
    [$\\, $t, json_string_bytes(Rest)];
json_string_bytes(<<$<, Rest/binary>>) ->
    ["\\u003C", json_string_bytes(Rest)];
json_string_bytes(<<$>, Rest/binary>>) ->
    ["\\u003E", json_string_bytes(Rest)];
json_string_bytes(<<Char, Rest/binary>>) when Char < 16 ->
    ["\\u000", hex_digit(Char), json_string_bytes(Rest)];
json_string_bytes(<<Char, Rest/binary>>) when Char < 32 ->
    ["\\u00", hex_byte(Char), json_string_bytes(Rest)];
json_string_bytes(<<Char, Rest/binary>>) ->
    [Char, json_string_bytes(Rest)].

%% @private
-spec hex_byte(Byte) -> Hex when Byte :: byte(), Hex :: [byte()].
hex_byte(Byte) ->
    [hex_digit(Byte bsr 4), hex_digit(Byte band 15)].

%% @private
-spec hex_digit(Nibble) -> Hex when Nibble :: 0..15, Hex :: byte().
hex_digit(Nibble) when Nibble < 10 ->
    $0 + Nibble;
hex_digit(Nibble) ->
    $A + Nibble - 10.

%% @private
-spec html_runtime_script(SearchDataHref) -> Script when SearchDataHref :: binary(), Script :: binary().
html_runtime_script(SearchDataHref) ->
    iolist_to_binary([
        tooltip_runtime_script(),
        <<"\n">>,
        copy_button_runtime_script(),
        <<"\n">>,
        sidebar_runtime_script(),
        <<"\n">>,
        search_runtime_script(SearchDataHref),
        <<"\n">>,
        quick_switch_runtime_script(),
        <<"\n">>,
        swup_runtime_script()
    ]).

%% @private
-spec tooltip_runtime_script() -> Script when Script :: binary().
tooltip_runtime_script() ->
    <<
        "(function(){\n",
        "var selector=\".content a:not([data-no-tooltip=\\\"\\\"])\";",
        "var shown=\"tooltip-shown\";var settingsKey=\"ex_doc:settings\";",
        "var minWidth=768;var minHeight=450;var hoverDelay=100;var bottomSpacing=40;var spacing=10;",
        "var currentLink=null;var hoverTimer=null;var cancelHint=null;var readyAttr=\"data-tooltip-ready\";",
        "var headingTags=[\"H1\",\"H2\",\"H3\",\"H4\",\"H5\",\"H6\"];\n",
        "function settings(){try{return JSON.parse(localStorage.getItem(settingsKey)||\"{}\");}",
        "catch(_error){return {};}}\n",
        "function contentInner(){return document.querySelector(\".content-inner\");}\n",
        "function text(value){return (value||\"\").toString().trim();}\n",
        "function currentDir(){return window.location.pathname.replace(/\\/[^\\/]*$/,\n",
        "\"/\");}\n",
        "function localUrl(href){try{var target=new URL(href,window.location.href);",
        "return target.protocol===window.location.protocol&&target.host===window.location.host&&",
        "target.pathname.replace(/\\/[^\\/]*$/,\"/\")===currentDir()?target:null;}",
        "catch(_error){return null;}}\n",
        "function supportedHash(target){return !target.hash||/#[^#]*\\/\\d+(?:-[^#]+)?$/.test(target.hash);}\n",
        "function samePage(target){return target.pathname===window.location.pathname;}\n",
        "function validHintTarget(href){var target=localUrl(href);if(!target){return null;}",
        "if(!target.pathname.match(/\\.html$/)||samePage(target)||!supportedHash(target)){return null;}",
        "return target;}\n",
        "function hintHref(target){var next=new URL(target.href);next.search=\"?hint=true\";return next.href;}\n",
        "function tooltip(){var root=document.querySelector(\".tooltip\");if(root){return root;}",
        "var inner=contentInner();if(!inner){return null;}root=document.createElement(\"div\");",
        "root.className=\"tooltip\";root.innerHTML=\"<div class=\\\"tooltip-body\\\"></div>\";",
        "inner.appendChild(root);return root;}\n",
        "function hideTooltip(){clearTimeout(hoverTimer);if(cancelHint){cancelHint();cancelHint=null;}",
        "currentLink=null;var root=document.querySelector(\".tooltip\");if(root){root.classList.remove(shown);}}\n",
        "function escapeHtml(value){return text(value).replace(/&/g,\"&amp;\").replace(/</g,\"&lt;\").",
        "replace(/>/g,\"&gt;\").replace(/\\\"/g,\"&quot;\");}\n",
        "function renderBody(hint){var version=hint.version?\"<div class=\\\"version-info\\\" translate=\\\"no\\\">\"+",
        "escapeHtml(hint.version)+\"</div>\":\"\";if(hint.kind===\"plain\"){return ",
        "\"<section class=\\\"docstring docstring-plain\\\">\"+hint.description+\"</section>\";}",
        "var header=\"<div class=\\\"detail-header\\\"><h1 class=\\\"signature\\\"><span translate=\\\"no\\\">\"+",
        "escapeHtml(hint.title)+\"</span>\"+version+\"</h1></div>\";",
        "return header+(hint.description?\"<section class=\\\"docstring\\\">\"+hint.description+",
        "\"</section>\":\"\");}\n",
        "function relativeRect(elementRect,containerRect){return {top:elementRect.top-containerRect.top,",
        "bottom:elementRect.bottom-containerRect.top,left:elementRect.left-containerRect.left,",
        "right:elementRect.right-containerRect.left,width:elementRect.width,height:elementRect.height};}\n",
        "function positionTooltip(root){if(!currentLink){return;}var inner=contentInner();if(!inner){return;}",
        "var linkRect=currentLink.getBoundingClientRect();var innerRect=inner.getBoundingClientRect();",
        "var tipRect=root.getBoundingClientRect();var rect=relativeRect(linkRect,innerRect);",
        "root.style.left=(linkRect.left+tipRect.width+spacing<window.innerWidth?rect.left:",
        "Math.max(rect.right-tipRect.width,spacing))+\"px\";root.style.right=\"auto\";",
        "root.style.top=(linkRect.bottom+tipRect.height+bottomSpacing<window.innerHeight?",
        "rect.bottom+spacing:rect.top-tipRect.height-spacing)+\"px\";}\n",
        "function renderTooltip(hint){if(!hint||!currentLink){return;}var root=tooltip();if(!root){return;}",
        "root.querySelector(\".tooltip-body\").innerHTML=renderBody(hint);positionTooltip(root);",
        "root.classList.add(shown);}\n",
        "function loadHint(target){var src=hintHref(target);return new Promise(function(resolve,reject){",
        "var iframe=document.createElement(\"iframe\");iframe.src=src;iframe.style.display=\"none\";",
        "var timeout=setTimeout(function(){cleanup();reject(new Error(\"missing hint\"));},2000);",
        "function cleanup(){clearTimeout(timeout);iframe.remove();",
        "window.removeEventListener(\"message\",onMessage);cancelHint=null;}",
        "function onMessage(event){var data=event.data||{};if(data.href===src){cleanup();resolve(data.hint);}}",
        "cancelHint=function(){cleanup();reject(new Error(\"cancelled\"));};",
        "window.addEventListener(\"message\",onMessage);document.body.appendChild(iframe);});}\n",
        "function hoverStart(event){if(window.innerWidth<minWidth||window.innerHeight<minHeight||",
        "settings().tooltips===false){return;}var target=validHintTarget(event.currentTarget.href);",
        "if(!target){return;}currentLink=event.currentTarget;hoverTimer=setTimeout(function(){",
        "loadHint(target).then(renderTooltip).catch(function(){});},hoverDelay);}\n",
        "function projectVersion(){var meta=document.querySelector(\"meta[name=project]\");",
        "return meta?text(meta.getAttribute(\"content\")):\"\";}\n",
        "function firstParagraphHtml(root,selectors){for(var i=0;i<selectors.length;i++){",
        "var found=root.querySelector(selectors[i]);if(found){return found.innerHTML.trim();}}return \"\";}\n",
        "function firstBlockHtml(root,selectors){for(var i=0;i<selectors.length;i++){",
        "var found=root.querySelector(selectors[i]);if(found){return found.outerHTML.trim();}}return \"\";}\n",
        "function headingPreview(element){var div=document.createElement(\"div\");var node=element;",
        "div.appendChild(node.cloneNode(true));while((node=node.nextSibling)){",
        "if(node.nodeType===1&&headingTags.indexOf(node.tagName)!==-1&&node.tagName<=element.tagName){break;}",
        "div.appendChild(node.cloneNode(true));}return div;}\n",
        "function hintElementFromHash(){var hash=window.location.hash.replace(/^#/,\"\");",
        "if(!hash){return null;}var element=document.getElementById(hash);if(!element){return null;}",
        "if(element.matches(\".detail\")){return element;}",
        "if(headingTags.indexOf(element.tagName)!==-1){return headingPreview(element);}return null;}\n",
        "function parentAnchor(){return window.location.hash.replace(/^#/,\"\").replace(/-[^-]+$/,\"\");}\n",
        "function extractDetailHint(element){var heading=element.querySelector(\"h1.signature\");",
        "if(!heading){return null;}return {kind:\"function\",title:text(heading.textContent),",
        "description:firstParagraphHtml(element,[\".docstring > p\"]),version:projectVersion()};}\n",
        "function extractSectionHint(element){var heading=element.querySelector(\"h1,h2,h3,h4,h5,h6\");",
        "if(!heading){return null;}var title=text(heading.textContent);var parent=parentAnchor();",
        "if(parent&&parent!==window.location.hash.replace(/^#/,\"\")){title=title+\" - \"+parent;}",
        "return {kind:\"function\",title:title,",
        "description:firstBlockHtml(element,[\"p\",\"pre\",\"ul\",\"ol\",\"table\"]),",
        "version:projectVersion()};}\n",
        "function extractModuleHint(){var inner=contentInner();if(!inner){return null;}",
        "var heading=inner.querySelector(\"#top-content h1 > span[translate=no]\")||",
        "inner.querySelector(\"#top-content h1\");if(!heading){return null;}",
        "return {kind:\"module\",title:text(heading.textContent),",
        "description:firstParagraphHtml(inner,[\"#moduledoc p\",\"#top-content > p\",\"#top-content p\"]),",
        "version:projectVersion()};}\n",
        "function maybePostHint(){var params=new URLSearchParams(window.location.search);",
        "if(params.get(\"hint\")!==\"true\"||window.parent===window){return false;}",
        "var element=hintElementFromHash();var hint=window.location.hash?",
        "(element&&(element.matches(\".detail\")?extractDetailHint(element):",
        "extractSectionHint(element))):extractModuleHint();",
        "if(hint){window.parent.postMessage({href:window.location.href,",
        "hint:hint},\"*\");}var inner=contentInner();if(inner){inner.replaceChildren();}return true;}\n",
        "function init(){if(maybePostHint()){return;}var links=document.querySelectorAll(selector);",
        "for(var i=0;i<links.length;i++){if(links[i].getAttribute(readyAttr)===\"true\"){continue;}",
        "if(validHintTarget(links[i].href)){links[i].setAttribute(readyAttr,\"true\");",
        "links[i].addEventListener(\"mouseenter\",hoverStart);",
        "links[i].addEventListener(\"mouseleave\",hideTooltip);}}}\n",
        "window.addEventListener(\"exdoc:loaded\",init);",
        "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",init);}",
        "else{init();}\n",
        "})();\n"
    >>.

%% @private
-spec copy_button_runtime_script() -> Script when Script :: binary().
copy_button_runtime_script() ->
    <<
        "(function(){\n",
        "var template=null;var clicked=\"clicked\";var delay=3000;\n",
        "var buttonHtml=\"<button class=\\\"copy-button\\\" type=\\\"button\\\">\"+",
        "\"<svg role=\\\"img\\\" aria-label=\\\"copy\\\" viewBox=\\\"0 0 24 24\\\" ",
        "fill=\\\"currentColor\\\">\"+",
        "\"<path d=\\\"M0 0h24v24H0z\\\" fill=\\\"none\\\"></path>\"+",
        "\"<path d=\\\"M16 1H4c-1.1 0-2 .9-2 2v14h2V3h12V1zm3 4H8c-1.1 0-2 .9-2 ",
        "2v14c0 1.1.9 2 2 2h11c1.1 0 2-.9 2-2V7c0-1.1-.9-2-2-2zm0 ",
        "16H8V7h11v14z\\\"></path></svg>\"+",
        "\"<svg aria-live=\\\"polite\\\" role=\\\"img\\\" aria-label=\\\"copied\\\" ",
        "viewBox=\\\"0 0 24 24\\\" fill=\\\"currentColor\\\">\"+",
        "\"<path d=\\\"M21,7L9,19L3.5,13.5L4.91,12.09L9,16.17L19.59,5.59L21,7Z\\\">",
        "</path></svg></button>\";\n",
        "function buttonTemplate(){if(template){return template;}var wrapper=document.createElement(\"div\");",
        "wrapper.innerHTML=buttonHtml;template=wrapper.firstChild;return template;}\n",
        "function copyText(pre){var code=pre.firstElementChild;if(!code){return \"\";}",
        "var children=Array.prototype.slice.call(code.children);var source=children.length?children:[code];",
        "return source.filter(function(element){return !(element.classList&&",
        "element.classList.contains(\"unselectable\")&&element.textContent===\"$ \");}).",
        "map(function(element){return element.textContent;}).join(\"\");}\n",
        "function eligible(pre){var code=pre.firstElementChild;return code&&",
        "code.tagName.toLowerCase()===\"code\"&&!pre.querySelector(\".copy-button\");}\n",
        "function addCopyButton(pre){if(!eligible(pre)){return;}var button=buttonTemplate().cloneNode(true);",
        "pre.appendChild(button);var timeout=null;button.addEventListener(\"click\",function(){",
        "clearTimeout(timeout);navigator.clipboard.writeText(copyText(pre));button.classList.add(clicked);",
        "button.disabled=true;timeout=setTimeout(function(){button.classList.remove(clicked);",
        "button.disabled=false;},delay);});}\n",
        "function initCopyButtons(){if(!(\"clipboard\" in navigator)){return;}var blocks=document.querySelectorAll(",
        "\"pre\");for(var i=0;i<blocks.length;i++){addCopyButton(blocks[i]);}}\n",
        "window.addEventListener(\"exdoc:loaded\",initCopyButtons);",
        "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",initCopyButtons);}",
        "else{initCopyButtons();}\n",
        "})();\n"
    >>.

%% @private
-spec search_runtime_script(SearchDataHref) -> Script when SearchDataHref :: binary(), Script :: binary().
search_runtime_script(SearchDataHref) ->
    iolist_to_binary([
        <<
            "(function(){\n",
            "var topSearchReady=\"data-search-ready\";var documentClickReady=false;",
            "var shortcutsReady=false;var notifyingSearch=false;\n",
            "function text(value){return (value || \"\").toString();}\n",
            "function normalize(value){return text(value).toLowerCase();}\n",
            "function rawTerms(value){return normalize(value).trim().split(/\\s+/).filter(Boolean);}\n",
            "function docTrim(term){return term.replace(/^[^@:\\w]+/,\"\").replace(/[^\\?\\!\\w]+$/,\n",
            "\"\");}\n",
            "function stemTerm(term){var rules=[[\"ational\",\"ate\"],[\"tional\",\"tion\"],[\"ization\",\"ize\"],",
            "[\"iveness\",\"ive\"],[\"fulness\",\"ful\"],[\"ousness\",\"ous\"],[\"ating\",\"\"],[\"ated\",\"\"],",
            "[\"ator\",\"\"],[\"ates\",\"\"],[\"ate\",\"\"],[\"ic\",\"\"]];",
            "for(var i=0;i<rules.length;i++){var suffix=rules[i][0];if(term.length>suffix.length+2&&",
            "term.endsWith(suffix)){return term.slice(0,-suffix.length)+rules[i][1];}}",
            "if(term.length>4&&term.endsWith(\"ing\")){return term.slice(0,-3);}",
            "if(term.length>3&&term.endsWith(\"ed\")){return term.slice(0,-2);}",
            "return term;}\n",
            "function tokenParts(token){var parts=[token];var arity=/\\/\\d+$/.test(token);",
            "var splitOn=/[:.]/;var value=token.replace(/^[.,;?!]+|[.,;]+$/g,\"\");",
            "if(value.charAt(0)===\"`\"&&value.charAt(value.length-1)===\"`\"){value=value.slice(1,-1);}",
            "if(arity){var withoutArity=token.replace(/\\/\\d+$/,\n",
            "\"\");parts.push(withoutArity);var names=withoutArity.split(splitOn);",
            "if(names.length>1){names.forEach(function(part){parts.push(part);});",
            "var withArity=token.split(splitOn);parts.push(withArity[withArity.length-1]);}",
            "value=names[names.length-1];}else if(value.charAt(0)===\"@\"||value.charAt(0)===\":\"){",
            "value=value.slice(1);parts.push(value);}value.split(/_|-/).forEach(function(part){",
            "if(part!==value){parts.push(part);}});return parts;}\n",
            "function addToken(tokens,seen,token){var trimmed=docTrim(token);if(!trimmed){return;}",
            "var stemmed=stemTerm(trimmed);[trimmed,stemmed].forEach(function(value){",
            "if(value&&!seen[value]){seen[value]=true;tokens.push(value);}});}\n",
            "function addSearchTerm(tokens,seen,token){var trimmed=docTrim(token);if(!trimmed){return;}",
            "var stemmed=stemTerm(trimmed);if(stemmed&&!seen[stemmed]){seen[stemmed]=true;tokens.push(stemmed);}}\n",
            "function tokens(value){var found=[];var seen={};rawTerms(value).forEach(function(term){",
            "tokenParts(term).forEach(function(part){addToken(found,seen,part);});});return found;}\n",
            "function terms(query){var found=[];var seen={};rawTerms(query).forEach(function(term){",
            "addSearchTerm(found,seen,term);});return found;}\n",
            "function data(){return window.searchData&&Array.isArray(window.searchData.items)?",
            "window.searchData:{items:[]};}\n",
            "function itemIndex(item){if(item._markdownSearchIndex){return item._markdownSearchIndex;}",
            "return item._markdownSearchIndex={title:tokens(item.title),doc:tokens(item.doc),",
            "type:tokens(item.type)};}\n",
            "function hasTerm(tokens,term){return tokens.indexOf(term)!==-1;}\n",
            "function termCount(value,term){var count=0;rawTerms(value).forEach(function(raw){",
            "tokenParts(raw).forEach(function(part){var trimmed=docTrim(part);",
            "if(trimmed&&stemTerm(trimmed)===term){count++;}});});return count;}\n",
            "function extraTermScore(count){return Math.min(Math.max(count-1,0),2)*0.4;}\n",
            "function wordCount(value){return rawTerms(value).length;}",
            "function docScoreNormalizer(item){return Math.max(1,Math.sqrt(wordCount(item.doc)/10));}\n",
            "function scoreItem(item,queryTerms,query){var index=itemIndex(item);",
            "var titleScore=0;var docScore=0;var typeScore=0;",
            "var exact=normalize(query).trim();if(exact&&normalize(item.title).indexOf(exact)!==-1){",
            "titleScore+=6;}",
            "queryTerms.forEach(function(term){if(hasTerm(index.title,term)){titleScore+=3;}",
            "if(hasTerm(index.doc,term)){docScore+=1+extraTermScore(termCount(item.doc,term));}",
            "if(hasTerm(index.type,term)){typeScore+=1;}});",
            "var score=titleScore+typeScore+(docScore/docScoreNormalizer(item));",
            "return score;}\n",
            "function findItems(query,limit){var queryTerms=terms(query);if(queryTerms.length===0){return [];}",
            "return data().items.map(function(item,index){return {item:item,index:index,",
            "score:scoreItem(item,queryTerms,query)};})",
            ".filter(function(result){return result.score>0;}).sort(function(left,right){",
            "return right.score-left.score||left.index-right.index;}).slice(0,limit).map(function(result){",
            "return result.item;});}\n",
            "var loading=false;var callbacks=[];\n",
            "function flush(){var pending=callbacks;callbacks=[];loading=false;",
            "pending.forEach(function(callback){callback(data());});}\n",
            "function load(callback){if(data().items.length>0){callback(data());return;}callbacks.push(callback);",
            "if(loading){return;}loading=true;var script=document.createElement(\"script\");",
            "script.src=\""
        >>,
        SearchDataHref,
        <<
            "\";script.dataset.markdownSearchData=\"true\";",
            "script.onload=flush;script.onerror=flush;document.head.appendChild(script);}\n",
            "function setInputs(query){var inputs=document.querySelectorAll('input[name=\"q\"]');",
            "for(var i=0;i<inputs.length;i++){inputs[i].value=query;}}\n",
            "function hideAutocomplete(box){if(box){box.classList.remove(\"open\");box.textContent=\"\";}}\n",
            "function addSuggestion(box,item){var link=document.createElement(\"a\");",
            "link.className=\"autocomplete-item\";link.href=item.ref;",
            "var title=document.createElement(\"span\");title.className=\"autocomplete-title\";",
            "title.textContent=item.title;var type=document.createElement(\"span\");",
            "type.className=\"autocomplete-type\";type.textContent=item.type;",
            "link.appendChild(title);link.appendChild(type);box.appendChild(link);}\n",
            "function renderAutocomplete(input,box){var query=input.value;if(terms(query).length===0){",
            "hideAutocomplete(box);return;}load(function(){var found=findItems(query,8);box.textContent=\"\";",
            "found.forEach(function(item){addSuggestion(box,item);});",
            "box.classList.toggle(\"open\",found.length>0);});}\n",
            "function initDocumentClick(){if(documentClickReady){return;}documentClickReady=true;",
            "document.addEventListener(\"click\",function(event){var search=document.querySelector(\".top-search\");",
            "if(search&&!search.contains(event.target)){hideAutocomplete(",
            "search.querySelector(\".autocomplete\"));}});}\n",
            "function initTopSearch(){var search=document.querySelector(\".top-search\");if(!search){return;}",
            "var input=search.querySelector(\".search-input\");var box=search.querySelector(\".autocomplete\");",
            "var close=search.querySelector(\".search-close-button\");if(!input||!box){return;}",
            "if(search.getAttribute(topSearchReady)===\"true\"){return;}search.setAttribute(topSearchReady,\"true\");",
            "initDocumentClick();",
            "input.addEventListener(\"input\",function(){renderAutocomplete(input,box);});",
            "input.addEventListener(\"focus\",function(){renderAutocomplete(input,box);});",
            "if(close){close.addEventListener(\"click\",function(){input.value=\"\";",
            "hideAutocomplete(box);input.focus();});}",
            "input.addEventListener(\"keydown\",function(event){if(event.key===\"Escape\"){",
            "hideAutocomplete(box);}});}\n",
            "function focusTopSearch(){var search=document.querySelector(\".top-search\");",
            "if(!search){return;}var input=search.querySelector(\".search-input\");",
            "if(!input){return;}input.focus();input.select();",
            "renderAutocomplete(input,search.querySelector(\".autocomplete\"));}\n",
            "function typingTarget(target){return target&&target.matches&&",
            "target.matches(\"input, select, textarea\");}\n",
            "function initSearchShortcuts(){if(shortcutsReady){return;}shortcutsReady=true;",
            "document.addEventListener(\"keydown\",function(event){",
            "if(typingTarget(event.target)){return;}var key=event.key||\"\";",
            "var modified=(event.ctrlKey||event.metaKey)&&key.toLowerCase()===\"k\";",
            "var plain=!event.ctrlKey&&!event.metaKey&&!event.altKey&&(key===\"/\"||key===\"s\");",
            "if(modified||plain){event.preventDefault();focusTopSearch();}});}\n",
            "function firstHighlight(value,queryTerms){var lower=value.toLowerCase();var best=null;",
            "queryTerms.forEach(function(term){var index=lower.indexOf(term);if(index===-1){return;}",
            "if(!best||index<best.index||(index===best.index&&term.length>best.length)){",
            "best={index:index,length:term.length};}});return best;}\n",
            "function appendHighlighted(parent,value,queryTerms){var remaining=text(value);while(remaining.length>0){",
            "var match=firstHighlight(remaining,queryTerms);if(!match){",
            "parent.appendChild(document.createTextNode(remaining));return;}",
            "if(match.index>0){parent.appendChild(document.createTextNode(remaining.slice(0,match.index)));}",
            "var em=document.createElement(\"em\");",
            "em.textContent=remaining.slice(match.index,match.index+match.length);",
            "parent.appendChild(em);remaining=remaining.slice(match.index+match.length);}}\n",
            "function excerptText(item){var doc=text(item.doc);if(doc.trim().length===0){",
            "return \"No documentation available.\";}var lines=doc.split(/\\r?\\n/);var start=0;",
            "while(start<lines.length&&!lines[start].trim()){start++;}",
            "if(start<lines.length&&lines[start].trim().charAt(0)===\"#\"){start++;}",
            "while(start<lines.length&&!lines[start].trim()){start++;}var paragraph=[];",
            "for(var i=start;i<lines.length;i++){var line=lines[i];if(!line.trim()){",
            "if(paragraph.length>0){break;}continue;}paragraph.push(line);}",
            "var excerpt=paragraph.join(\"\\n\");if(!excerpt){excerpt=doc.trim();}",
            "return excerpt.length>200?excerpt.slice(0,200)+\"...\":excerpt;}\n",
            "function addResult(results,item,queryTerms){var row=document.createElement(\"div\");",
            "row.className=\"result\";var heading=document.createElement(\"h2\");",
            "heading.className=\"result-id\";var link=document.createElement(\"a\");link.href=item.ref;",
            "var title=document.createElement(\"span\");title.setAttribute(\"translate\",\"no\");",
            "title.textContent=item.title;var small=document.createElement(\"small\");",
            "small.textContent=\"(\"+item.type+\")\";link.appendChild(title);",
            "link.appendChild(document.createTextNode(\" \"));link.appendChild(small);heading.appendChild(link);",
            "var excerpt=document.createElement(\"p\");excerpt.className=\"result-elem\";",
            "appendHighlighted(excerpt,excerptText(item),queryTerms);row.appendChild(heading);",
            "row.appendChild(excerpt);results.appendChild(row);}\n",
            "function addSearchHeading(root,label,query){var heading=document.createElement(\"h1\");",
            "if(query){heading.appendChild(document.createTextNode(label+\" \"));",
            "var em=document.createElement(\"em\");em.textContent=query;heading.appendChild(em);}",
            "else{heading.textContent=label;}root.appendChild(heading);}\n",
            "function addSearchTips(root){root.insertAdjacentHTML(\"beforeend\",",
            "\"<p>The search functionality is full-text based. Here are some tips:</p>\"+",
            "\"<ul><li>Multiple words (such as <code>foo bar</code>) are searched as <code>OR</code></li>\"+",
            "\"<li>Use <code>*</code> anywhere (such as <code>fo*</code>) as wildcard</li>\"+",
            "\"<li>Use <code>+</code> before a word (such as <code>+foo</code>) ",
            "to make its presence required</li>\"+",
            "\"<li>Use <code>-</code> before a word (such as <code>-foo</code>) ",
            "to make its absence required</li>\"+",
            "\"<li>Use <code>:</code> to search on a particular field (such as ",
            "<code>field:word</code>). The available fields are <code>title</code>, ",
            "<code>doc</code> and <code>type</code></li>\"+",
            "\"<li>Use <code>WORD^NUMBER</code> (such as <code>foo^2</code>) ",
            "to boost the given word</li>\"+",
            "\"<li>Use <code>WORD~NUMBER</code> (such as <code>foo~2</code>) ",
            "to do a search with edit distance on word</li></ul>\"+",
            "\"<p>To quickly go to a module, type, or function, use the autocompletion feature ",
            "in the sidebar search.</p>\");}\n",
            "function addNoResults(root,query){addSearchHeading(root,\"Search results for\",query);",
            "var message=document.createElement(\"p\");",
            "message.appendChild(document.createTextNode(\"Sorry, we couldn't find anything for \"));",
            "var em=document.createElement(\"em\");em.textContent=query;message.appendChild(em);",
            "message.appendChild(document.createTextNode(\".\"));root.appendChild(message);",
            "addSearchTips(root);}\n",
            "function addEmptySearch(root){addSearchHeading(root,\"Invalid search\",\"\");",
            "var message=document.createElement(\"p\");",
            "message.textContent=\"Please type something into the search bar to perform a search.\";",
            "root.appendChild(message);addSearchTips(root);}\n",
            "function notifyLoaded(){notifyingSearch=true;window.dispatchEvent(new Event(\"exdoc:loaded\"));",
            "notifyingSearch=false;}\n",
            "function renderSearchPage(){var root=document.getElementById(\"search\");if(!root){return;}",
            "var params=new URLSearchParams(window.location.search);",
            "var query=params.get(\"q\") || \"\";var queryTerms=terms(query);setInputs(query);",
            "if(queryTerms.length===0){root.textContent=\"\";addEmptySearch(root);notifyLoaded();return;}",
            "load(function(){var found=findItems(query,50);root.textContent=\"\";",
            "if(found.length===0){addNoResults(root,query);notifyLoaded();return;}",
            "addSearchHeading(root,\"Search results for\",query);",
            "var results=document.createElement(\"div\");results.id=\"search-results\";",
            "results.className=\"search-results\";root.appendChild(results);",
            "found.forEach(function(item){addResult(results,item,queryTerms);});notifyLoaded();});}\n",
            "function init(){initTopSearch();initSearchShortcuts();renderSearchPage();}\n",
            "function initLoaded(){initTopSearch();initSearchShortcuts();if(!notifyingSearch){renderSearchPage();}}\n",
            "window.addEventListener(\"exdoc:loaded\",initLoaded);",
            "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",init);}",
            "else{init();}\n",
            "})();\n"
        >>
    ]).

%% @private
-spec quick_switch_runtime_script() -> Script when Script :: binary().
quick_switch_runtime_script() ->
    <<
        "(function(){\n",
        "var HEX_DOCS_ENDPOINT=\"https://hexdocs.pm/\";",
        "var OTP_DOCS_ENDPOINT=\"https://www.erlang.org/doc/apps/\";",
        "var HEX_SEARCH_ENDPOINT=\"https://hex.pm/api/packages?search=name:\";",
        "var OTP_APPS=[\"erts\",\"asn1\",\"common_test\",\"compiler\",\"crypto\",\"debugger\",\"dialyzer\",",
        "\"diameter\",\"edoc\",\"eldap\",\"erl_interface\",\"et\",\"eunit\",\"ftp\",\"inets\",\"jinterface\",",
        "\"kernel\",\"megaco\",\"mnesia\",\"observer\",\"odbc\",\"os_mon\",\"parsetools\",\"public_key\",",
        "\"reltool\",\"runtime_tools\",\"sasl\",\"snmp\",\"ssh\",\"ssl\",\"stdlib\",\"syntax_tools\",\"tftp\",",
        "\"tools\",\"wx\",\"xmerl\"];\n",
        "var STATIC_RESULTS=[\"elixir\",\"eex\",\"ex_unit\",\"hex\",\"iex\",\"logger\",\"mix\"].concat(OTP_APPS)",
        ".map(function(name){return {name:name};});",
        "var MIN_SEARCH_LENGTH=2;var SEARCH_DELAY=300;var RESULT_LIMIT=9;",
        "var modal=null;var previousFocus=null;var results=[];var selected=null;",
        "var searchTimer=null;var searchToken=0;\n",
        "var quickSwitchReady=\"data-quick-switch-ready\";var settingsReady=\"data-settings-ready\";",
        "var quickSwitchShortcutReady=false;var settingsShortcutReady=false;\n",
        "var settingsKey=\"ex_doc:settings\";var dark=\"dark\";var light=\"light\";var system=\"system\";\n",
        "function text(value){return (value||\"\").toString();}\n",
        "function typingTarget(target){return target&&target.matches&&",
        "target.matches(\"input, select, textarea\");}\n",
        "function settings(){try{return JSON.parse(localStorage.getItem(settingsKey)||\"{}\");}",
        "catch(_error){return {};}}\n",
        "function preferredDark(){return window.matchMedia&&",
        "window.matchMedia(\"(prefers-color-scheme: dark)\").matches;}\n",
        "function applyTheme(theme){document.body.classList.toggle(dark,",
        "theme===dark||(theme!==light&&preferredDark()));}\n",
        "function storeSettings(patch){var value=settings();Object.keys(patch).forEach(function(key){",
        "value[key]=patch[key];});try{localStorage.setItem(settingsKey,JSON.stringify(value));}",
        "catch(_error){}}\n",
        "function renderModal(){if(modal){return;}var wrapper=document.createElement(\"div\");",
        "wrapper.innerHTML=\"<div class=\\\"modal\\\" tabindex=\\\"-1\\\"><div class=\\\"modal-contents\\\">\"+",
        "\"<div class=\\\"modal-header\\\"><div class=\\\"modal-title\\\"></div>\"+",
        "\"<button class=\\\"modal-close\\\" aria-label=\\\"close\\\">&times;</button></div>\"+",
        "\"<div class=\\\"modal-body\\\"></div></div></div>\";",
        "modal=wrapper.firstChild;document.body.appendChild(modal);",
        "modal.querySelector(\".modal-close\").addEventListener(\"click\",closeModal);",
        "modal.addEventListener(\"click\",function(event){if(event.target===modal){closeModal();}});",
        "modal.addEventListener(\"keydown\",function(event){if(event.key===\"Escape\"){closeModal();}});}\n",
        "function quickSwitchBody(){return \"<div id=\\\"quick-switch-modal-body\\\">\"+",
        "\"<i class=\\\"ri-search-2-line\\\" aria-hidden=\\\"true\\\"></i>\"+",
        "\"<input type=\\\"text\\\" id=\\\"quick-switch-input\\\" class=\\\"search-input\\\" ",
        "placeholder=\\\"Jump to...\\\" autocomplete=\\\"off\\\" spellcheck=\\\"false\\\">\"+",
        "\"<div id=\\\"quick-switch-results\\\"></div></div>\";}\n",
        "function shortcutRow(description,keys){return \"<dl class=\\\"shortcut-row\\\"><dd ",
        "class=\\\"shortcut-description\\\">\"+description+\"</dd><dt class=\\\"shortcut-keys\\\">\"+",
        "keys+\"</dt></dl>\";}\n",
        "function keyboardShortcutsBody(){return shortcutRow(\"Focus search bar\",",
        "\"<kbd><kbd>/</kbd></kbd> or <kbd><kbd>s</kbd></kbd>\")+",
        "shortcutRow(\"Focus search bar\",\"<kbd><kbd>Ctrl</kbd></kbd> + <kbd><kbd>K</kbd></kbd>\")+",
        "shortcutRow(\"Go to package docs\",\"<kbd><kbd>g</kbd></kbd>\")+",
        "shortcutRow(\"Bring up this modal\",\"<kbd><kbd>?</kbd></kbd>\");}\n",
        "function settingsBody(){return \"<div id=\\\"settings-modal-content\\\">\"+",
        "\"<div id=\\\"settings-content\\\"><label class=\\\"switch-button-container\\\"><div>\"+",
        "\"<span>Theme</span><p>Use the documentation UI in a theme.</p></div><div>\"+",
        "\"<select name=\\\"theme\\\" class=\\\"settings-select\\\"><option value=\\\"dark\\\">Dark</option>\"+",
        "\"<option value=\\\"light\\\">Light</option><option value=\\\"system\\\">System</option>\"+",
        "\"</select></div></label><label class=\\\"switch-button-container\\\"><div>\"+",
        "\"<span>Show tooltips</span><p>Show tooltips when mousing over code references.</p></div>\"+",
        "\"<div class=\\\"switch-button\\\"><input class=\\\"switch-button__checkbox\\\" type=\\\"checkbox\\\" ",
        "name=\\\"tooltips\\\"><div class=\\\"switch-button__bg\\\"></div></div></label></div>\"+",
        "\"<div id=\\\"keyboard-shortcuts-content\\\" class=\\\"hidden\\\">\"+",
        "keyboardShortcutsBody()+\"</div></div>\";}\n",
        "function openModal(title,body){renderModal();previousFocus=document.activeElement;",
        "modal.querySelector(\".modal-title\").innerHTML=title;",
        "modal.querySelector(\".modal-body\").innerHTML=body;modal.classList.add(\"shown\");modal.focus();}\n",
        "function closeModal(){if(!modal){return;}modal.classList.remove(\"shown\");",
        "if(previousFocus&&previousFocus.focus){previousFocus.focus();}previousFocus=null;}\n",
        "function modalShown(){return !!(modal&&modal.classList.contains(\"shown\"));}\n",
        "function settingsModalOpen(){return modalShown()&&!!document.getElementById(\"settings-modal-content\");}\n",
        "function showSettingsTab(){var settingsTab=document.getElementById(\"modal-settings-tab\");",
        "var shortcutsTab=document.getElementById(\"modal-keyboard-shortcuts-tab\");",
        "var settingsPanel=document.getElementById(\"settings-content\");",
        "var shortcutsPanel=document.getElementById(\"keyboard-shortcuts-content\");",
        "if(!settingsTab||!shortcutsTab||!settingsPanel||!shortcutsPanel){return;}",
        "settingsTab.classList.add(\"active\");shortcutsTab.classList.remove(\"active\");",
        "settingsPanel.classList.remove(\"hidden\");shortcutsPanel.classList.add(\"hidden\");}\n",
        "function showKeyboardShortcutsTab(){var settingsTab=document.getElementById(\"modal-settings-tab\");",
        "var shortcutsTab=document.getElementById(\"modal-keyboard-shortcuts-tab\");",
        "var settingsPanel=document.getElementById(\"settings-content\");",
        "var shortcutsPanel=document.getElementById(\"keyboard-shortcuts-content\");",
        "if(!settingsTab||!shortcutsTab||!settingsPanel||!shortcutsPanel){return;}",
        "shortcutsTab.classList.add(\"active\");settingsTab.classList.remove(\"active\");",
        "shortcutsPanel.classList.remove(\"hidden\");settingsPanel.classList.add(\"hidden\");}\n",
        "function resultHref(name){var app=text(name).trim().toLowerCase();if(!app){return \"#\";}",
        "if(OTP_APPS.indexOf(app)!==-1){return OTP_DOCS_ENDPOINT+encodeURIComponent(app);}",
        "return HEX_DOCS_ENDPOINT+encodeURIComponent(app);}\n",
        "function resultName(result){return text(result&&result.name);}\n",
        "function docsPublished(result){return !result.releases||",
        "!!(result.releases[0]&&result.releases[0].has_docs===true);}\n",
        "function resultMatches(query,payload){var needle=query.toLowerCase();",
        "return STATIC_RESULTS.concat(payload||[]).filter(function(result){",
        "return resultName(result).toLowerCase().indexOf(needle)!==-1;}).filter(docsPublished)",
        ".slice(0,RESULT_LIMIT).map(function(result){return {name:resultName(result)};});}\n",
        "function clearResults(){var box=document.getElementById(\"quick-switch-results\");",
        "if(!box){return;}box.textContent=\"\";results=[];selected=null;}\n",
        "function renderResults(nextResults){var box=document.getElementById(\"quick-switch-results\");",
        "if(!box){return;}box.textContent=\"\";results=nextResults;selected=null;",
        "results.forEach(function(result,index){var link=document.createElement(\"a\");",
        "link.className=\"quick-switch-result\";link.dataset.index=index;link.href=resultHref(result.name);",
        "link.textContent=result.name;box.appendChild(link);});}\n",
        "function queryLiveResults(query,token){if(!window.fetch){return;}",
        "fetch(HEX_SEARCH_ENDPOINT+encodeURIComponent(query)+\"*\").then(function(response){",
        "return response.json();}).then(function(payload){var input=document.getElementById(\"quick-switch-input\");",
        "if(token!==searchToken||!input||input.value!==query||query.trim().length<MIN_SEARCH_LENGTH){return;}",
        "if(Array.isArray(payload)){renderResults(resultMatches(query,payload));}}).catch(function(_error){});}\n",
        "function scheduleLiveResults(query){searchToken++;var token=searchToken;",
        "if(searchTimer){clearTimeout(searchTimer);}searchTimer=setTimeout(function(){",
        "queryLiveResults(query,token);},SEARCH_DELAY);}\n",
        "function selectResult(index){if(results.length===0){return;}selected=(index+results.length)%results.length;",
        "var active=document.querySelector(\".quick-switch-result.selected\");",
        "if(active){active.classList.remove(\"selected\");}",
        "var next=document.querySelector(\".quick-switch-result[data-index=\\\"\"+selected+\"\\\"]\");",
        "if(next){next.classList.add(\"selected\");}}\n",
        "function navigateTo(name){var href=resultHref(name);if(href!==\"#\"){window.location.href=href;}}\n",
        "function handleInput(event){var query=event.target.value;if(searchTimer){clearTimeout(searchTimer);}",
        "if(query.trim().length<MIN_SEARCH_LENGTH){searchToken++;clearResults();return;}",
        "renderResults(resultMatches(query,[]));scheduleLiveResults(query);}\n",
        "function handleKeyDown(event){if(event.key===\"Enter\"){",
        "var item=selected===null?null:results[selected];navigateTo(item?item.name:event.target.value);",
        "event.preventDefault();}else if(event.key===\"ArrowDown\"){selectResult(selected===null?0:selected+1);",
        "event.preventDefault();}else if(event.key===\"ArrowUp\"){",
        "selectResult(selected===null?results.length-1:selected-1);event.preventDefault();}}\n",
        "function openQuickSwitch(event){if(event&&event.preventDefault){event.preventDefault();}",
        "openModal(\"Go to package docs\",quickSwitchBody());results=[];selected=null;",
        "searchToken++;if(searchTimer){clearTimeout(searchTimer);searchTimer=null;}",
        "var input=document.getElementById(\"quick-switch-input\");if(!input){return;}",
        "input.focus();input.addEventListener(\"input\",handleInput);",
        "input.addEventListener(\"keydown\",handleKeyDown);}\n",
        "function openSettingsModal(event,tab){if(event&&event.preventDefault){event.preventDefault();}",
        "openModal(\"<button id=\\\"modal-settings-tab\\\" type=\\\"button\\\">Settings</button>\"+",
        "\"<button id=\\\"modal-keyboard-shortcuts-tab\\\" type=\\\"button\\\">Keyboard shortcuts</button>\",",
        "settingsBody());var current=settings();var theme=document.querySelector(\"[name=theme]\");",
        "var tooltips=document.querySelector(\"[name=tooltips]\");",
        "if(theme){theme.value=current.theme||system;theme.addEventListener(\"change\",function(changeEvent){",
        "var value=changeEvent.target.value;storeSettings({theme:value});applyTheme(value);});}",
        "if(tooltips){tooltips.checked=current.tooltips!==false;",
        "tooltips.addEventListener(\"change\",function(changeEvent){",
        "storeSettings({tooltips:changeEvent.target.checked});});}",
        "var settingsTab=document.getElementById(\"modal-settings-tab\");",
        "var shortcutsTab=document.getElementById(\"modal-keyboard-shortcuts-tab\");",
        "if(settingsTab){settingsTab.addEventListener(\"click\",showSettingsTab);}",
        "if(shortcutsTab){shortcutsTab.addEventListener(\"click\",showKeyboardShortcutsTab);}",
        "if(tab===\"shortcuts\"){showKeyboardShortcutsTab();}else{showSettingsTab();}}\n",
        "function initQuickSwitch(){var links=document.querySelectorAll(\".display-quick-switch\");",
        "for(var i=0;i<links.length;i++){if(links[i].getAttribute(quickSwitchReady)===\"true\"){continue;}",
        "links[i].setAttribute(quickSwitchReady,\"true\");links[i].addEventListener(\"click\",openQuickSwitch);}",
        "if(quickSwitchShortcutReady){return;}quickSwitchShortcutReady=true;",
        "document.addEventListener(\"keydown\",function(event){var key=(event.key||\"\").toLowerCase();",
        "if(key!==\"g\"||event.ctrlKey||event.metaKey||event.altKey||typingTarget(event.target)||modalShown()){",
        "return;}event.preventDefault();openQuickSwitch(event);});}\n",
        "function initSettingsModal(){var links=document.querySelectorAll(\".display-settings\");",
        "for(var i=0;i<links.length;i++){if(links[i].getAttribute(settingsReady)===\"true\"){continue;}",
        "links[i].setAttribute(settingsReady,\"true\");links[i].addEventListener(\"click\",function(event){",
        "openSettingsModal(event,\"settings\");});}",
        "if(settingsShortcutReady){return;}settingsShortcutReady=true;",
        "document.addEventListener(\"keydown\",function(event){",
        "if(!questionShortcut(event)||event.ctrlKey||event.metaKey||event.altKey||typingTarget(event.target)){return;}",
        "event.preventDefault();if(settingsModalOpen()){closeModal();}",
        "else{openSettingsModal(event,\"shortcuts\");}});}\n",
        "function questionShortcut(event){var key=event.key||\"\";",
        "return key===\"?\"||(key===\"/\"&&event.shiftKey);}\n",
        "function initModals(){initQuickSwitch();initSettingsModal();}\n",
        "window.addEventListener(\"exdoc:loaded\",initModals);",
        "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",initModals);}",
        "else{initModals();}\n",
        "})();\n"
    >>.

%% @private
-spec swup_runtime_script() -> Script when Script :: binary().
swup_runtime_script() ->
    <<
        "(function(){\n",
        "var progressBar=null;var progressTimer=null;\n",
        "function embedded(){try{return window.self!==window.top;}catch(_error){return true;}}\n",
        "function emitLoaded(){window.dispatchEvent(new Event(\"exdoc:loaded\"));}\n",
        "function supportsNavigation(){return window.location.protocol!==\"file:\"&&!embedded()&&",
        "window.fetch&&window.DOMParser&&window.history&&history.pushState;}\n",
        "function progress(){if(progressBar){return progressBar;}progressBar=document.createElement(\"div\");",
        "progressBar.className=\"swup-progress-bar\";document.body.appendChild(progressBar);return progressBar;}\n",
        "function startProgress(){clearTimeout(progressTimer);progressTimer=setTimeout(function(){",
        "progress().classList.add(\"visible\");},500);}\n",
        "function stopProgress(){clearTimeout(progressTimer);if(progressBar){",
        "progressBar.classList.remove(\"visible\");}}\n",
        "function linkFromEvent(event){if(event.defaultPrevented||event.button!==0||event.metaKey||",
        "event.ctrlKey||event.shiftKey||event.altKey){return null;}var link=event.target.closest&&",
        "event.target.closest(\"a[href]\");if(!link||link.hasAttribute(\"download\")){return null;}",
        "if(link.target&&link.target!==\"_self\"){return null;}return link;}\n",
        "function targetFor(link){var href=link.getAttribute(\"href\")||\"\";",
        "if(href.charAt(0)===\"/\"||/^https?:/i.test(href)||!/\\.html$/.test(href)){return null;}",
        "var target=new URL(href,window.location.href);if(target.origin!==window.location.origin){return null;}",
        "var path=target.pathname;if(path===window.location.pathname||",
        "path===window.location.pathname+\".html\"){return null;}return target;}\n",
        "function hasMetaRefresh(html){return /<meta\\s+http-equiv\\s*=\\s*[\"']refresh[\"']\\s+",
        "content\\s*=\\s*[\"'][^\"']*[\"']\\s*\\/?\\s*>/i.test(html);}\n",
        "function updateSidebar(doc){var next=doc.getElementById(\"sidebar\");",
        "var current=document.getElementById(\"sidebar\");if(!next||!current){return;}",
        "current.dataset.currentId=next.dataset.currentId||\"\";",
        "current.dataset.currentRef=next.dataset.currentRef||\"\";}\n",
        "function replaceMain(doc){var current=document.getElementById(\"main\");",
        "var next=doc.getElementById(\"main\");if(!current||!next){throw new Error(\"missing main\");}",
        "current.replaceWith(document.importNode(next,true));document.title=doc.title;",
        "updateSidebar(doc);window.scrollTo(0,0);emitLoaded();}\n",
        "function visit(target,replace){startProgress();fetch(target.href,{credentials:\"same-origin\"}).",
        "then(function(response){if(!response.ok){throw new Error(\"missing page\");}return response.text();}).",
        "then(function(html){if(hasMetaRefresh(html)){window.location.href=target.href;return;}",
        "var doc=new DOMParser().parseFromString(html,\"text/html\");",
        "if(replace){history.replaceState({markdownDocSwup:true},\"\",target.href);}",
        "else{history.pushState({markdownDocSwup:true},\"\",target.href);}replaceMain(doc);}).",
        "catch(function(){window.location.href=target.href;}).finally(stopProgress);}\n",
        "function handleClick(event){var link=linkFromEvent(event);if(!link){return;}",
        "var target=targetFor(link);if(!target){return;}event.preventDefault();visit(target,false);}\n",
        "function initSwupNavigation(){if(!supportsNavigation()){return;}",
        "document.addEventListener(\"click\",handleClick);window.addEventListener(\"popstate\",function(){",
        "visit(new URL(window.location.href),true);});}\n",
        "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",initSwupNavigation);}",
        "else{initSwupNavigation();}\n",
        "})();\n"
    >>.

%% @private
-spec sidebar_runtime_script() -> Script when Script :: binary().
sidebar_runtime_script() ->
    <<
        "(function(){\n",
        "function nodes(){return window.sidebarNodes||{modules:[],extras:[]};}\n",
        "function text(value){return (value||\"\").toString();}\n",
        "function clear(node){while(node&&node.firstChild){node.removeChild(node.firstChild);}}\n",
        "function currentId(root){return root.dataset.currentId||pathId();}\n",
        "function pathId(){var file=(window.location.pathname.split(\"/\").pop()||\"index.html\");",
        "return file.replace(/\\.html$/,\"\");}\n",
        "function hrefFor(node){return text(node.id)+\".html\";}\n",
        "function hasNode(items,id){return items.some(function(item){return text(item.id)===id;});}\n",
        "function currentTab(root,data){var id=currentId(root);",
        "return hasNode(data.modules||[],id)?\"modules\":\"pages\";}\n",
        "function makeEl(name,className){var el=document.createElement(name);",
        "if(className){el.className=className;}return el;}\n",
        "function makeLink(className,href,label){var link=makeEl(\"a\",className);",
        "link.setAttribute(\"href\",href);link.textContent=label;return link;}\n",
        "function addTab(tabList,root,key,label,active){var item=makeEl(\"li\",\"sidebar-list-nav-item\");",
        "item.setAttribute(\"role\",\"presentation\");var button=makeEl(\"button\",\"sidebar-tab\");",
        "button.type=\"button\";button.setAttribute(\"role\",\"tab\");button.dataset.sidebarTab=key;",
        "button.textContent=label;button.addEventListener(\"click\",function(){setTab(root,key);});",
        "item.appendChild(button);tabList.appendChild(item);setTabState(item,button,active);}\n",
        "function setTabState(item,button,active){item.classList.toggle(\"active\",active);",
        "button.setAttribute(\"aria-selected\",active?\"true\":\"false\");button.tabIndex=active?0:-1;}\n",
        "function setTab(root,key){var tabs=root.querySelectorAll(\"[data-sidebar-tab]\");",
        "for(var i=0;i<tabs.length;i++){var button=tabs[i];",
        "setTabState(button.parentElement,button,button.dataset.sidebarTab===key);}",
        "var panels=root.querySelectorAll(\"[data-sidebar-panel]\");",
        "for(var j=0;j<panels.length;j++){var panel=panels[j];",
        "panel.hidden=panel.dataset.sidebarPanel!==key;}}\n",
        "function renderTabs(root,data,active){var tabList=document.getElementById(\"sidebar-list-nav\");",
        "if(!tabList){return;}var extras=data.extras||[];var modules=data.modules||[];",
        "clear(tabList);if(extras.length>0){addTab(tabList,root,\"pages\",\"Pages\",active===\"pages\");}",
        "if(modules.length>0){addTab(tabList,root,\"modules\",\"Modules\",active===\"modules\");}}\n",
        "function renderPanel(root,key,title,items,active){",
        "var container=document.getElementById(\"sidebar-list-content\");",
        "if(!container){return;}var section=makeEl(\"section\",\"sidebar-section sidebar-panel\");",
        "section.dataset.sidebarPanel=key;section.hidden=key!==active;",
        "var heading=makeEl(\"h2\",\"sidebar-sectionTitle\");heading.textContent=title;",
        "var list=makeEl(\"ul\",\"sidebar-list\");var id=currentId(root);",
        "items.forEach(function(item){addItem(list,item,text(item.id)===id);});",
        "section.appendChild(heading);section.appendChild(list);container.appendChild(section);}\n",
        "function addItem(list,item,current){var li=makeEl(\"li\",current?",
        "\"sidebar-listItem current\":\"sidebar-listItem\");",
        "var link=makeLink(current?\"sidebar-link active\":\"sidebar-link\",hrefFor(item),text(item.title||item.id));",
        "if(current){link.setAttribute(\"aria-current\",\"page\");}",
        "li.appendChild(link);if(current){addLocalLinks(li,item);}list.appendChild(li);}\n",
        "function addLocalLinks(parent,item){var links=localLinks(item);if(links.length===0){return;}",
        "var list=makeEl(\"ul\",\"sidebar-sublist sidebar-local\");",
        "links.forEach(function(link){list.appendChild(link);});parent.appendChild(list);}\n",
        "function localLinks(item){if(Array.isArray(item.sections)){return moduleLocalLinks(item);}",
        "if(Array.isArray(item.headers)){return item.headers.map(function(header){",
        "return localLink(text(header.anchor),text(header.id),[]);});}return [];}\n",
        "function moduleLocalLinks(item){return item.sections.map(function(section){",
        "var group=findGroup(item,text(section.anchor));var children=[];",
        "if(group){children=group.nodes.map(function(node){return apiLocalLink(node);});}",
        "return localLink(text(section.anchor),text(section.id),children);});}\n",
        "function findGroup(item,key){var groups=item.nodeGroups||[];",
        "for(var i=0;i<groups.length;i++){if(text(groups[i].key)===key){return groups[i];}}return null;}\n",
        "function localLink(anchor,label,children){var li=makeEl(\"li\",\"sidebar-subitem\");",
        "li.appendChild(makeLink(\"sidebar-local-link\",\"#\"+anchor,label));",
        "if(children.length>0){var list=makeEl(\"ul\",\"sidebar-sublist\");",
        "children.forEach(function(child){list.appendChild(child);});li.appendChild(list);}return li;}\n",
        "function apiLocalLink(node){var li=makeEl(\"li\",\"sidebar-subitem\");",
        "var link=makeLink(\"sidebar-local-link\",\"#\"+text(node.anchor),text(node.title));",
        "link.setAttribute(\"title\",text(node.title));link.setAttribute(\"translate\",\"no\");",
        "li.appendChild(link);return li;}\n",
        "function renderSidebar(){var root=document.getElementById(\"sidebar\");if(!root){return;}",
        "var data=nodes();var active=currentTab(root,data);renderTabs(root,data,active);",
        "var container=document.getElementById(\"sidebar-list-content\");clear(container);",
        "renderPanel(root,\"pages\",\"Pages\",data.extras||[],active);",
        "renderPanel(root,\"modules\",\"Modules\",data.modules||[],active);}\n",
        "window.addEventListener(\"exdoc:loaded\",renderSidebar);",
        "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",renderSidebar);}",
        "else{renderSidebar();}\n",
        "})();\n"
    >>.

%% @private
-spec main_page(Main, Pages) -> {ok, rendered_page()} | not_found when Main :: binary(), Pages :: [rendered_page()].
main_page(Main, Pages) ->
    main_page_loop(binary_to_list(Main), Pages).

%% @private
-spec main_page_loop(Main, Pages) -> {ok, rendered_page()} | not_found when
    Main :: string(), Pages :: [rendered_page()].
main_page_loop(Main, [Page = #{output := Output} | Pages]) ->
    case filename:basename(Output, ".html") of
        Main ->
            {ok, Page};
        _Other ->
            main_page_loop(Main, Pages)
    end;
main_page_loop(_Main, []) ->
    not_found.

%% @private
-spec write_pages(Pages, ProjectRoot, Config) -> result([page()]) when
    Pages :: [rendered_page()],
    ProjectRoot :: file:filename_all(),
    Config :: doc_config().
write_pages(Pages, ProjectRoot, Config) ->
    case write_runtime_assets(Pages) of
        {ok, AssetPaths} ->
            case write_epub(Pages) of
                ok ->
                    write_pages_loop(Pages, Pages, ProjectRoot, Config, AssetPaths, []);
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec write_runtime_assets(Pages) -> {ok, asset_paths()} | {error, dynamic()} when Pages :: [rendered_page(), ...].
write_runtime_assets([#{output := Output} | _Rest] = Pages) ->
    DistDir = filename:join(filename:dirname(path_string(Output)), "dist"),
    case filelib:ensure_dir(filename:join(DistDir, ".keep")) of
        ok ->
            write_runtime_asset_files(DistDir, Pages);
        {error, Reason} ->
            {error, {dist_dir, DistDir, Reason}}
    end.

%% @private
-spec write_runtime_asset_files(DistDir, Pages) -> {ok, asset_paths()} | {error, dynamic()} when
    DistDir :: file:filename_all(), Pages :: [rendered_page()].
write_runtime_asset_files(DistDir, Pages) ->
    case font_assets() of
        {ok, FontAssets} ->
            FontNames = font_asset_names(FontAssets),
            Stylesheet = stylesheet_css(FontNames),
            SearchData = iolist_to_binary(["searchData=", search_data_json(search_entries(Pages)), ";\n"]),
            SidebarData = iolist_to_binary(["sidebarNodes=", sidebar_nodes_json(Pages), ";\n"]),
            StylesheetName = content_hashed_filename(<<"html-erlang">>, <<".css">>, Stylesheet),
            SearchDataName = content_hashed_filename(<<"search_data">>, <<".js">>, SearchData),
            SidebarDataName = content_hashed_filename(<<"sidebar_items">>, <<".js">>, SidebarData),
            SearchDataHref = dist_href(SearchDataName),
            HtmlRuntime = html_runtime_script(SearchDataHref),
            HtmlRuntimeName = content_hashed_filename(<<"html">>, <<".js">>, HtmlRuntime),
            FontAssetFiles = [{Name, Body} || {_Key, Name, Body} <- FontAssets],
            Assets =
                FontAssetFiles ++
                    [
                        {StylesheetName, Stylesheet},
                        {SearchDataName, SearchData},
                        {SidebarDataName, SidebarData},
                        {HtmlRuntimeName, HtmlRuntime}
                    ],
            case
                write_runtime_asset_list([
                    {filename:join(DistDir, binary_to_list(Name)), Body}
                 || {Name, Body} <- Assets
                ])
            of
                ok ->
                    {ok, #{
                        stylesheet => dist_href(StylesheetName),
                        search_data => SearchDataHref,
                        sidebar_data => dist_href(SidebarDataName),
                        html_runtime => dist_href(HtmlRuntimeName)
                    }};
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec font_assets() -> {ok, [font_asset()]} | {error, dynamic()}.
font_assets() ->
    case code:priv_dir(markdown) of
        {error, Reason} ->
            {error, {priv_dir, markdown, Reason}};
        PrivDir ->
            FontDir = filename:join(PrivDir, "doc_assets"),
            read_font_assets(FontDir, font_asset_specs(), [])
    end.

%% @private
-spec font_asset_specs() -> [font_asset_spec()].
font_asset_specs() ->
    [
        {lato_latin_400_normal, <<"lato-latin-400-normal">>, "lato-latin-400-normal.woff2"},
        {lato_latin_ext_400_normal, <<"lato-latin-ext-400-normal">>, "lato-latin-ext-400-normal.woff2"},
        {lato_latin_700_normal, <<"lato-latin-700-normal">>, "lato-latin-700-normal.woff2"},
        {lato_latin_ext_700_normal, <<"lato-latin-ext-700-normal">>, "lato-latin-ext-700-normal.woff2"},
        {remixicon, <<"remixicon">>, "remixicon.woff2"}
    ].

%% @private
-spec read_font_assets(Dir, Specs, Acc) -> {ok, [font_asset()]} | {error, dynamic()} when
    Dir :: file:filename_all(), Specs :: [font_asset_spec()], Acc :: [font_asset()].
read_font_assets(Dir, [{Key, Prefix, Filename} | Specs], Acc) ->
    Path = filename:join(Dir, Filename),
    case file:read_file(Path) of
        {ok, Body} ->
            Name = content_hashed_filename(Prefix, <<".woff2">>, Body),
            read_font_assets(Dir, Specs, [{Key, Name, Body} | Acc]);
        {error, Reason} ->
            {error, {font_asset, Path, Reason}}
    end;
read_font_assets(_Dir, [], Acc) ->
    {ok, lists:reverse(Acc)}.

%% @private
-spec font_asset_names(Assets) -> Names when Assets :: [font_asset()], Names :: font_asset_names().
font_asset_names(Assets) ->
    maps:from_list([{Key, Name} || {Key, Name, _Body} <- Assets]).

%% @private
-spec font_asset_name(Names, Key) -> Name when Names :: font_asset_names(), Key :: font_asset_key(), Name :: binary().
font_asset_name(Names, Key) ->
    maps:get(Key, Names).

%% @private
-spec content_hashed_filename(Prefix, Extension, Body) -> Filename when
    Prefix :: binary(), Extension :: binary(), Body :: binary(), Filename :: binary().
content_hashed_filename(Prefix, Extension, Body) ->
    Hash = content_hash(Body),
    <<Prefix/bytes, "-", Hash/bytes, Extension/bytes>>.

%% @private
-spec content_hash(Body) -> Hash when Body :: binary(), Hash :: binary().
content_hash(Body) ->
    <<A, B, C, D, _Rest/bytes>> = erlang:md5(Body),
    iolist_to_binary([hex_byte(A), hex_byte(B), hex_byte(C), hex_byte(D)]).

%% @private
-spec dist_href(Filename) -> Href when Filename :: binary(), Href :: binary().
dist_href(Filename) ->
    <<"dist/", Filename/bytes>>.

%% @private
-spec write_runtime_asset_list(Assets) -> ok | {error, dynamic()} when Assets :: [{file:filename_all(), iodata()}].
write_runtime_asset_list([{Path, Body} | Assets]) ->
    case write_runtime_asset(Path, Body) of
        ok ->
            write_runtime_asset_list(Assets);
        Error = {error, _Reason} ->
            Error
    end;
write_runtime_asset_list([]) ->
    ok.

%% @private
-spec write_runtime_asset(Path, Body) -> ok | {error, dynamic()} when
    Path :: file:filename_all(), Body :: iodata().
write_runtime_asset(Path, Body) ->
    case file:write_file(Path, Body) of
        ok ->
            ok;
        {error, Reason} ->
            {error, {write, Path, Reason}}
    end.

%% @private
-spec write_epub(Pages) -> ok | {error, dynamic()} when Pages :: [rendered_page(), ...].
write_epub([#{output := Output} | _Rest] = Pages) ->
    OutputDir = filename:dirname(path_string(Output)),
    EpubPath = filename:join(OutputDir, "markdown.epub"),
    EpubPages = epub_pages(Pages),
    Stylesheet = epub_stylesheet_css(),
    Script = epub_runtime_script(),
    StylesheetName = content_hashed_filename(<<"epub-erlang">>, <<".css">>, Stylesheet),
    ScriptName = content_hashed_filename(<<"epub">>, <<".js">>, Script),
    AssetPaths = #{
        stylesheet => <<"dist/", StylesheetName/bytes>>,
        script => <<"dist/", ScriptName/bytes>>
    },
    Entries = epub_archive_entries(EpubPages, AssetPaths, StylesheetName, Stylesheet, ScriptName, Script),
    _ = file:delete(EpubPath),
    case zip:create(path_string(EpubPath), epub_zip_entries(Entries), [{compress, epub_compressed_extensions()}]) of
        {ok, _ZipPath} ->
            ok;
        {error, Reason} ->
            {error, {epub, EpubPath, Reason}}
    end.

%% @private
-spec epub_pages(Pages) -> EpubPages when Pages :: [rendered_page()], EpubPages :: [rendered_page()].
epub_pages(Pages) ->
    [Page || Page = #{kind := Kind} <- Pages, epub_page_kind(Kind)].

%% @private
-spec epub_page_kind(Kind) -> boolean() when Kind :: page_kind().
epub_page_kind(extra) ->
    true;
epub_page_kind(module) ->
    true;
epub_page_kind(_Kind) ->
    false.

%% @private
-spec epub_archive_entries(EpubPages, AssetPaths, StylesheetName, Stylesheet, ScriptName, Script) -> Entries when
    EpubPages :: [rendered_page()],
    AssetPaths :: epub_asset_paths(),
    StylesheetName :: binary(),
    Stylesheet :: binary(),
    ScriptName :: binary(),
    Script :: binary(),
    Entries :: [{binary(), binary()}].
epub_archive_entries(EpubPages, AssetPaths, StylesheetName, Stylesheet, ScriptName, Script) ->
    [
        {<<"mimetype">>, <<"application/epub+zip">>},
        {<<"OEBPS/title.xhtml">>, epub_title_html(AssetPaths)},
        {<<"OEBPS/nav.xhtml">>, epub_nav_html(EpubPages, AssetPaths)},
        {<<"OEBPS/content.opf">>, epub_content_opf(EpubPages, AssetPaths)},
        {<<"OEBPS/dist/", StylesheetName/bytes>>, Stylesheet},
        {<<"OEBPS/dist/", ScriptName/bytes>>, Script}
    ] ++
        epub_page_entries(EpubPages, AssetPaths) ++
        [
            {<<"META-INF/container.xml">>, epub_container_xml()},
            {<<"META-INF/com.apple.ibooks.display-options.xml">>, epub_ibooks_display_options_xml()}
        ].

%% @private
-spec epub_page_entries(EpubPages, AssetPaths) -> Entries when
    EpubPages :: [rendered_page()],
    AssetPaths :: epub_asset_paths(),
    Entries :: [{binary(), binary()}].
epub_page_entries([Page | Pages], AssetPaths) ->
    [{epub_page_archive_path(Page), epub_page_html(Page, AssetPaths)} | epub_page_entries(Pages, AssetPaths)];
epub_page_entries([], _AssetPaths) ->
    [].

%% @private
-spec epub_page_archive_path(Page) -> Path when Page :: rendered_page(), Path :: binary().
epub_page_archive_path(Page) ->
    <<"OEBPS/", (epub_page_href(Page))/bytes>>.

%% @private
-spec epub_zip_entries(Entries) -> ZipEntries when
    Entries :: [{binary(), binary()}], ZipEntries :: [{file:filename(), binary()}].
epub_zip_entries(Entries) ->
    [{binary_to_list(Path), Body} || {Path, Body} <- Entries].

%% @private
-spec epub_compressed_extensions() -> Extensions when Extensions :: [string()].
epub_compressed_extensions() ->
    [".css", ".xhtml", ".html", ".ncx", ".js", ".opf", ".jpg", ".png", ".xml"].

%% @private
-spec epub_title_html(AssetPaths) -> Html when AssetPaths :: epub_asset_paths(), Html :: binary().
epub_title_html(AssetPaths) ->
    iolist_to_binary([
        epub_head_html(<<"Cover">>, AssetPaths),
        "<div class=\"title-container\">\n",
        "<h1>markdown</h1>\n",
        "<h2>v1.0.0</h2>\n",
        "</div>\n",
        "</body>\n",
        "</html>\n"
    ]).

%% @private
-spec epub_nav_html(EpubPages, AssetPaths) -> Html when
    EpubPages :: [rendered_page()],
    AssetPaths :: epub_asset_paths(),
    Html :: binary().
epub_nav_html(EpubPages, AssetPaths) ->
    Extras = kind_pages(extra, EpubPages),
    Modules = kind_pages(module, EpubPages),
    iolist_to_binary([
        epub_head_html(<<"Table Of Contents">>, AssetPaths),
        "<h1>Table of contents</h1>\n",
        "<nav epub:type=\"toc\">\n",
        "<ol>\n",
        epub_nav_items(Extras),
        epub_nav_module_items(Modules),
        "</ol>\n",
        "</nav>\n",
        "</body>\n",
        "</html>\n"
    ]).

%% @private
-spec epub_nav_module_items(Modules) -> Html when Modules :: [rendered_page()], Html :: iodata().
epub_nav_module_items([]) ->
    [];
epub_nav_module_items(Modules) ->
    [
        "<li>\n",
        "<span>Modules</span>\n",
        "<ol>\n",
        epub_nav_items(Modules),
        "</ol>\n",
        "</li>\n"
    ].

%% @private
-spec epub_nav_items(Pages) -> Html when Pages :: [rendered_page()], Html :: iodata().
epub_nav_items([Page = #{title := Title} | Pages]) ->
    EscapedTitle = markdown_util_encode:encode(Title, true),
    [
        "<li><a href=\"",
        epub_page_href(Page),
        "\">",
        EscapedTitle,
        "</a></li>\n",
        epub_nav_items(Pages)
    ];
epub_nav_items([]) ->
    [].

%% @private
-spec epub_content_opf(EpubPages, AssetPaths) -> Xml when
    EpubPages :: [rendered_page()],
    AssetPaths :: epub_asset_paths(),
    Xml :: binary().
epub_content_opf(EpubPages, AssetPaths) ->
    iolist_to_binary([
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n",
        "<package xmlns=\"http://www.idpf.org/2007/opf\" unique-identifier=\"project-markdown\" version=\"3.0\">\n",
        "<metadata xmlns:dc=\"http://purl.org/dc/elements/1.1/\">\n",
        "<dc:title>markdown - 1.0.0</dc:title>\n",
        "<dc:identifier id=\"project-markdown\">urn:uuid:",
        epub_uuid(EpubPages),
        "</dc:identifier>\n",
        "<dc:language>en</dc:language>\n",
        "<meta property=\"dcterms:modified\">",
        epub_datetime(),
        "</meta>\n",
        "</metadata>\n",
        "<manifest>\n",
        "<item id=\"nav\" href=\"nav.xhtml\" media-type=\"application/xhtml+xml\" properties=\"nav scripted\"/>\n",
        "<item id=\"cover\" href=\"title.xhtml\" media-type=\"application/xhtml+xml\" properties=\"scripted\"/>\n",
        epub_manifest_items(EpubPages),
        "<item id=\"epub-erlang-css\" href=\"",
        maps:get(stylesheet, AssetPaths),
        "\" media-type=\"text/css\"/>\n",
        "<item id=\"epub-js\" href=\"",
        maps:get(script, AssetPaths),
        "\" media-type=\"application/javascript\"/>\n",
        "</manifest>\n",
        "<spine>\n",
        "<itemref idref=\"cover\"/>\n",
        "<itemref idref=\"nav\"/>\n",
        epub_spine_items(EpubPages),
        "</spine>\n",
        "</package>\n"
    ]).

%% @private
-spec epub_manifest_items(Pages) -> Xml when Pages :: [rendered_page()], Xml :: iodata().
epub_manifest_items([Page | Pages]) ->
    Id = epub_page_id(Page),
    [
        "<item id=\"",
        Id,
        "\" href=\"",
        epub_page_href(Page),
        "\" media-type=\"application/xhtml+xml\" properties=\"scripted\"/>\n",
        epub_manifest_items(Pages)
    ];
epub_manifest_items([]) ->
    [].

%% @private
-spec epub_spine_items(Pages) -> Xml when Pages :: [rendered_page()], Xml :: iodata().
epub_spine_items([Page | Pages]) ->
    ["<itemref idref=\"", epub_page_id(Page), "\"/>\n", epub_spine_items(Pages)];
epub_spine_items([]) ->
    [].

%% @private
-spec epub_page_html(Page, AssetPaths) -> Html when
    Page :: rendered_page(),
    AssetPaths :: epub_asset_paths(),
    Html :: binary().
epub_page_html(#{title := Title, body := Body}, AssetPaths) ->
    iolist_to_binary([
        epub_head_html(Title, AssetPaths),
        epub_rewrite_local_html_links(Body),
        "\n</body>\n",
        "</html>\n"
    ]).

%% @private
-spec epub_head_html(Title, AssetPaths) -> Html when
    Title :: binary(),
    AssetPaths :: epub_asset_paths(),
    Html :: iodata().
epub_head_html(Title, #{stylesheet := Stylesheet, script := Script}) ->
    EscapedTitle = markdown_util_encode:encode(Title, true),
    [
        "<!DOCTYPE html>\n",
        "<html xmlns=\"http://www.w3.org/1999/xhtml\" xml:lang=\"en\" lang=\"en\" ",
        "xmlns:epub=\"http://www.idpf.org/2007/ops\">\n",
        "<head>\n",
        "<meta charset=\"utf-8\" />\n",
        "<title>",
        EscapedTitle,
        " - markdown v1.0.0</title>\n",
        "<meta name=\"generator\" content=\"markdown_doc\" />\n",
        "<link type=\"text/css\" rel=\"stylesheet\" href=\"",
        Stylesheet,
        "\" />\n",
        "<script src=\"",
        Script,
        "\"></script>\n",
        "</head>\n",
        "<body class=\"content-inner\">\n"
    ].

%% @private
-spec epub_page_id(Page) -> Id when Page :: rendered_page(), Id :: binary().
epub_page_id(#{output := Output}) ->
    output_id(Output).

%% @private
-spec epub_page_href(Page) -> Href when Page :: rendered_page(), Href :: binary().
epub_page_href(Page) ->
    <<(epub_page_id(Page))/bytes, ".xhtml">>.

%% @private
-spec epub_rewrite_local_html_links(Html) -> Html2 when Html :: binary(), Html2 :: binary().
epub_rewrite_local_html_links(Html) ->
    re:replace(
        Html,
        <<"href=\"(?![a-z][a-z0-9+.-]*:|/|#)([^\"]+)\\.html">>,
        <<"href=\"\\1.xhtml">>,
        [global, caseless, {return, binary}]
    ).

%% @private
-spec epub_uuid(Pages) -> Uuid when Pages :: [rendered_page()], Uuid :: iodata().
epub_uuid(Pages) ->
    Seed = iolist_to_binary([epub_page_id(Page) || Page <- Pages]),
    <<A:32, B:16, C:16, D:16, E:48, _Rest/bitstring>> = erlang:md5(Seed),
    io_lib:format("~8.16.0B-~4.16.0B-~4.16.0B-~4.16.0B-~12.16.0B", [A, B, C, D, E]).

%% @private
-spec epub_datetime() -> DateTime when DateTime :: iodata().
epub_datetime() ->
    {{Year, Month, Day}, {Hour, Minute, Second}} = calendar:universal_time(),
    io_lib:format(
        "~4..0B-~2..0B-~2..0BT~2..0B:~2..0B:~2..0BZ",
        [Year, Month, Day, Hour, Minute, Second]
    ).

%% @private
-spec epub_container_xml() -> Xml when Xml :: binary().
epub_container_xml() ->
    <<
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n",
        "<container version=\"1.0\" xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\">\n",
        "<rootfiles>\n",
        "<rootfile full-path=\"OEBPS/content.opf\" media-type=\"application/oebps-package+xml\"/>\n",
        "</rootfiles>\n",
        "</container>\n"
    >>.

%% @private
-spec epub_ibooks_display_options_xml() -> Xml when Xml :: binary().
epub_ibooks_display_options_xml() ->
    <<
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n",
        "<display_options>\n",
        "<platform name=\"*\">\n",
        "<option name=\"specified-fonts\">true</option>\n",
        "</platform>\n",
        "</display_options>\n"
    >>.

%% @private
-spec epub_stylesheet_css() -> Css when Css :: binary().
epub_stylesheet_css() ->
    <<
        "body.content-inner{font-family:Lato,Arial,sans-serif;line-height:1.55;color:#24292f;",
        "max-width:52rem;margin:2rem auto;padding:0 1rem}",
        ".title-container{text-align:center;margin-top:20vh}",
        "a{color:#0969da;text-decoration:none}a:hover{text-decoration:underline}",
        "pre{white-space:pre-wrap;background:#f6f8fa;border-radius:6px;padding:1em;overflow-x:auto}",
        "code{font-family:ui-monospace,SFMono-Regular,Consolas,monospace}",
        "code.inline{background:#f6f8fa;border-radius:4px;padding:.1em .3em}",
        ".summary{margin:1rem 0}.summary-row{margin:.65rem 0}",
        ".summary-signature,.signature{font-family:ui-monospace,SFMono-Regular,Consolas,monospace}",
        ".detail{margin:2rem 0}.detail-header{margin-bottom:.5rem}",
        ".attribute{color:#8250df}.docstring table{border-collapse:collapse}",
        ".docstring th,.docstring td{border:1px solid #d0d7de;padding:.35rem .55rem}"
    >>.

%% @private
-spec epub_runtime_script() -> Script when Script :: binary().
epub_runtime_script() ->
    <<"document.documentElement.classList.add(\"epub\");\n">>.

%% @private
-spec write_pages_loop(Remaining, AllPages, ProjectRoot, Config, AssetPaths, Acc) -> result([page()]) when
    Remaining :: [rendered_page()],
    AllPages :: [rendered_page()],
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    AssetPaths :: asset_paths(),
    Acc :: [page()].
write_pages_loop([Page | Rest], AllPages, ProjectRoot, Config, AssetPaths, Acc) ->
    case write_page(Page, AllPages, ProjectRoot, Config, AssetPaths) of
        ok ->
            write_pages_loop(Rest, AllPages, ProjectRoot, Config, AssetPaths, [public_page(Page) | Acc]);
        Error = {error, _Reason} ->
            Error
    end;
write_pages_loop([], _AllPages, _ProjectRoot, _Config, _AssetPaths, Acc) ->
    {ok, lists:reverse(Acc)}.

%% @private
-spec write_page(Page, AllPages, ProjectRoot, Config, AssetPaths) -> ok | {error, dynamic()} when
    Page :: rendered_page(),
    AllPages :: [rendered_page()],
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    AssetPaths :: asset_paths().
write_page(Page = #{output := Output}, AllPages, ProjectRoot, Config, AssetPaths) ->
    Navigation = navigation_html(Page, AllPages),
    SourceLink = source_link(Page, ProjectRoot, Config),
    Footer = footer_html(Page),
    case file:write_file(Output, html_page(Page, Navigation, source_link_html(SourceLink), Footer, AssetPaths)) of
        ok ->
            ok;
        {error, Reason} ->
            {error, {write, Output, Reason}}
    end.

%% @private
-spec public_page(Page) -> PublicPage when Page :: rendered_page(), PublicPage :: page().
public_page(#{kind := Kind, source := Source, output := Output, title := Title}) ->
    #{kind => Kind, source => Source, output => Output, title => Title}.

%% @private
-spec ensure_output_dir(OutputDir) -> ok | {error, file:posix()} when OutputDir :: file:filename_all().
ensure_output_dir(OutputDir) ->
    filelib:ensure_dir(filename:join(OutputDir, ".keep")).

%% @private
-spec source_file(SourceDir, Module) -> result(file:filename()) when
    SourceDir :: file:filename_all(), Module :: module().
source_file(SourceDir, Module) ->
    Name = atom_to_list(Module) ++ ".erl",
    case find_source([path_string(SourceDir)], Name) of
        {ok, Source} ->
            {ok, Source};
        not_found ->
            {error, {module_source_not_found, Module, SourceDir}}
    end.

%% @private
-spec find_source(Dirs, Name) -> {ok, file:filename()} | not_found when Dirs :: [file:filename()], Name :: string().
find_source([], _Name) ->
    not_found;
find_source([Dir | Rest], Name) ->
    Candidate = filename:join(Dir, Name),
    case filelib:is_file(Candidate) of
        true ->
            {ok, Candidate};
        false ->
            find_source(Rest ++ subdirs(Dir), Name)
    end.

%% @private
-spec subdirs(Dir) -> [file:filename()] when Dir :: file:filename().
subdirs(Dir) ->
    case file:list_dir(Dir) of
        {ok, Entries} ->
            [
                filename:join(Dir, Entry)
             || Entry <- lists:sort(Entries),
                filelib:is_dir(filename:join(Dir, Entry))
            ];
        {error, _Reason} ->
            []
    end.

%% @private
-spec module_model(Source, SourceDir, HeaderRecords) -> result(module_model()) when
    Source :: file:filename_all(), SourceDir :: file:filename_all(), HeaderRecords :: record_index().
module_model(Source, SourceDir, HeaderRecords) ->
    IncludeDir = filename:join(filename:dirname(path_string(SourceDir)), "include"),
    case epp:parse_file(path_string(Source), [IncludeDir], []) of
        {ok, Forms} ->
            case first_form_error(Forms) of
                none ->
                    Records = record_declarations(Source, HeaderRecords),
                    {ok, #{
                        doc => join_docs(doc_binaries(Forms)),
                        source_line => module_source_line(Forms),
                        callbacks => callbacks(Forms),
                        functions => public_functions(Forms),
                        types => visible_types(Forms, Records)
                    }};
                {error, Reason} ->
                    {error, {module_doc, Source, Reason}}
            end;
        {error, Reason} ->
            {error, {module_doc, Source, Reason}}
    end.

%% @private
-spec first_form_error(Forms) -> none | {error, dynamic()} when Forms :: [parsed_form()].
first_form_error([{error, Reason} | _Forms]) ->
    {error, Reason};
first_form_error([_Form | Forms]) ->
    first_form_error(Forms);
first_form_error([]) ->
    none.

%% @private
-spec module_source_line(Forms) -> SourceLine when
    Forms :: [parsed_form()], SourceLine :: pos_integer() | undefined.
module_source_line([{attribute, Anno, module, _Module} | _Forms]) ->
    anno_source_line(Anno);
module_source_line([_Form | Forms]) ->
    module_source_line(Forms);
module_source_line([]) ->
    undefined.

%% @private
-spec form_source_line(Form) -> SourceLine when Form :: parsed_form(), SourceLine :: pos_integer() | undefined.
form_source_line({attribute, Anno, _Name, _Value}) ->
    anno_source_line(Anno);
form_source_line({function, Anno, _Name, _Arity, _Clauses}) ->
    anno_source_line(Anno).

%% @private
-spec anno_source_line(Anno) -> SourceLine when Anno :: erl_anno:anno(), SourceLine :: pos_integer() | undefined.
anno_source_line(Anno) ->
    try erl_anno:line(Anno) of
        Line when is_integer(Line), Line > 0 ->
            Line;
        _Other ->
            undefined
    catch
        _Class:_Reason ->
            undefined
    end.

%% @private
-spec record_header_declarations(IncludeDir) -> Records when
    IncludeDir :: file:filename_all(), Records :: record_index().
record_header_declarations(IncludeDir) ->
    case record_header_files(path_string(IncludeDir)) of
        {ok, Headers} ->
            lists:foldl(
                fun(Header, Acc) -> record_declarations_from_header(Header, IncludeDir, Acc) end,
                #{},
                Headers
            );
        {error, _Reason} ->
            #{}
    end.

%% @private
-spec record_declarations(Source, HeaderRecords) -> Records when
    Source :: file:filename_all(), HeaderRecords :: record_index(), Records :: record_index().
record_declarations(Source, HeaderRecords) ->
    record_declarations_from_source(Source, HeaderRecords).

%% @private
-spec record_header_files(Dir) -> result([file:filename()]) when Dir :: file:filename().
record_header_files(Dir) ->
    case file:list_dir(Dir) of
        {ok, Entries} ->
            record_header_entries(Dir, lists:sort(Entries), []);
        {error, Reason} ->
            {error, {include_dir, Dir, Reason}}
    end.

%% @private
-spec record_header_entries(Dir, Entries, Acc) -> result([file:filename()]) when
    Dir :: file:filename(), Entries :: [file:filename()], Acc :: [file:filename()].
record_header_entries(Dir, [Entry | Entries], Acc) ->
    Path = filename:join(Dir, Entry),
    case filelib:is_dir(Path) of
        true ->
            case record_header_files(Path) of
                {ok, Files} ->
                    record_header_entries(Dir, Entries, Files ++ Acc);
                Error = {error, _Reason} ->
                    Error
            end;
        false ->
            record_header_entries(Dir, Entries, maybe_add_record_header_file(Entry, Path, Acc))
    end;
record_header_entries(_Dir, [], Acc) ->
    {ok, Acc}.

%% @private
-spec maybe_add_record_header_file(Entry, Path, Acc) -> Acc2 when
    Entry :: file:filename(), Path :: file:filename(), Acc :: [file:filename()], Acc2 :: [file:filename()].
maybe_add_record_header_file(Entry, Path, Acc) ->
    case filename:extension(Entry) of
        ".hrl" ->
            [Path | Acc];
        _Other ->
            Acc
    end.

%% @private
-spec record_declarations_from_header(Header, IncludeDir, Acc) -> Records when
    Header :: file:filename_all(),
    IncludeDir :: file:filename_all(),
    Acc :: record_index(),
    Records :: record_index().
record_declarations_from_header(Header, IncludeDir, Acc) ->
    case epp:parse_file(path_string(Header), [path_string(IncludeDir)], []) of
        {ok, Forms} ->
            add_record_forms(Forms, Acc);
        {error, _Reason} ->
            Acc
    end.

%% @private
-spec record_declarations_from_source(Source, Acc) -> Records when
    Source :: file:filename_all(), Acc :: record_index(), Records :: record_index().
record_declarations_from_source(Source, Acc) ->
    case source_has_record_declaration(Source) of
        true ->
            add_source_record_forms(Source, Acc);
        false ->
            Acc
    end.

%% @private
-spec source_has_record_declaration(Source) -> boolean() when Source :: file:filename_all().
source_has_record_declaration(Source) ->
    case file:read_file(path_string(Source)) of
        {ok, Contents} ->
            binary:match(Contents, <<"-record(">>) =/= nomatch;
        {error, _Reason} ->
            false
    end.

%% @private
-spec add_source_record_forms(Source, Acc) -> Records when
    Source :: file:filename_all(), Acc :: record_index(), Records :: record_index().
add_source_record_forms(Source, Acc) ->
    case file:read_file(path_string(Source)) of
        {ok, Contents} ->
            case unicode:characters_to_list(Contents) of
                SourceText when is_list(SourceText) ->
                    add_source_record_forms_from_text(SourceText, Acc);
                _Other ->
                    Acc
            end;
        {error, _Reason} ->
            Acc
    end.

%% @private
-spec add_source_record_forms_from_text(SourceText, Acc) -> Records when
    SourceText :: string(), Acc :: record_index(), Records :: record_index().
add_source_record_forms_from_text(SourceText, Acc) ->
    case erl_scan:string(SourceText, {1, 1}, []) of
        {ok, Tokens, _EndLocation} ->
            add_source_record_token_forms(Tokens, Acc);
        {error, _ErrorInfo, _ErrorLocation} ->
            Acc
    end.

%% @private
-spec add_source_record_token_forms(Tokens, Acc) -> Records when
    Tokens :: [dynamic()], Acc :: record_index(), Records :: record_index().
add_source_record_token_forms(Tokens, Acc) ->
    case take_form_tokens(Tokens, []) of
        {ok, FormTokens, Rest} ->
            Acc2 =
                case erl_parse:parse_form(FormTokens) of
                    {ok, Form} ->
                        add_record_form(Form, Acc);
                    {error, _ErrorInfo} ->
                        Acc
                end,
            add_source_record_token_forms(Rest, Acc2);
        done ->
            Acc
    end.

%% @private
-spec take_form_tokens(Tokens, Acc) -> {ok, FormTokens, Rest} | done when
    Tokens :: [dynamic()],
    Acc :: [dynamic()],
    FormTokens :: [dynamic()],
    Rest :: [dynamic()].
take_form_tokens([{dot, _Anno} = Dot | Tokens], Acc) ->
    {ok, lists:reverse([Dot | Acc]), Tokens};
take_form_tokens([Token | Tokens], Acc) ->
    take_form_tokens(Tokens, [Token | Acc]);
take_form_tokens([], _Acc) ->
    done.

%% @private
-spec add_record_forms(Forms, Acc) -> Records when
    Forms :: [parsed_form()], Acc :: record_index(), Records :: record_index().
add_record_forms([Form | Forms], Acc) ->
    add_record_forms(Forms, add_record_form(Form, Acc));
add_record_forms([], Acc) ->
    Acc.

%% @private
-spec add_record_form(Form, Acc) -> Records when
    Form :: parsed_form(), Acc :: record_index(), Records :: record_index().
add_record_form({attribute, _Anno, record, {Name, Fields}}, Acc) ->
    maps:put(Name, record_fields(Fields), Acc);
add_record_form(_Form, Acc) ->
    Acc.

%% @private
-spec record_fields(Fields) -> RecordFields when Fields :: [parsed_form()], RecordFields :: [record_field()].
record_fields([Field | Fields]) ->
    case record_field(Field) of
        {ok, RecordField} ->
            [RecordField | record_fields(Fields)];
        skip ->
            record_fields(Fields)
    end;
record_fields([]) ->
    [].

%% @private
-spec record_field(Field) -> {ok, RecordField} | skip when
    Field :: parsed_form(), RecordField :: record_field().
record_field({typed_record_field, Field, Type}) ->
    case record_field_name(Field) of
        {ok, Name} ->
            {ok, #{name => Name, type => Type}};
        skip ->
            skip
    end;
record_field(Field) ->
    case record_field_name(Field) of
        {ok, Name} ->
            {ok, #{name => Name}};
        skip ->
            skip
    end.

%% @private
-spec record_field_name(Field) -> {ok, Name} | skip when Field :: parsed_form(), Name :: atom().
record_field_name({record_field, _Anno, {atom, _AtomAnno, Name}}) ->
    {ok, Name};
record_field_name({record_field, _Anno, {atom, _AtomAnno, Name}, _Default}) ->
    {ok, Name};
record_field_name(_Field) ->
    skip.

%% @private
-spec module_markdown(Module, Model, RenderOptions, LinkContext) -> Markdown when
    Module :: module(),
    Model :: module_model(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    LinkContext :: spec_link_context(),
    Markdown :: binary().
module_markdown(
    Module,
    #{callbacks := Callbacks, doc := Doc, functions := Functions, types := Types},
    RenderOptions,
    LinkContext
) ->
    ModuleName = atom_to_binary(Module),
    iolist_to_binary([
        "# ",
        ModuleName,
        "\n\n",
        markdown_doc_section(Doc, RenderOptions),
        api_summary(Functions, Types, Callbacks, RenderOptions),
        api_section(<<"types">>, <<"Types">>, <<"types-list">>, [
            api_type_markdown(Type, RenderOptions, LinkContext)
         || Type <- Types
        ]),
        api_section(<<"callbacks">>, <<"Callbacks">>, <<"callbacks-list">>, [
            api_callback_markdown(Callback, RenderOptions, LinkContext)
         || Callback <- Callbacks
        ]),
        api_section(<<"functions">>, <<"Functions">>, <<"functions-list">>, [
            api_function_markdown(Function, RenderOptions, LinkContext)
         || Function <- Functions
        ])
    ]).

%% @private
-spec markdown_doc_section(Doc, RenderOptions) -> Markdown when
    Doc :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Markdown :: iodata().
markdown_doc_section(<<>>, _RenderOptions) ->
    [];
markdown_doc_section(Doc, RenderOptions) ->
    [prefixed_doc_html(Doc, <<"module">>, RenderOptions), "\n\n"].

%% @private
-spec api_summary(Functions, Types, Callbacks, RenderOptions) -> Markdown when
    Functions :: [api_function()],
    Types :: [api_type()],
    Callbacks :: [api_callback()],
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Markdown :: iodata().
api_summary(Functions, Types, Callbacks, RenderOptions) ->
    TypesSummary = api_summary_block(
        <<"summary-types">>,
        <<"Types">>,
        <<"types">>,
        [api_type_summary_row(Type) || Type <- Types]
    ),
    FunctionsSummary = api_summary_block(
        <<"summary-functions">>,
        <<"Functions">>,
        <<"functions">>,
        [api_function_summary_row(Function, RenderOptions) || Function <- Functions]
    ),
    CallbacksSummary = api_summary_block(
        <<"summary-callbacks">>,
        <<"Callbacks">>,
        <<"callbacks">>,
        [api_callback_summary_row(Callback, RenderOptions) || Callback <- Callbacks]
    ),
    case [Block || Block <- [TypesSummary, CallbacksSummary, FunctionsSummary], Block =/= []] of
        [] ->
            [];
        Blocks ->
            [
                "<section id=\"summary\" class=\"details-list\">\n",
                "<h1 class=\"section-heading\"><a class=\"hover-link\" href=\"#summary\">",
                "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
                "<span class=\"text\">Summary</span></h1>\n",
                Blocks,
                "</section>\n\n"
            ]
    end.

%% @private
-spec api_summary_block(Class, Title, Anchor, Rows) -> Markdown when
    Class :: binary(), Title :: binary(), Anchor :: binary(), Rows :: [iodata()], Markdown :: iodata().
api_summary_block(_Class, _Title, _Anchor, []) ->
    [];
api_summary_block(Class, Title, Anchor, Rows) ->
    [
        "<div class=\"",
        Class,
        " summary\">\n",
        "<h3><a href=\"#",
        Anchor,
        "\">",
        Title,
        "</a></h3>\n",
        Rows,
        "</div>\n"
    ].

%% @private
-spec api_function_summary_row(Function, RenderOptions) -> Markdown when
    Function :: api_function(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Markdown :: iodata().
api_function_summary_row(#{name := Name, arity := Arity, doc := Doc, specs := Specs}, RenderOptions) ->
    api_summary_row(
        function_anchor(Name, Arity),
        function_summary_signature(Name, Arity, Specs),
        summary_synopsis_html(Doc, RenderOptions)
    ).

%% @private
-spec api_callback_summary_row(Callback, RenderOptions) -> Markdown when
    Callback :: api_callback(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Markdown :: iodata().
api_callback_summary_row(#{name := Name, arity := Arity, doc := Doc, specs := Specs}, RenderOptions) ->
    api_summary_row(
        callback_anchor(Name, Arity),
        callback_summary_signature(Name, Arity, Specs),
        summary_synopsis_html(Doc, RenderOptions)
    ).

%% @private
-spec api_type_summary_row(Type) -> Markdown when Type :: api_type(), Markdown :: iodata().
api_type_summary_row(#{name := Name, arity := Arity}) ->
    api_summary_row(type_anchor(Name, Arity), type_summary_signature(Name, Arity), []).

%% @private
-spec api_summary_row(Anchor, Signature, Synopsis) -> Markdown when
    Anchor :: binary(), Signature :: binary(), Synopsis :: iodata(), Markdown :: iodata().
api_summary_row(Anchor, Signature, Synopsis) ->
    EscapedAnchor = markdown_util_encode:encode(Anchor, true),
    EscapedSignature = markdown_util_encode:encode(Signature, true),
    [
        "<div class=\"summary-row\">\n",
        "<div class=\"summary-signature\"><a href=\"#",
        EscapedAnchor,
        "\" data-no-tooltip=\"\" translate=\"no\">",
        EscapedSignature,
        "</a></div>\n",
        Synopsis,
        "</div>\n"
    ].

%% @private
-spec function_anchor(Name, Arity) -> Anchor when Name :: atom(), Arity :: arity(), Anchor :: binary().
function_anchor(Name, Arity) ->
    api_label(Name, Arity).

%% @private
-spec type_anchor(Name, Arity) -> Anchor when Name :: atom(), Arity :: arity(), Anchor :: binary().
type_anchor(Name, Arity) ->
    Label = api_label(Name, Arity),
    <<"t:", Label/bytes>>.

%% @private
-spec callback_anchor(Name, Arity) -> Anchor when Name :: atom(), Arity :: arity(), Anchor :: binary().
callback_anchor(Name, Arity) ->
    Label = api_label(Name, Arity),
    <<"c:", Label/bytes>>.

%% @private
-spec function_summary_signature(Name, Arity, Specs) -> Signature when
    Name :: atom(), Arity :: arity(), Specs :: [api_spec()], Signature :: binary().
function_summary_signature(Name, Arity, [Spec | _Specs]) ->
    spec_signature(Spec, api_label(Name, Arity));
function_summary_signature(Name, Arity, []) ->
    api_label(Name, Arity).

%% @private
-spec callback_summary_signature(Name, Arity, Specs) -> Signature when
    Name :: atom(), Arity :: arity(), Specs :: [api_spec()], Signature :: binary().
callback_summary_signature(Name, Arity, [Spec | _Specs]) ->
    spec_signature(Spec, api_label(Name, Arity));
callback_summary_signature(Name, Arity, []) ->
    api_label(Name, Arity).

%% @private
-spec spec_signature(Spec, Fallback) -> Signature when
    Spec :: api_spec(), Fallback :: binary(), Signature :: binary().
spec_signature(#{source := <<"-spec ", Rest/binary>>}, Fallback) ->
    case binary:match(Rest, <<" ->">>) of
        {End, _Length} when End > 0 ->
            normalize_inline_whitespace(binary:part(Rest, 0, End));
        _Other ->
            Fallback
    end;
spec_signature(#{source := <<"-callback ", Rest/binary>>}, Fallback) ->
    case binary:match(Rest, <<" ->">>) of
        {End, _Length} when End > 0 ->
            normalize_inline_whitespace(binary:part(Rest, 0, End));
        _Other ->
            Fallback
    end;
spec_signature(_Spec, Fallback) ->
    Fallback.

%% @private
-spec type_summary_signature(Name, Arity) -> Signature when Name :: atom(), Arity :: arity(), Signature :: binary().
type_summary_signature(Name, 0) ->
    <<(atom_to_binary(Name))/bytes, "()">>;
type_summary_signature(Name, 1) ->
    <<(atom_to_binary(Name))/bytes, "(T)">>;
type_summary_signature(Name, Arity) ->
    <<(atom_to_binary(Name))/bytes, "(", (type_variables(Arity))/bytes, ")">>.

%% @private
-spec type_variables(Arity) -> Variables when Arity :: arity(), Variables :: binary().
type_variables(Arity) ->
    iolist_to_binary(lists:join(<<", ">>, [type_variable(Index) || Index <- lists:seq(1, Arity)])).

%% @private
-spec type_variable(Index) -> Variable when Index :: pos_integer(), Variable :: binary().
type_variable(Index) ->
    <<"T", (integer_to_binary(Index))/bytes>>.

%% @private
-spec summary_synopsis_html(Doc, RenderOptions) -> Html when
    Doc :: binary(), RenderOptions :: markdown_options:t() | markdown_options:castable(), Html :: iodata().
summary_synopsis_html(Doc, RenderOptions) ->
    case first_doc_paragraph(Doc) of
        <<>> ->
            [];
        Paragraph ->
            {ok, Html} = markdown:to_html_with_options(Paragraph, RenderOptions),
            ["<div class=\"summary-synopsis\">", Html, "</div>\n"]
    end.

%% @private
-spec first_doc_paragraph(Doc) -> Paragraph when Doc :: binary(), Paragraph :: binary().
first_doc_paragraph(Doc) ->
    Trimmed = trim_whitespace(Doc),
    case binary:match(Trimmed, <<"\n\n">>) of
        {End, _Length} ->
            trim_whitespace(binary:part(Trimmed, 0, End));
        nomatch ->
            Trimmed
    end.

%% @private
-spec api_section(Anchor, Title, ListClass, Items) -> Markdown when
    Anchor :: binary(),
    Title :: binary(),
    ListClass :: binary(),
    Items :: [iodata()],
    Markdown :: iodata().
api_section(_Anchor, _Title, _ListClass, []) ->
    [];
api_section(Anchor, Title, ListClass, Items) ->
    EscapedAnchor = markdown_util_encode:encode(Anchor, true),
    EscapedTitle = markdown_util_encode:encode(Title, true),
    EscapedListClass = markdown_util_encode:encode(ListClass, true),
    [
        "<section id=\"",
        EscapedAnchor,
        "\" class=\"details-list\">\n",
        "<h1 class=\"section-heading\"><a class=\"hover-link\" href=\"#",
        EscapedAnchor,
        "\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
        "<span class=\"text\">",
        EscapedTitle,
        "</span></h1>\n",
        "<div class=\"",
        EscapedListClass,
        "\">\n",
        Items,
        "</div>\n",
        "</section>\n\n"
    ].

%% @private
-spec api_function_markdown(Function, RenderOptions, LinkContext) -> Markdown when
    Function :: api_function(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    LinkContext :: spec_link_context(),
    Markdown :: iodata().
api_function_markdown(
    #{name := Name, arity := Arity, doc := Doc, source_line := SourceLine, specs := Specs},
    RenderOptions,
    LinkContext
) ->
    api_detail_markdown(
        <<"function">>,
        function_anchor(Name, Arity),
        function_summary_signature(Name, Arity, Specs),
        Specs,
        Doc,
        SourceLine,
        RenderOptions,
        LinkContext
    ).

%% @private
-spec api_callback_markdown(Callback, RenderOptions, LinkContext) -> Markdown when
    Callback :: api_callback(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    LinkContext :: spec_link_context(),
    Markdown :: iodata().
api_callback_markdown(
    #{name := Name, arity := Arity, doc := Doc, source_line := SourceLine, specs := Specs},
    RenderOptions,
    LinkContext
) ->
    api_detail_markdown(
        <<"callback">>,
        callback_anchor(Name, Arity),
        callback_summary_signature(Name, Arity, Specs),
        Specs,
        Doc,
        SourceLine,
        RenderOptions,
        LinkContext
    ).

%% @private
-spec api_type_markdown(Type, RenderOptions, LinkContext) -> Markdown when
    Type :: api_type(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    LinkContext :: spec_link_context(),
    Markdown :: iodata().
api_type_markdown(
    #{name := Name, arity := Arity, doc := Doc, source_line := SourceLine, declaration := Declaration},
    RenderOptions,
    LinkContext
) ->
    api_detail_markdown(
        <<"type">>,
        type_anchor(Name, Arity),
        type_summary_signature(Name, Arity),
        [Declaration],
        Doc,
        SourceLine,
        RenderOptions,
        LinkContext
    ).

%% @private
-spec api_detail_markdown(Kind, Anchor, Signature, Blocks, Doc, SourceLine, RenderOptions, LinkContext) -> Markdown when
    Kind :: binary(),
    Anchor :: binary(),
    Signature :: binary(),
    Blocks :: [api_spec()],
    Doc :: binary(),
    SourceLine :: pos_integer() | undefined,
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    LinkContext :: spec_link_context(),
    Markdown :: iodata().
api_detail_markdown(Kind, Anchor, Signature, Blocks, Doc, SourceLine, RenderOptions, LinkContext) ->
    EscapedKind = markdown_util_encode:encode(Kind, true),
    EscapedAnchor = markdown_util_encode:encode(Anchor, true),
    EscapedSignature = markdown_util_encode:encode(Signature, true),
    SourceLink = source_link_html(source_action_link(LinkContext, SourceLine)),
    [
        "<section class=\"detail\" id=\"",
        EscapedAnchor,
        "\">\n",
        "<div class=\"detail-header\">\n",
        "<a href=\"#",
        EscapedAnchor,
        "\" class=\"detail-link\" data-no-tooltip=\"\" aria-label=\"Link to this ",
        EscapedKind,
        "\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>\n",
        "<div class=\"heading-with-actions\">\n",
        "<h1 class=\"signature\" translate=\"no\">",
        EscapedSignature,
        "</h1>\n",
        SourceLink,
        "</div>\n",
        "</div>\n",
        "<section class=\"docstring\">\n",
        api_detail_specs(Blocks, LinkContext),
        api_detail_doc(Doc, Anchor, RenderOptions),
        "</section>\n",
        "</section>\n\n"
    ].

%% @private
-spec api_label(Name, Arity) -> Label when Name :: atom(), Arity :: arity(), Label :: binary().
api_label(Name, Arity) ->
    <<(atom_to_binary(Name))/bytes, "/", (integer_to_binary(Arity))/bytes>>.

%% @private
-spec normalize_inline_whitespace(Binary) -> Normalized when Binary :: binary(), Normalized :: binary().
normalize_inline_whitespace(Binary) ->
    re:replace(trim_whitespace(Binary), "\\s+", " ", [global, {return, binary}]).

%% @private
-spec api_detail_specs(Blocks, LinkContext) -> Html when
    Blocks :: [api_spec()], LinkContext :: spec_link_context(), Html :: iodata().
api_detail_specs([], _LinkContext) ->
    [];
api_detail_specs(Blocks, LinkContext) ->
    ["<div class=\"specs\">\n", [api_detail_spec_block(Block, LinkContext) || Block <- Blocks], "</div>\n"].

%% @private
-spec api_detail_spec_block(Block, LinkContext) -> Html when
    Block :: api_spec(), LinkContext :: spec_link_context(), Html :: iodata().
api_detail_spec_block(#{kind := Kind, source := Source}, LinkContext) ->
    Prefix = spec_attribute_prefix(Kind),
    Rest = spec_attribute_rest(Prefix, Source),
    [
        "<pre translate=\"no\"><span class=\"attribute\">",
        Prefix,
        "</span>",
        spec_attribute_body(Kind, Rest, LinkContext),
        "</pre>\n"
    ].

%% @private
-spec spec_attribute_prefix(Kind) -> Prefix when Kind :: spec_kind(), Prefix :: binary().
spec_attribute_prefix(spec) ->
    <<"-spec">>;
spec_attribute_prefix(type) ->
    <<"-type">>;
spec_attribute_prefix(opaque) ->
    <<"-opaque">>;
spec_attribute_prefix(callback) ->
    <<"-callback">>.

%% @private
-spec spec_attribute_rest(Prefix, Source) -> Rest when Prefix :: binary(), Source :: binary(), Rest :: binary().
spec_attribute_rest(Prefix, Source) ->
    PrefixSize = byte_size(Prefix),
    case Source of
        <<Prefix:PrefixSize/binary, Rest/binary>> ->
            Rest;
        _Other ->
            <<" ", Source/bytes>>
    end.

%% @private
-spec spec_attribute_body(Kind, Source, LinkContext) -> Html when
    Kind :: spec_kind(), Source :: binary(), LinkContext :: spec_link_context(), Html :: iodata().
spec_attribute_body(spec, Source, LinkContext) ->
    spec_source_html(Source, LinkContext);
spec_attribute_body(type, Source, LinkContext) ->
    type_declaration_source_html(Source, LinkContext);
spec_attribute_body(opaque, Source, LinkContext) ->
    type_declaration_source_html(Source, LinkContext);
spec_attribute_body(callback, Source, LinkContext) ->
    spec_source_html(Source, LinkContext).

%% @private
-spec type_declaration_source_html(Source, LinkContext) -> Html when
    Source :: binary(), LinkContext :: spec_link_context(), Html :: iodata().
type_declaration_source_html(Source, LinkContext) ->
    case binary:match(Source, <<" ::">>) of
        {TypeEnd, _Length} ->
            Head = binary:part(Source, 0, TypeEnd),
            Tail = binary:part(Source, TypeEnd, byte_size(Source) - TypeEnd),
            [spec_text_html(Head), spec_source_html(Tail, LinkContext)];
        nomatch ->
            spec_source_html(Source, LinkContext)
    end.

%% @private
-spec spec_source_html(Source, LinkContext) -> Html when
    Source :: binary(), LinkContext :: spec_link_context(), Html :: iodata().
spec_source_html(<<>>, _LinkContext) ->
    [];
spec_source_html(Source, LinkContext) ->
    case spec_type_call(Source) of
        {ok, Call, Rest} ->
            [spec_type_call_html(Call, LinkContext), spec_source_html(Rest, LinkContext)];
        nomatch ->
            <<Char, Rest/binary>> = Source,
            [spec_escape_char(Char), spec_source_html(Rest, LinkContext)]
    end.

%% @private
-spec spec_type_call(Source) -> {ok, Call, Rest} | nomatch when
    Source :: binary(), Call :: map(), Rest :: binary().
spec_type_call(Source) ->
    case parse_atom(Source) of
        {ok, First, FirstText, <<$:, AfterColon/binary>>} ->
            spec_remote_type_call(First, FirstText, AfterColon);
        {ok, Name, NameText, AfterName = <<$(, _Rest/binary>>} ->
            spec_local_type_call(Name, NameText, AfterName);
        _Other ->
            nomatch
    end.

%% @private
-spec spec_remote_type_call(Module, ModuleText, Source) -> {ok, Call, Rest} | nomatch when
    Module :: atom(), ModuleText :: binary(), Source :: binary(), Call :: map(), Rest :: binary().
spec_remote_type_call(Module, ModuleText, Source) ->
    case parse_atom(Source) of
        {ok, Name, NameText, AfterName = <<$(, _Rest/binary>>} ->
            case parse_parenthesized(AfterName) of
                {ok, Args, Rest} ->
                    Label = <<ModuleText/bytes, ":", NameText/bytes>>,
                    {ok,
                        #{
                            module => Module,
                            name => Name,
                            arity => type_args_arity(Args),
                            label => Label,
                            args => Args
                        },
                        Rest};
                nomatch ->
                    nomatch
            end;
        _Other ->
            nomatch
    end.

%% @private
-spec spec_local_type_call(Name, NameText, Source) -> {ok, Call, Rest} | nomatch when
    Name :: atom(), NameText :: binary(), Source :: binary(), Call :: map(), Rest :: binary().
spec_local_type_call(Name, NameText, Source) ->
    case parse_parenthesized(Source) of
        {ok, Args, Rest} ->
            {ok,
                #{
                    name => Name,
                    arity => type_args_arity(Args),
                    label => NameText,
                    args => Args
                },
                Rest};
        nomatch ->
            nomatch
    end.

%% @private
-spec spec_type_call_html(Call, LinkContext) -> Html when
    Call :: map(), LinkContext :: spec_link_context(), Html :: iodata().
spec_type_call_html(Call = #{label := Label, args := Args}, LinkContext) ->
    LabelHtml = spec_text_html(Label),
    ArgsHtml = spec_source_html(Args, LinkContext),
    case spec_type_href(Call, LinkContext) of
        {ok, Href} ->
            EscapedHref = markdown_util_encode:encode(Href, true),
            ["<a href=\"", EscapedHref, "\">", LabelHtml, "</a>(", ArgsHtml, ")"];
        not_found ->
            [LabelHtml, "(", ArgsHtml, ")"]
    end.

%% @private
-spec spec_type_href(Call, LinkContext) -> {ok, Href} | not_found when
    Call :: map(), LinkContext :: spec_link_context(), Href :: binary().
spec_type_href(#{module := Module, name := Name, arity := Arity}, LinkContext) ->
    CurrentModule = maps:get(module, LinkContext),
    TypeIndex = maps:get(types, LinkContext),
    case public_type(Module, Name, Arity, TypeIndex) of
        true when Module =:= CurrentModule ->
            {ok, local_type_href(Name, Arity)};
        true ->
            {ok, module_type_href(Module, Name, Arity)};
        false ->
            otp_type_href(Module, Name, Arity)
    end;
spec_type_href(#{name := Name, arity := Arity}, LinkContext) ->
    CurrentModule = maps:get(module, LinkContext),
    TypeIndex = maps:get(types, LinkContext),
    case public_type(CurrentModule, Name, Arity, TypeIndex) of
        true ->
            {ok, local_type_href(Name, Arity)};
        false ->
            otp_type_href(undefined, Name, Arity)
    end.

%% @private
-spec public_type(Module, Name, Arity, TypeIndex) -> boolean() when
    Module :: module(), Name :: atom(), Arity :: arity(), TypeIndex :: type_index().
public_type(Module, Name, Arity, TypeIndex) ->
    TypeMap = maps:get(Module, TypeIndex, #{}),
    maps:is_key({Name, Arity}, TypeMap).

%% @private
-spec local_type_href(Name, Arity) -> Href when Name :: atom(), Arity :: arity(), Href :: binary().
local_type_href(Name, Arity) ->
    Anchor = type_anchor(Name, Arity),
    <<"#", Anchor/bytes>>.

%% @private
-spec module_type_href(Module, Name, Arity) -> Href when
    Module :: module(), Name :: atom(), Arity :: arity(), Href :: binary().
module_type_href(Module, Name, Arity) ->
    Anchor = type_anchor(Name, Arity),
    <<(atom_to_binary(Module))/bytes, ".html#", Anchor/bytes>>.

%% @private
-spec otp_type_href(Module, Name, Arity) -> {ok, Href} | not_found when
    Module :: module() | undefined, Name :: atom(), Arity :: arity(), Href :: binary().
otp_type_href(undefined, Name, 0) ->
    case erlang_type(Name) of
        true ->
            {ok, <<"https://www.erlang.org/doc/apps/erts/erlang.html#t:", (atom_to_binary(Name))/bytes, "/0">>};
        false ->
            not_found
    end;
otp_type_href(file, filename, 0) ->
    {ok, <<"https://www.erlang.org/doc/apps/kernel/file.html#t:filename/0">>};
otp_type_href(file, filename_all, 0) ->
    {ok, <<"https://www.erlang.org/doc/apps/kernel/file.html#t:filename_all/0">>};
otp_type_href(_Module, _Name, _Arity) ->
    not_found.

%% @private
-spec erlang_type(Name) -> boolean() when Name :: atom().
erlang_type(any) -> true;
erlang_type(arity) -> true;
erlang_type(atom) -> true;
erlang_type(binary) -> true;
erlang_type(bitstring) -> true;
erlang_type(boolean) -> true;
erlang_type(byte) -> true;
erlang_type(char) -> true;
erlang_type(dynamic) -> true;
erlang_type(float) -> true;
erlang_type(function) -> true;
erlang_type(identifier) -> true;
erlang_type(integer) -> true;
erlang_type(iodata) -> true;
erlang_type(iolist) -> true;
erlang_type(list) -> true;
erlang_type(map) -> true;
erlang_type(maybe_improper_list) -> true;
erlang_type(mfa) -> true;
erlang_type(module) -> true;
erlang_type(nil) -> true;
erlang_type(no_return) -> true;
erlang_type(node) -> true;
erlang_type(non_neg_integer) -> true;
erlang_type(none) -> true;
erlang_type(number) -> true;
erlang_type(pid) -> true;
erlang_type(port) -> true;
erlang_type(pos_integer) -> true;
erlang_type(reference) -> true;
erlang_type(string) -> true;
erlang_type(term) -> true;
erlang_type(timeout) -> true;
erlang_type(tuple) -> true;
erlang_type(_Name) -> false.

%% @private
-spec parse_atom(Source) -> {ok, Atom, Text, Rest} | nomatch when
    Source :: binary(), Atom :: atom(), Text :: binary(), Rest :: binary().
parse_atom(<<Char, _Rest/binary>> = Source) when Char >= $a, Char =< $z ->
    {Text, Rest} = take_atom(Source, <<>>),
    case existing_atom(Text) of
        {ok, Atom} ->
            {ok, Atom, Text, Rest};
        error ->
            nomatch
    end;
parse_atom(_Source) ->
    nomatch.

%% @private
-spec take_atom(Source, Acc) -> {Text, Rest} when
    Source :: binary(), Acc :: binary(), Text :: binary(), Rest :: binary().
take_atom(<<Char, Rest/binary>>, Acc) when
    (Char >= $a andalso Char =< $z) orelse
        (Char >= $A andalso Char =< $Z) orelse
        (Char >= $0 andalso Char =< $9) orelse
        Char =:= $_ orelse
        Char =:= $@
->
    take_atom(Rest, <<Acc/bytes, Char>>);
take_atom(Rest, Acc) ->
    {Acc, Rest}.

%% @private
-spec existing_atom(Text) -> {ok, Atom} | error when Text :: binary(), Atom :: atom().
existing_atom(Text) ->
    try {ok, binary_to_existing_atom(Text, utf8)} of
        Result ->
            Result
    catch
        error:badarg ->
            error
    end.

%% @private
-spec parse_parenthesized(Source) -> {ok, Inside, Rest} | nomatch when
    Source :: binary(), Inside :: binary(), Rest :: binary().
parse_parenthesized(<<$(, Rest/binary>>) ->
    parse_parenthesized(Rest, 1, []);
parse_parenthesized(_Source) ->
    nomatch.

%% @private
-spec parse_parenthesized(Source, Depth, Acc) -> {ok, Inside, Rest} | nomatch when
    Source :: binary(), Depth :: pos_integer(), Acc :: [byte()], Inside :: binary(), Rest :: binary().
parse_parenthesized(<<>>, _Depth, _Acc) ->
    nomatch;
parse_parenthesized(<<$(, Rest/binary>>, Depth, Acc) ->
    parse_parenthesized(Rest, Depth + 1, [$( | Acc]);
parse_parenthesized(<<$), Rest/binary>>, 1, Acc) ->
    {ok, iolist_to_binary(lists:reverse(Acc)), Rest};
parse_parenthesized(<<$), Rest/binary>>, Depth, Acc) ->
    parse_parenthesized(Rest, Depth - 1, [$) | Acc]);
parse_parenthesized(<<Char, Rest/binary>>, Depth, Acc) ->
    parse_parenthesized(Rest, Depth, [Char | Acc]).

%% @private
-spec type_args_arity(Args) -> Arity when Args :: binary(), Arity :: arity().
type_args_arity(Args) ->
    case trim_whitespace(Args) of
        <<>> ->
            0;
        _NonEmpty ->
            1 + top_level_commas(Args, 0, 0, 0)
    end.

%% @private
-spec top_level_commas(Source, ParenDepth, BracketDepth, BraceDepth) -> Count when
    Source :: binary(),
    ParenDepth :: non_neg_integer(),
    BracketDepth :: non_neg_integer(),
    BraceDepth :: non_neg_integer(),
    Count :: non_neg_integer().
top_level_commas(<<>>, _ParenDepth, _BracketDepth, _BraceDepth) ->
    0;
top_level_commas(<<$,, Rest/binary>>, 0, 0, 0) ->
    1 + top_level_commas(Rest, 0, 0, 0);
top_level_commas(<<$(, Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) ->
    top_level_commas(Rest, ParenDepth + 1, BracketDepth, BraceDepth);
top_level_commas(<<$), Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) when ParenDepth > 0 ->
    top_level_commas(Rest, ParenDepth - 1, BracketDepth, BraceDepth);
top_level_commas(<<$[, Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) ->
    top_level_commas(Rest, ParenDepth, BracketDepth + 1, BraceDepth);
top_level_commas(<<$], Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) when BracketDepth > 0 ->
    top_level_commas(Rest, ParenDepth, BracketDepth - 1, BraceDepth);
top_level_commas(<<${, Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) ->
    top_level_commas(Rest, ParenDepth, BracketDepth, BraceDepth + 1);
top_level_commas(<<$}, Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) when BraceDepth > 0 ->
    top_level_commas(Rest, ParenDepth, BracketDepth, BraceDepth - 1);
top_level_commas(<<_Char, Rest/binary>>, ParenDepth, BracketDepth, BraceDepth) ->
    top_level_commas(Rest, ParenDepth, BracketDepth, BraceDepth).

%% @private
-spec spec_text_html(Text) -> Html when Text :: binary(), Html :: iodata().
spec_text_html(<<>>) ->
    [];
spec_text_html(<<Char, Rest/binary>>) ->
    [spec_escape_char(Char), spec_text_html(Rest)].

%% @private
-spec spec_escape_char(Char) -> Html when Char :: byte(), Html :: iodata().
spec_escape_char($&) ->
    "&amp;";
spec_escape_char($<) ->
    "&lt;";
spec_escape_char(Char) ->
    <<Char>>.

%% @private
-spec api_detail_doc(Doc, Prefix, RenderOptions) -> Html when
    Doc :: binary(),
    Prefix :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Html :: iodata().
api_detail_doc(<<>>, _Prefix, _RenderOptions) ->
    [];
api_detail_doc(Doc, Prefix, RenderOptions) ->
    prefixed_doc_html(Doc, Prefix, RenderOptions).

%% @private
-spec callbacks(Forms) -> Callbacks when Forms :: [parsed_form()], Callbacks :: [api_callback()].
callbacks(Forms) ->
    callbacks(Forms, optional_callbacks(Forms), [], []).

%% @private
-spec callbacks(Forms, Optional, PendingDocs, Acc) -> Callbacks when
    Forms :: [parsed_form()],
    Optional :: #{function_id() => true},
    PendingDocs :: [binary()],
    Acc :: [api_callback()],
    Callbacks :: [api_callback()].
callbacks([{attribute, _Anno, doc, Doc} | Forms], Optional, PendingDocs, Acc) ->
    callbacks(Forms, Optional, add_pending_doc(Doc, PendingDocs), Acc);
callbacks([Form = {attribute, _Anno, callback, {{Name, Arity}, _Spec}} | Forms], Optional, PendingDocs, Acc) ->
    Id = {Name, Arity},
    Callback = #{
        name => Name,
        arity => Arity,
        doc => pending_doc(PendingDocs),
        source_line => form_source_line(Form),
        optional => maps:is_key(Id, Optional),
        specs => [spec_block(callback, Form)]
    },
    callbacks(Forms, Optional, [], [Callback | Acc]);
callbacks([{function, _Anno, _Name, _Arity, _Clauses} | Forms], Optional, _PendingDocs, Acc) ->
    callbacks(Forms, Optional, [], Acc);
callbacks([_Form | Forms], Optional, PendingDocs, Acc) ->
    callbacks(Forms, Optional, PendingDocs, Acc);
callbacks([], _Optional, _PendingDocs, Acc) ->
    lists:reverse(Acc).

%% @private
-spec optional_callbacks(Forms) -> Optional when Forms :: [parsed_form()], Optional :: #{function_id() => true}.
optional_callbacks(Forms) ->
    optional_callbacks(Forms, #{}).

%% @private
-spec optional_callbacks(Forms, Acc) -> Optional when
    Forms :: [parsed_form()], Acc :: #{function_id() => true}, Optional :: #{function_id() => true}.
optional_callbacks([{attribute, _Anno, optional_callbacks, Callbacks} | Forms], Acc) ->
    optional_callbacks(Forms, add_exports(Callbacks, Acc));
optional_callbacks([_Form | Forms], Acc) ->
    optional_callbacks(Forms, Acc);
optional_callbacks([], Acc) ->
    Acc.

%% @private
-spec public_functions(Forms) -> Functions when Forms :: [parsed_form()], Functions :: [api_function()].
public_functions(Forms) ->
    public_functions(Forms, exported_functions(Forms), function_specs(Forms), [], []).

%% @private
-spec public_functions(Forms, Exports, Specs, PendingDocs, Acc) -> Functions when
    Forms :: [parsed_form()],
    Exports :: #{function_id() => true},
    Specs :: #{function_id() => [api_spec()]},
    PendingDocs :: [binary()],
    Acc :: [api_function()],
    Functions :: [api_function()].
public_functions([{attribute, _Anno, doc, Doc} | Forms], Exports, Specs, PendingDocs, Acc) ->
    public_functions(Forms, Exports, Specs, add_pending_doc(Doc, PendingDocs), Acc);
public_functions([Form = {function, _Anno, Name, Arity, _Clauses} | Forms], Exports, Specs, PendingDocs, Acc) ->
    Id = {Name, Arity},
    Acc2 =
        case maps:is_key(Id, Exports) of
            true ->
                [
                    #{
                        name => Name,
                        arity => Arity,
                        doc => pending_doc(PendingDocs),
                        source_line => form_source_line(Form),
                        specs => maps:get(Id, Specs, [])
                    }
                    | Acc
                ];
            false ->
                Acc
        end,
    public_functions(Forms, Exports, Specs, [], Acc2);
public_functions([{attribute, _Anno, type, _Type} | Forms], Exports, Specs, _PendingDocs, Acc) ->
    public_functions(Forms, Exports, Specs, [], Acc);
public_functions([{attribute, _Anno, opaque, _Type} | Forms], Exports, Specs, _PendingDocs, Acc) ->
    public_functions(Forms, Exports, Specs, [], Acc);
public_functions([_Form | Forms], Exports, Specs, PendingDocs, Acc) ->
    public_functions(Forms, Exports, Specs, PendingDocs, Acc);
public_functions([], _Exports, _Specs, _PendingDocs, Acc) ->
    lists:reverse(Acc).

%% @private
-spec visible_types(Forms, Records) -> Types when
    Forms :: [parsed_form()], Records :: record_index(), Types :: [api_type()].
visible_types(Forms, Records) ->
    Exports = exported_types(Forms),
    Declarations = type_declarations(Forms, Records),
    DeclarationIndex = type_declaration_index(Declarations),
    Seeds = maps:keys(Exports) ++ exported_function_type_refs(Forms) ++ exported_type_refs(Declarations, Exports),
    Visible = reachable_type_ids(Seeds, DeclarationIndex),
    ExportedTypes = [Api || #{id := Id, api := Api} <- Declarations, maps:is_key(Id, Exports)],
    HelperTypes = [
        Api
     || #{id := Id, api := Api} <- Declarations,
        not maps:is_key(Id, Exports),
        maps:is_key(Id, Visible)
    ],
    ExportedTypes ++ HelperTypes.

%% @private
-spec type_declarations(Forms, Records) -> Declarations when
    Forms :: [parsed_form()], Records :: record_index(), Declarations :: [type_declaration()].
type_declarations(Forms, Records) ->
    type_declarations(Forms, Records, [], []).

%% @private
-spec type_declarations(Forms, Records, PendingDocs, Acc) -> Declarations when
    Forms :: [parsed_form()],
    Records :: record_index(),
    PendingDocs :: [binary()],
    Acc :: [type_declaration()],
    Declarations :: [type_declaration()].
type_declarations([{attribute, _Anno, doc, Doc} | Forms], Records, PendingDocs, Acc) ->
    type_declarations(Forms, Records, add_pending_doc(Doc, PendingDocs), Acc);
type_declarations([Form = {attribute, _Anno, type, {Name, Type, Args}} | Forms], Records, PendingDocs, Acc) ->
    type_declarations(Forms, Records, [], [
        type_declaration(type, Form, Name, Type, Args, Records, PendingDocs) | Acc
    ]);
type_declarations([Form = {attribute, _Anno, opaque, {Name, Type, Args}} | Forms], Records, PendingDocs, Acc) ->
    type_declarations(Forms, Records, [], [
        type_declaration(opaque, Form, Name, Type, Args, Records, PendingDocs) | Acc
    ]);
type_declarations([{function, _Anno, _Name, _Arity, _Clauses} | Forms], Records, _PendingDocs, Acc) ->
    type_declarations(Forms, Records, [], Acc);
type_declarations([_Form | Forms], Records, PendingDocs, Acc) ->
    type_declarations(Forms, Records, PendingDocs, Acc);
type_declarations([], _Records, _PendingDocs, Acc) ->
    lists:reverse(Acc).

%% @private
-spec type_declaration(Kind, Form, Name, Type, Args, Records, PendingDocs) -> Declaration when
    Kind :: type | opaque,
    Form :: parsed_form(),
    Name :: atom(),
    Type :: parsed_form(),
    Args :: [dynamic()],
    Records :: record_index(),
    PendingDocs :: [binary()],
    Declaration :: type_declaration().
type_declaration(Kind, Form, Name, Type, Args, Records, PendingDocs) ->
    Arity = length(Args),
    #{
        id => {Name, Arity},
        refs => local_type_refs(Type),
        api => #{
            kind => Kind,
            name => Name,
            arity => Arity,
            doc => pending_doc(PendingDocs),
            source_line => form_source_line(Form),
            declaration => type_spec_block(Kind, Form, Records)
        }
    }.

%% @private
-spec type_declaration_index(Declarations) -> Index when
    Declarations :: [type_declaration()], Index :: #{type_id() => type_declaration()}.
type_declaration_index(Declarations) ->
    maps:from_list([{Id, Declaration} || Declaration = #{id := Id} <- Declarations]).

%% @private
-spec exported_function_type_refs(Forms) -> Refs when Forms :: [parsed_form()], Refs :: [type_id()].
exported_function_type_refs(Forms) ->
    exported_function_type_refs(Forms, exported_functions(Forms), []).

%% @private
-spec exported_function_type_refs(Forms, Exports, Acc) -> Refs when
    Forms :: [parsed_form()],
    Exports :: #{function_id() => true},
    Acc :: [type_id()],
    Refs :: [type_id()].
exported_function_type_refs([Form = {attribute, _Anno, spec, {{Name, Arity}, _Spec}} | Forms], Exports, Acc) ->
    case maps:is_key({Name, Arity}, Exports) of
        true ->
            exported_function_type_refs(Forms, Exports, local_type_refs(Form) ++ Acc);
        false ->
            exported_function_type_refs(Forms, Exports, Acc)
    end;
exported_function_type_refs([_Form | Forms], Exports, Acc) ->
    exported_function_type_refs(Forms, Exports, Acc);
exported_function_type_refs([], _Exports, Acc) ->
    lists:usort(Acc).

%% @private
-spec exported_type_refs(Declarations, Exports) -> Refs when
    Declarations :: [type_declaration()],
    Exports :: #{type_id() => true},
    Refs :: [type_id()].
exported_type_refs(Declarations, Exports) ->
    lists:usort([Ref || #{id := Id, refs := Refs} <- Declarations, maps:is_key(Id, Exports), Ref <- Refs]).

%% @private
-spec reachable_type_ids(Seeds, Declarations) -> Visible when
    Seeds :: [type_id()],
    Declarations :: #{type_id() => type_declaration()},
    Visible :: #{type_id() => true}.
reachable_type_ids(Seeds, Declarations) ->
    reachable_type_ids(Seeds, Declarations, #{}).

%% @private
-spec reachable_type_ids(Seeds, Declarations, Visible) -> Visible2 when
    Seeds :: [type_id()],
    Declarations :: #{type_id() => type_declaration()},
    Visible :: #{type_id() => true},
    Visible2 :: #{type_id() => true}.
reachable_type_ids([Id | Seeds], Declarations, Visible) ->
    case maps:is_key(Id, Visible) of
        true ->
            reachable_type_ids(Seeds, Declarations, Visible);
        false ->
            Refs =
                case maps:find(Id, Declarations) of
                    {ok, #{refs := DeclarationRefs}} ->
                        DeclarationRefs;
                    error ->
                        []
                end,
            reachable_type_ids(Refs ++ Seeds, Declarations, maps:put(Id, true, Visible))
    end;
reachable_type_ids([], _Declarations, Visible) ->
    Visible.

%% @private
-spec local_type_refs(Term) -> Refs when Term :: dynamic(), Refs :: [type_id()].
local_type_refs(Term) ->
    lists:usort(local_type_refs(Term, [])).

%% @private
-spec local_type_refs(Term, Acc) -> Refs when Term :: dynamic(), Acc :: [type_id()], Refs :: [type_id()].
local_type_refs({user_type, _Anno, Name, Args}, Acc) ->
    local_type_refs(Args, [{Name, length(Args)} | Acc]);
local_type_refs({remote_type, _Anno, [_Module, _Name, Args]}, Acc) ->
    local_type_refs(Args, Acc);
local_type_refs(Tuple, Acc) when is_tuple(Tuple) ->
    local_type_refs(tuple_to_list(Tuple), Acc);
local_type_refs([Term | Terms], Acc) ->
    local_type_refs(Terms, local_type_refs(Term, Acc));
local_type_refs([], Acc) ->
    Acc;
local_type_refs(_Term, Acc) ->
    Acc.

%% @private
-spec exported_functions(Forms) -> Exports when Forms :: [parsed_form()], Exports :: #{function_id() => true}.
exported_functions(Forms) ->
    exported_functions(Forms, #{}).

%% @private
-spec exported_functions(Forms, Acc) -> Exports when
    Forms :: [parsed_form()], Acc :: #{function_id() => true}, Exports :: #{function_id() => true}.
exported_functions([{attribute, _Anno, export, Exports} | Forms], Acc) ->
    exported_functions(Forms, add_exports(Exports, Acc));
exported_functions([_Form | Forms], Acc) ->
    exported_functions(Forms, Acc);
exported_functions([], Acc) ->
    Acc.

%% @private
-spec exported_types(Forms) -> Exports when Forms :: [parsed_form()], Exports :: #{type_id() => true}.
exported_types(Forms) ->
    exported_types(Forms, #{}).

%% @private
-spec exported_types(Forms, Acc) -> Exports when
    Forms :: [parsed_form()], Acc :: #{type_id() => true}, Exports :: #{type_id() => true}.
exported_types([{attribute, _Anno, export_type, Exports} | Forms], Acc) ->
    exported_types(Forms, add_exports(Exports, Acc));
exported_types([_Form | Forms], Acc) ->
    exported_types(Forms, Acc);
exported_types([], Acc) ->
    Acc.

%% @private
-spec add_exports(Exports, Acc) -> Acc2 when
    Exports :: [{atom(), arity()}],
    Acc :: #{function_id() | type_id() => true},
    Acc2 :: #{function_id() | type_id() => true}.
add_exports([{Name, Arity} | Exports], Acc) ->
    add_exports(Exports, maps:put({Name, Arity}, true, Acc));
add_exports([], Acc) ->
    Acc.

%% @private
-spec function_specs(Forms) -> Specs when Forms :: [parsed_form()], Specs :: #{function_id() => [api_spec()]}.
function_specs(Forms) ->
    function_specs(Forms, #{}).

%% @private
-spec function_specs(Forms, Acc) -> Specs when
    Forms :: [parsed_form()], Acc :: #{function_id() => [api_spec()]}, Specs :: #{function_id() => [api_spec()]}.
function_specs([Form = {attribute, _Anno, spec, {{Name, Arity}, _Spec}} | Forms], Acc) ->
    Id = {Name, Arity},
    Specs = maps:get(Id, Acc, []),
    function_specs(Forms, maps:put(Id, Specs ++ [spec_block(spec, Form)], Acc));
function_specs([_Form | Forms], Acc) ->
    function_specs(Forms, Acc);
function_specs([], Acc) ->
    Acc.

%% @private
-spec spec_block(Kind, Form) -> Block when Kind :: spec_kind(), Form :: parsed_form(), Block :: api_spec().
spec_block(Kind, Form) ->
    #{
        kind => Kind,
        source => pretty_attribute(Form)
    }.

%% @private
-spec type_spec_block(Kind, Form, Records) -> Block when
    Kind :: spec_kind(), Form :: parsed_form(), Records :: record_index(), Block :: api_spec().
type_spec_block(Kind, Form, Records) ->
    #{
        kind => Kind,
        source => pretty_type_attribute(Form, Records)
    }.

%% @private
-spec add_pending_doc(Doc, PendingDocs) -> PendingDocs2 when
    Doc :: dynamic(), PendingDocs :: [binary()], PendingDocs2 :: [binary()].
add_pending_doc(Doc, PendingDocs) ->
    case doc_binary(Doc) of
        <<>> ->
            PendingDocs;
        DocBin ->
            [DocBin | PendingDocs]
    end.

%% @private
-spec pending_doc(PendingDocs) -> Doc when PendingDocs :: [binary()], Doc :: binary().
pending_doc(PendingDocs) ->
    join_docs(lists:reverse(PendingDocs)).

%% @private
-spec pretty_attribute(Form) -> Source when Form :: parsed_form(), Source :: binary().
pretty_attribute(Form) ->
    trim_trailing_newlines(unicode_binary(erl_pp:attribute(Form, pretty_attribute_options()))).

%% @private
-spec pretty_attribute_options() -> Options when Options :: [{encoding, unicode} | {linewidth, pos_integer()}].
pretty_attribute_options() ->
    [{encoding, unicode}, {linewidth, 100}].

%% @private
-spec pretty_type_attribute(Form, Records) -> Source when
    Form :: parsed_form(), Records :: record_index(), Source :: binary().
pretty_type_attribute(Form = {attribute, _Anno, _Kind, {_Name, Type, _Args}}, Records) ->
    Source = pretty_attribute(Form),
    case record_type_name(Type) of
        {ok, RecordName} ->
            case maps:find(RecordName, Records) of
                {ok, Fields} when Fields =/= [] ->
                    expand_record_type_source(Source, RecordName, Fields);
                _Other ->
                    Source
            end;
        not_found ->
            Source
    end.

%% @private
-spec record_type_name(Type) -> {ok, Name} | not_found when Type :: parsed_form(), Name :: atom().
record_type_name({type, _Anno, record, [{atom, _AtomAnno, Name}]}) ->
    {ok, Name};
record_type_name(_Type) ->
    not_found.

%% @private
-spec expand_record_type_source(Source, RecordName, Fields) -> Expanded when
    Source :: binary(), RecordName :: atom(), Fields :: [record_field()], Expanded :: binary().
expand_record_type_source(Source, RecordName, Fields) ->
    ShortRecord = <<"#", (atom_to_binary(RecordName))/bytes, "{}">>,
    ExpandedRecord = expanded_record_type_source(RecordName, Fields),
    case binary:replace(Source, <<" :: ", ShortRecord/bytes>>, <<" ::\n          ", ExpandedRecord/bytes>>) of
        Source ->
            binary:replace(Source, ShortRecord, ExpandedRecord);
        Expanded ->
            Expanded
    end.

%% @private
-spec expanded_record_type_source(RecordName, Fields) -> Source when
    RecordName :: atom(), Fields :: [record_field()], Source :: binary().
expanded_record_type_source(RecordName, Fields) ->
    RecordOpen = <<"#", (atom_to_binary(RecordName))/bytes, "{">>,
    FieldIndent = binary:copy(<<" ">>, 10 + byte_size(RecordOpen)),
    iolist_to_binary([
        RecordOpen,
        lists:join([",\n", FieldIndent], [record_type_field_source(Field) || Field <- Fields]),
        "}"
    ]).

%% @private
-spec record_type_field_source(Field) -> Source when Field :: record_field(), Source :: iodata().
record_type_field_source(#{name := Name, type := Type}) ->
    [atom_to_binary(Name), " :: ", type_ast_source(Type)];
record_type_field_source(#{name := Name}) ->
    [atom_to_binary(Name)].

%% @private
-spec type_ast_source(Type) -> Source when Type :: parsed_form(), Source :: binary().
type_ast_source(Type) ->
    Attribute = {attribute, erl_anno:new(1), type, {field_type, Type, []}},
    Source =
        trim_trailing_newlines(
            unicode_binary(erlang:apply(erl_pp, attribute, [Attribute, pretty_attribute_options()]))
        ),
    Prefix = <<"-type field_type() :: ">>,
    PrefixSize = byte_size(Prefix),
    case Source of
        <<Prefix:PrefixSize/binary, Rest/binary>> ->
            strip_trailing_period(Rest);
        _Other ->
            Source
    end.

%% @private
-spec strip_trailing_period(Source) -> Trimmed when Source :: binary(), Trimmed :: binary().
strip_trailing_period(Source) ->
    case binary:last(Source) of
        $. ->
            binary:part(Source, 0, byte_size(Source) - 1);
        _Other ->
            Source
    end.

%% @private
-spec trim_trailing_newlines(Binary) -> Trimmed when Binary :: binary(), Trimmed :: binary().
trim_trailing_newlines(<<>>) ->
    <<>>;
trim_trailing_newlines(Binary) ->
    case binary:last(Binary) of
        $\n ->
            trim_trailing_newlines(binary:part(Binary, 0, byte_size(Binary) - 1));
        _Other ->
            Binary
    end.

%% @private
-spec trim_whitespace(Binary) -> Trimmed when Binary :: binary(), Trimmed :: binary().
trim_whitespace(Binary) ->
    trim_trailing_whitespace(trim_leading_whitespace(Binary)).

%% @private
-spec trim_leading_whitespace(Binary) -> Trimmed when Binary :: binary(), Trimmed :: binary().
trim_leading_whitespace(<<Char, Rest/binary>>) when
    Char =:= $\s orelse Char =:= $\n orelse Char =:= $\r orelse Char =:= $\t
->
    trim_leading_whitespace(Rest);
trim_leading_whitespace(Binary) ->
    Binary.

%% @private
-spec trim_trailing_whitespace(Binary) -> Trimmed when Binary :: binary(), Trimmed :: binary().
trim_trailing_whitespace(<<>>) ->
    <<>>;
trim_trailing_whitespace(Binary) ->
    Size = byte_size(Binary) - 1,
    case binary:at(Binary, Size) of
        Char when Char =:= $\s orelse Char =:= $\n orelse Char =:= $\r orelse Char =:= $\t ->
            trim_trailing_whitespace(binary:part(Binary, 0, Size));
        _Other ->
            Binary
    end.

%% @private
-spec doc_binaries(Forms) -> [binary()] when Forms :: [parsed_form()].
doc_binaries([{attribute, _Anno, moduledoc, Doc} | Forms]) ->
    case doc_binary(Doc) of
        <<>> ->
            doc_binaries(Forms);
        DocBin ->
            [DocBin | doc_binaries(Forms)]
    end;
doc_binaries([_Form | Forms]) ->
    doc_binaries(Forms);
doc_binaries([]) ->
    [].

%% @private
-spec doc_binary(Doc) -> binary() when Doc :: dynamic().
doc_binary(Doc) when is_binary(Doc) ->
    Doc;
doc_binary(Doc) when is_list(Doc) ->
    unicode_binary(Doc);
doc_binary(_Doc) ->
    <<>>.

%% @private
-spec join_docs(Docs) -> binary() when Docs :: [binary()].
join_docs([]) ->
    <<>>;
join_docs([Doc]) ->
    Doc;
join_docs([Doc | Docs]) ->
    <<Doc/bytes, "\n\n", (join_docs(Docs))/bytes>>.

%% @private
-spec navigation_html(CurrentPage, Pages) -> Html when
    CurrentPage :: rendered_page(), Pages :: [rendered_page()], Html :: binary().
navigation_html(CurrentPage, Pages) ->
    CurrentId = markdown_util_encode:encode(sidebar_current_id(CurrentPage, Pages), true),
    CurrentRef = markdown_util_encode:encode(output_ref(maps:get(output, CurrentPage)), true),
    <<
        "<nav id=\"sidebar\" class=\"sidebar\" aria-label=\"Documentation\" data-current-id=\"",
        CurrentId/bytes,
        "\" data-current-ref=\"",
        CurrentRef/bytes,
        "\">\n",
        "<div class=\"sidebar-header\">\n",
        "<div class=\"sidebar-projectInfo\">\n",
        "<div>\n",
        "<a href=\"index.html\" class=\"sidebar-projectName\" translate=\"no\">markdown</a>\n",
        "<div class=\"sidebar-projectVersion\" translate=\"no\">v1.0.0</div>\n",
        "</div>\n",
        "</div>\n",
        "<ul id=\"sidebar-list-nav\" class=\"sidebar-list-nav\" role=\"tablist\" data-extras=\"\"></ul>\n",
        "</div>\n",
        "<div id=\"sidebar-list-content\" class=\"sidebar-scroll\"></div>\n",
        "</nav>\n"
    >>.

%% @private
-spec sidebar_current_id(CurrentPage, Pages) -> Id when
    CurrentPage :: rendered_page(), Pages :: [rendered_page()], Id :: binary().
sidebar_current_id(#{kind := index, source := Source, output := Output}, Pages) ->
    case
        [
            ExtraOutput
         || #{kind := extra, source := ExtraSource, output := ExtraOutput} <- Pages,
            ExtraSource =:= Source
        ]
    of
        [ExtraOutput | _Rest] ->
            output_id(ExtraOutput);
        [] ->
            output_id(Output)
    end;
sidebar_current_id(#{output := Output}, _Pages) ->
    output_id(Output).

%% @private
-spec kind_pages(Kind, Pages) -> NavPages when
    Kind :: page_kind(), Pages :: [rendered_page()], NavPages :: [rendered_page()].
kind_pages(Kind, Pages) ->
    [Page || Page = #{kind := PageKind} <- Pages, PageKind =:= Kind].

%% @private
-spec source_link(Page, ProjectRoot, Config) -> SourceUrl when
    Page :: rendered_page(),
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    SourceUrl :: binary() | undefined.
source_link(#{kind := search}, _ProjectRoot, _Config) ->
    undefined;
source_link(#{kind := not_found}, _ProjectRoot, _Config) ->
    undefined;
source_link(#{kind := api_reference}, _ProjectRoot, #{source_url := SourceUrl}) when is_binary(SourceUrl) ->
    trim_trailing_slashes(SourceUrl);
source_link(_Page, _ProjectRoot, #{source_url := undefined}) ->
    undefined;
source_link(Page = #{source := Source}, ProjectRoot, Config) ->
    source_file_link(Source, ProjectRoot, Config, page_source_line(Page)).

%% @private
-spec page_source_line(Page) -> SourceLine when
    Page :: rendered_page(), SourceLine :: pos_integer() | undefined.
page_source_line(#{kind := module, model := #{source_line := SourceLine}}) ->
    SourceLine;
page_source_line(_Page) ->
    undefined.

%% @private
-spec source_file_link(Source, ProjectRoot, Config) -> SourceUrl when
    Source :: file:filename_all(),
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    SourceUrl :: binary() | undefined.
source_file_link(Source, ProjectRoot, Config) ->
    source_file_link(Source, ProjectRoot, Config, undefined).

%% @private
-spec source_file_link(Source, ProjectRoot, Config, SourceLine) -> SourceUrl when
    Source :: file:filename_all(),
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    SourceLine :: pos_integer() | undefined,
    SourceUrl :: binary() | undefined.
source_file_link(_Source, _ProjectRoot, #{source_url := undefined}, _SourceLine) ->
    undefined;
source_file_link(Source, ProjectRoot, #{source_url := SourceUrl}, SourceLine) when is_binary(SourceUrl) ->
    BaseUrl = trim_trailing_slashes(SourceUrl),
    RelativeSource = path_binary(relative_source(ProjectRoot, Source)),
    source_line_link(<<BaseUrl/bytes, "/blob/v1.0.0/", RelativeSource/bytes>>, SourceLine).

%% @private
-spec source_action_link(LinkContext, SourceLine) -> SourceUrl when
    LinkContext :: spec_link_context(),
    SourceLine :: pos_integer() | undefined,
    SourceUrl :: binary() | undefined.
source_action_link(#{source_url := SourceUrl}, SourceLine) ->
    source_line_link(SourceUrl, SourceLine).

%% @private
-spec source_line_link(SourceUrl, SourceLine) -> SourceUrl2 when
    SourceUrl :: binary() | undefined,
    SourceLine :: pos_integer() | undefined,
    SourceUrl2 :: binary() | undefined.
source_line_link(undefined, _SourceLine) ->
    undefined;
source_line_link(SourceUrl, undefined) ->
    SourceUrl;
source_line_link(SourceUrl, SourceLine) ->
    <<SourceUrl/bytes, "#L", (integer_to_binary(SourceLine))/bytes>>.

%% @private
-spec source_link_html(SourceUrl) -> Html when SourceUrl :: binary() | undefined, Html :: binary().
source_link_html(undefined) ->
    <<>>;
source_link_html(SourceUrl) ->
    EscapedUrl = markdown_util_encode:encode(SourceUrl, true),
    <<
        "<a href=\"",
        EscapedUrl/bytes,
        "\" title=\"View Source\" class=\"icon-action\" rel=\"help\" aria-label=\"View Source\">",
        "<i class=\"ri-code-s-slash-line\" aria-hidden=\"true\"></i><span class=\"sr-only\">View Source</span></a>\n"
    >>.

%% @private
-spec footer_html(Page) -> Html when Page :: rendered_page(), Html :: binary().
footer_html(Page) ->
    Package = <<"markdown">>,
    Version = <<"1.0.0">>,
    CurrentFile = footer_current_file_html(Page, Package, Version),
    Epub = footer_epub_html(Page),
    <<
        "<footer class=\"footer\">\n",
        "<p>\n",
        "<span class=\"line\">\n",
        "<a href=\"https://hex.pm/packages/",
        Package/bytes,
        "/",
        Version/bytes,
        "\" class=\"footer-hex-package\">Hex Package</a>\n",
        "<a href=\"https://preview.hex.pm/preview/",
        Package/bytes,
        "/",
        Version/bytes,
        "\">Hex Preview</a>\n",
        CurrentFile/bytes,
        "</span>\n",
        "<span class=\"line\">\n",
        "<button class=\"a-main footer-button display-quick-switch\" title=\"Search HexDocs packages\">",
        "Search HexDocs</button>\n",
        Epub/bytes,
        "</span>\n",
        "</p>\n",
        "<p class=\"built-using\">Built using <span translate=\"no\">markdown_doc</span> for the ",
        "<a href=\"https://erlang.org\" title=\"Erlang\" target=\"_blank\" translate=\"no\">",
        "Erlang programming language</a></p>\n",
        "</footer>\n"
    >>.

%% @private
-spec footer_current_file_html(Page, Package, Version) -> Html when
    Page :: rendered_page(), Package :: binary(), Version :: binary(), Html :: binary().
footer_current_file_html(#{source_path := SourcePath}, Package, Version) when is_binary(SourcePath) ->
    EscapedSourcePath = markdown_util_encode:encode(SourcePath, true),
    <<
        "(<a href=\"https://preview.hex.pm/preview/",
        Package/bytes,
        "/",
        Version/bytes,
        "/show/",
        EscapedSourcePath/bytes,
        "\">current file</a>)\n"
    >>;
footer_current_file_html(_Page, _Package, _Version) ->
    <<>>.

%% @private
-spec footer_epub_html(Page) -> Html when Page :: rendered_page(), Html :: binary().
footer_epub_html(#{output := Output}) ->
    EpubPath = filename:join(filename:dirname(path_string(Output)), "markdown.epub"),
    case filelib:is_file(EpubPath) of
        true ->
            <<"<a href=\"markdown.epub\" title=\"ePub version\">Download ePub version</a>\n">>;
        false ->
            <<>>
    end.

%% @private
-spec trim_trailing_slashes(SourceUrl) -> Trimmed when SourceUrl :: binary(), Trimmed :: binary().
trim_trailing_slashes(<<>>) ->
    <<>>;
trim_trailing_slashes(SourceUrl) ->
    case binary:last(SourceUrl) of
        $/ ->
            trim_trailing_slashes(binary:part(SourceUrl, 0, byte_size(SourceUrl) - 1));
        _Other ->
            SourceUrl
    end.

%% @private
-spec relative_source(ProjectRoot, Source) -> RelativeSource when
    ProjectRoot :: file:filename_all(), Source :: file:filename_all(), RelativeSource :: string().
relative_source(ProjectRoot, Source) ->
    Root = ensure_trailing_separator(normalize_path(filename:absname(path_string(ProjectRoot)))),
    SourcePath = normalize_path(filename:absname(path_string(Source))),
    case lists:prefix(Root, SourcePath) of
        true ->
            lists:nthtail(length(Root), SourcePath);
        false ->
            filename:basename(SourcePath)
    end.

%% @private
-spec ensure_trailing_separator(Path) -> PathWithSeparator when Path :: string(), PathWithSeparator :: string().
ensure_trailing_separator([]) ->
    filename:join(["", ""]);
ensure_trailing_separator(Path) ->
    case lists:last(Path) of
        $/ ->
            Path;
        _Other ->
            Path ++ "/"
    end.

%% @private
-spec html_page(Page, Navigation, SourceLink, Footer, AssetPaths) -> Html when
    Page :: rendered_page(),
    Navigation :: binary(),
    SourceLink :: binary(),
    Footer :: binary(),
    AssetPaths :: asset_paths(),
    Html :: binary().
html_page(#{kind := Kind, title := Title, body := Body}, Navigation, SourceLink, Footer, AssetPaths) ->
    EscapedTitle = markdown_util_encode:encode(Title, true),
    PageClass = page_class(Kind),
    PageType = page_type(Kind),
    TopContent = top_content_html(Kind, Body, SourceLink),
    SearchDataScript = search_data_script_html(Kind, AssetPaths),
    ExtraMeta = page_extra_meta(Kind),
    <<
        "<!doctype html>\n",
        "<html lang=\"en\">\n",
        "<head>\n",
        "<meta charset=\"utf-8\">\n",
        "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n",
        "<meta name=\"project\" content=\"markdown v1.0.0\">\n",
        ExtraMeta/bytes,
        "<title>",
        EscapedTitle/bytes,
        " - markdown v1.0.0",
        "</title>\n",
        (asset_links_html(AssetPaths))/bytes,
        "</head>\n",
        "<body>\n",
        (runtime_script_html())/bytes,
        "<div class=\"body-wrapper\">\n",
        "<button id=\"sidebar-menu\" class=\"sidebar-button sidebar-toggle\" aria-label=\"toggle sidebar\" ",
        "aria-controls=\"sidebar\" aria-expanded=\"false\"><i class=\"ri-menu-line ri-lg\" ",
        "title=\"Collapse/expand sidebar\"></i><span class=\"sr-only\">Toggle sidebar</span></button>\n",
        Navigation/bytes,
        "<output role=\"status\" id=\"toast\"></output>\n",
        "<main class=\"content ",
        PageClass/bytes,
        "\" id=\"main\" data-type=\"",
        PageType/bytes,
        "\">\n",
        "<div id=\"content\" class=\"content-inner\">\n",
        (top_search_html())/bytes,
        TopContent/bytes,
        SearchDataScript/bytes,
        Footer/bytes,
        "</div>\n",
        "</main>\n",
        "</div>\n",
        "</body>\n",
        "</html>\n"
    >>.

%% @private
-spec asset_links_html(AssetPaths) -> Html when AssetPaths :: asset_paths(), Html :: binary().
asset_links_html(#{
    stylesheet := Stylesheet,
    sidebar_data := SidebarData,
    html_runtime := HtmlRuntime
}) ->
    <<
        "<link rel=\"stylesheet\" href=\"",
        Stylesheet/bytes,
        "\">\n",
        "<script defer src=\"",
        SidebarData/bytes,
        "\"></script>\n",
        "<script defer src=\"docs_config.js\"></script>\n",
        "<script defer src=\"",
        HtmlRuntime/bytes,
        "\"></script>\n"
    >>.

%% @private
-spec search_data_script_html(Kind, AssetPaths) -> Html when
    Kind :: page_kind(), AssetPaths :: asset_paths(), Html :: binary().
search_data_script_html(search, #{search_data := SearchData}) ->
    <<"<script src=\"", SearchData/bytes, "\"></script>\n">>;
search_data_script_html(_Kind, _AssetPaths) ->
    <<>>.

%% @private
-spec runtime_script_html() -> Html when Html :: binary().
runtime_script_html() ->
    <<
        "<script>\n",
        "(function(){\n",
        "var settingsKey=\"ex_doc:settings\";var dark=\"dark\";var light=\"light\";",
        "var sidebarState=\"sidebar_state\";var closed=\"closed\";var sidebarOpen=\"sidebar-open\";",
        "var sidebarWidth=\"sidebar_width\";var runtimeReady=\"runtime-ready\";\n",
        "function settings(){try{return JSON.parse(localStorage.getItem(settingsKey)||\"{}\");}",
        "catch(_error){return {};}}\n",
        "function urlTheme(){var theme=new URLSearchParams(window.location.search).get(\"theme\");",
        "return theme===dark||theme===light?theme:null;}\n",
        "function preferredDark(){return window.matchMedia&&",
        "window.matchMedia(\"(prefers-color-scheme: dark)\").matches;}\n",
        "function applyTheme(theme){document.body.classList.toggle(dark,",
        "theme===dark||(theme!==light&&preferredDark()));}\n",
        "function validSidebarWidth(value){var text=String(value||\"\").trim();",
        "if(!/^\\d+(\\.\\d+)?$/.test(text)){return null;}var width=parseFloat(text);",
        "if(!isFinite(width)||width<240||width>640){return null;}return Math.round(width);}\n",
        "function applySidebarWidth(width){document.body.style.setProperty(\"--sidebarWidth\",width+\"px\");}\n",
        "function storedSidebarWidth(){try{return validSidebarWidth(sessionStorage.getItem(sidebarWidth));}",
        "catch(_error){return null;}}\n",
        "function storeSidebarWidth(width){var valid=validSidebarWidth(width);if(valid===null){return;}",
        "try{sessionStorage.setItem(sidebarWidth,String(valid));}catch(_error){}applySidebarWidth(valid);}\n",
        "function applyStoredSidebarWidth(){var width=storedSidebarWidth();",
        "if(width!==null){applySidebarWidth(width);}}\n",
        "function wideScreen(){return !(window.matchMedia&&",
        "window.matchMedia(\"screen and (max-width: 800px)\").matches);}\n",
        "function sidebarClosed(){try{return sessionStorage.getItem(sidebarState)===closed;}",
        "catch(_error){return false;}}\n",
        "function setSidebarClosed(closedState){try{if(closedState){sessionStorage.setItem(sidebarState,closed);}",
        "else{sessionStorage.removeItem(sidebarState);}}catch(_error){}}\n",
        "function applySidebar(){var open=!sidebarClosed()&&wideScreen();",
        "document.body.classList.toggle(sidebarOpen,open);",
        "var button=document.getElementById(\"sidebar-menu\");",
        "if(button){button.setAttribute(\"aria-expanded\",open?\"true\":\"false\");}}\n",
        "function storeTheme(theme){var value=settings();value.theme=theme;",
        "try{localStorage.setItem(settingsKey,JSON.stringify(value));}catch(_error){}}\n",
        "applyStoredSidebarWidth();applyTheme(urlTheme()||settings().theme);applySidebar();",
        "document.documentElement.classList.toggle(\"apple-os\",",
        "/(Macintosh|iPhone|iPad|iPod)/.test(window.navigator.userAgent));",
        "document.body.classList.add(runtimeReady);\n",
        "function init(){applyStoredSidebarWidth();applySidebar();initSidebarResize();",
        "var sidebarButton=document.getElementById(\"sidebar-menu\");",
        "if(sidebarButton){sidebarButton.addEventListener(\"click\",function(){",
        "var open=!document.body.classList.contains(sidebarOpen);",
        "document.body.classList.toggle(sidebarOpen,open);",
        "sidebarButton.setAttribute(\"aria-expanded\",open?\"true\":\"false\");",
        "setSidebarClosed(!open);});}}\n",
        "function initSidebarResize(){if(!window.ResizeObserver){return;}",
        "var sidebar=document.getElementById(\"sidebar\");if(!sidebar){return;}",
        "var observer=new ResizeObserver(function(entries){var entry=entries[0];",
        "if(entry&&wideScreen()){storeSidebarWidth(entry.contentRect.width);}});",
        "sidebar.addEventListener(\"mousedown\",function(){if(wideScreen()){observer.observe(sidebar);}});",
        "window.addEventListener(\"mouseup\",function(){observer.unobserve(sidebar);});}\n",
        "if(document.readyState===\"loading\"){document.addEventListener(\"DOMContentLoaded\",init);}",
        "else{init();}\n",
        "})();\n",
        "</script>\n"
    >>.

%% @private
-spec page_class(Kind) -> Class when Kind :: page_kind(), Class :: binary().
page_class(module) ->
    <<"page-module">>;
page_class(search) ->
    <<"page-search">>;
page_class(_Kind) ->
    <<"page-extra">>.

%% @private
-spec page_type(Kind) -> Type when Kind :: page_kind(), Type :: binary().
page_type(module) ->
    <<"modules">>;
page_type(search) ->
    <<"search">>;
page_type(_Kind) ->
    <<"extras">>.

%% @private
-spec page_extra_meta(Kind) -> Html when Kind :: page_kind(), Html :: binary().
page_extra_meta(not_found) ->
    <<"<meta name=\"robots\" content=\"noindex\">\n">>;
page_extra_meta(_Kind) ->
    <<>>.

%% @private
-spec top_content_html(Kind, Body, SourceLink) -> Html when
    Kind :: page_kind(), Body :: binary(), SourceLink :: binary(), Html :: binary().
top_content_html(search, Body, _SourceLink) ->
    Body;
top_content_html(_Kind, Body, SourceLink) ->
    case binary:match(Body, <<"</h1>">>) of
        {CloseAt, CloseSize} ->
            HeadingEnd = CloseAt + CloseSize,
            Heading = binary:part(Body, 0, HeadingEnd),
            Rest = binary:part(Body, HeadingEnd, byte_size(Body) - HeadingEnd),
            <<
                "<div id=\"top-content\">\n",
                "<div class=\"heading-with-actions top-heading\">\n",
                Heading/bytes,
                SourceLink/bytes,
                "</div>\n",
                Rest/bytes,
                "</div>\n"
            >>;
        nomatch ->
            <<
                "<div id=\"top-content\">\n",
                "<div class=\"heading-with-actions top-heading\">",
                SourceLink/bytes,
                "</div>\n",
                Body/bytes,
                "</div>\n"
            >>
    end.

%% @private
-spec top_search_html() -> binary().
top_search_html() ->
    <<
        "<div class=\"top-search\">\n",
        "<div class=\"search-settings\">\n",
        "<form class=\"search-bar\" action=\"search.html\">\n",
        "<label class=\"search-label\">\n",
        "<span class=\"sr-only\">Search documentation of markdown</span>\n",
        "<div class=\"search-input-wrapper\">\n",
        "<input name=\"q\" type=\"text\" class=\"search-input\" placeholder=\"Press / to search\" ",
        "autocomplete=\"off\" autocorrect=\"off\" autocapitalize=\"off\" spellcheck=\"false\">\n",
        "<button type=\"button\" tabindex=\"-1\" class=\"search-close-button\" aria-hidden=\"true\">",
        "<i class=\"ri-close-line ri-lg\" title=\"Cancel search\"></i></button>\n",
        "</div>\n",
        "</label>\n",
        "</form>\n",
        "<div class=\"autocomplete\"></div>\n",
        "<div class=\"engine-selector\" data-multiple=\"false\">\n",
        "<button type=\"button\" class=\"engine-button\" aria-label=\"Select search engine\" ",
        "aria-haspopup=\"true\" aria-expanded=\"false\"><i class=\"ri-search-2-line\" aria-hidden=\"true\"></i>",
        "<span class=\"engine-name\">Default</span><i class=\"ri-arrow-down-s-line\" aria-hidden=\"true\"></i>",
        "</button>\n",
        "<div class=\"engine-dropdown\" hidden role=\"menu\">\n",
        "<button type=\"button\" class=\"engine-option\" data-engine-url=\"search.html?q=\" ",
        "role=\"menuitemradio\" aria-checked=\"true\"><span class=\"name\">Default</span>",
        "<span class=\"help\">In-browser search</span></button>\n",
        "</div>\n",
        "</div>\n",
        "<button class=\"icon-settings display-settings\" type=\"button\" aria-label=\"Settings\">",
        "<i class=\"ri-settings-3-line\" aria-hidden=\"true\"></i><span class=\"sr-only\">Settings</span></button>\n",
        "</div>\n",
        "</div>\n"
    >>.

%% @private
-spec stylesheet_css(FontAssets) -> Css when FontAssets :: font_asset_names(), Css :: binary().
stylesheet_css(FontAssets) ->
    LatoLatin400 = font_asset_name(FontAssets, lato_latin_400_normal),
    LatoLatinExt400 = font_asset_name(FontAssets, lato_latin_ext_400_normal),
    LatoLatin700 = font_asset_name(FontAssets, lato_latin_700_normal),
    LatoLatinExt700 = font_asset_name(FontAssets, lato_latin_ext_700_normal),
    RemixIcon = font_asset_name(FontAssets, remixicon),
    <<
        "@font-face{font-family:Lato;font-style:normal;font-display:swap;font-weight:400;src:url(./",
        LatoLatinExt400/bytes,
        ") format(\"woff2\");unicode-range:U+0100-024F,U+0259,U+1E00-1EFF,U+2020,U+20A0-20AB,",
        "U+20AD-20CF,U+2113,U+2C60-2C7F,U+A720-A7FF}",
        "@font-face{font-family:Lato;font-style:normal;font-display:swap;font-weight:400;src:url(./",
        LatoLatin400/bytes,
        ") format(\"woff2\");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,",
        "U+02DA,U+02DC,U+2000-206F,U+2074,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD}",
        "@font-face{font-family:Lato;font-style:normal;font-display:swap;font-weight:700;src:url(./",
        LatoLatinExt700/bytes,
        ") format(\"woff2\");unicode-range:U+0100-024F,U+0259,U+1E00-1EFF,U+2020,U+20A0-20AB,",
        "U+20AD-20CF,U+2113,U+2C60-2C7F,U+A720-A7FF}",
        "@font-face{font-family:Lato;font-style:normal;font-display:swap;font-weight:700;src:url(./",
        LatoLatin700/bytes,
        ") format(\"woff2\");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,",
        "U+02DA,U+02DC,U+2000-206F,U+2074,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD}",
        "@font-face{font-family:remixicon;src:url(./",
        RemixIcon/bytes,
        ") format(\"woff2\");font-display:swap}",
        "[class^=ri-],[class*=\" ri-\"],.remix-icon{font-family:remixicon;font-style:normal;",
        "-webkit-font-smoothing:antialiased;-moz-osx-font-smoothing:grayscale}",
        ":root{--sidebarWidth:16rem;--sidebarMinWidth:15rem;--sidebarMaxWidth:50vw;",
        "--sansFontFamily:\"Lato\",system-ui,\"Segoe UI\",Roboto,Helvetica,Arial,sans-serif;",
        "--monoFontFamily:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;",
        "--icon-link-m:\"\\eeaf\";--icon-code-s-slash-line:\"\\ebad\";--icon-menu-line:\"\\ef3e\";",
        "--icon-settings-3-line:\"\\f0e6\";--icon-close-line:\"\\eb99\";--icon-search-2-line:\"\\f0cd\";",
        "--icon-arrow-down-s:\"\\ea4e\";",
        "--bg:#fff;--sidebar:#eef3f8;--text:#1f2933;--muted:#687789;",
        "--border:#d7e0ea;--link:#0969da;--code:#f6f8fa;--accent:#d32f2f;--heading:#111827;",
        "--sidebar-text:#1f2933;--sidebar-muted:#5a6b7d;--sidebar-version:#243447;--local-link:#475569;",
        "--top-search-bg:rgba(255,255,255,.95);--input-bg:#fff;--input-placeholder:#9aa7b4;",
        "--icon:#64748b;--inline-code-bg:#f3f6fa;--inline-code-border:#dfe7ef;--pre-border:#dfe7ef;",
        "--code-text:#223047;--detail-border:#edf2f7;--token-comment:#6a737d;--token-keyword:#d73a49;",
        "--token-module:#6f42c1;--token-function:#005cc5;--token-name:#24292e;--token-atom:#032f62;",
        "--token-string:#22863a;--token-number:#005cc5;--main:var(--accent);--codeBackground:var(--code);",
        "--modalBackground:var(--bg);--quickSwitchInput:var(--text);--quickSwitchContour:var(--border);",
        "--codeBorder:var(--pre-border);--success:#2e7d32;--borderRadius-sm:3px;--text-sm:.875rem;",
        "--progressBarColor:var(--accent);--transition-all:all .15s cubic-bezier(.4,0,.2,1);}\n",
        "body.dark{--bg:#111827;--sidebar:#0f172a;--text:#e5e7eb;--muted:#9ca3af;",
        "--border:#334155;--link:#7dd3fc;--code:#0b1120;--accent:#f87171;--heading:#f8fafc;",
        "--sidebar-text:#dbeafe;--sidebar-muted:#94a3b8;--sidebar-version:#cbd5e1;--local-link:#cbd5e1;",
        "--top-search-bg:rgba(17,24,39,.94);--input-bg:#111827;--input-placeholder:#64748b;",
        "--icon:#cbd5e1;--inline-code-bg:#1f2937;--inline-code-border:#475569;--pre-border:#334155;",
        "--code-text:#e2e8f0;--detail-border:#334155;--token-comment:#94a3b8;--token-keyword:#fca5a5;",
        "--token-module:#c4b5fd;--token-function:#93c5fd;--token-name:#e5e7eb;--token-atom:#bfdbfe;",
        "--token-string:#86efac;--token-number:#93c5fd;--main:var(--accent);--codeBackground:var(--code);",
        "--modalBackground:var(--code);--quickSwitchInput:var(--text);--quickSwitchContour:var(--border);",
        "--codeBorder:var(--pre-border);--success:#86efac;}\n",
        "*{box-sizing:border-box}html{font-size:16px}body{margin:0;background:var(--bg);color:var(--text);",
        "font-family:var(--sansFontFamily);",
        "line-height:1.55}.body-wrapper{min-height:100vh}.sidebar{position:fixed;inset:0 auto 0 0;",
        "width:var(--sidebarWidth);background:var(--sidebar);border-right:1px solid var(--border);",
        "min-width:var(--sidebarMinWidth);max-width:var(--sidebarMaxWidth);overflow:auto;resize:horizontal;",
        "transition:transform .18s ease,visibility .18s ease}.runtime-ready:not(.sidebar-open) ",
        ".sidebar{transform:translateX(calc(-1 * var(--sidebarWidth)));visibility:hidden}",
        ".swup-progress-bar{height:2px;background-color:var(--progressBarColor);position:fixed;top:0;",
        "left:0;right:0;z-index:400;transform:scaleX(0);transform-origin:left;transition:transform .2s ease}",
        ".swup-progress-bar.visible{transform:scaleX(1)}",
        ".sidebar-header{padding:.65rem .75rem 0}.sidebar-projectName{display:block;",
        "color:var(--heading);text-decoration:none;font-size:1.15rem;font-weight:700;line-height:1.15}",
        ".sidebar-projectVersion{font-size:.8rem;color:var(--sidebar-version)}.sidebar-list-nav{display:flex;gap:1rem;",
        "margin:1.1rem 0 0;padding:0;list-style:none;border-bottom:1px solid var(--border);",
        "text-transform:uppercase;font-size:.75rem;letter-spacing:.04em;color:var(--sidebar-muted)}",
        ".sidebar-list-nav-item{padding:.55rem 0}",
        ".sidebar-list-nav-item.active{color:var(--heading);border-bottom:2px solid var(--accent)}",
        ".sidebar-tab{border:0;background:transparent;color:inherit;font:inherit;text-transform:inherit;",
        "letter-spacing:inherit;padding:0;cursor:pointer}",
        ".sidebar-scroll{padding:.6rem .75rem 2rem}",
        ".sidebar-section{margin-bottom:.9rem}.sidebar-sectionTitle{margin:.35rem 0 .45rem;font-size:.82rem;",
        "font-weight:700;text-transform:none;color:var(--heading)}.sidebar-list{list-style:none;margin:0;padding:0}",
        ".sidebar-listItem{margin:0}.sidebar-link{display:block;padding:.18rem 0 .18rem 1.1rem;",
        "color:var(--sidebar-text);",
        "text-decoration:none;font-size:.88rem;line-height:1.35}.sidebar-link:hover{color:var(--link)}",
        ".sidebar-link.active{color:var(--link);font-weight:600;border-left:2px solid var(--accent);",
        "padding-left:.95rem}.sidebar-sublist{list-style:none;margin:.18rem 0 .45rem .8rem;padding:0}",
        ".sidebar-subitem{margin:0}.sidebar-local-link{display:block;padding:.12rem 0 .12rem 1.1rem;",
        "color:var(--local-link);text-decoration:none;font-size:.82rem;line-height:1.3;",
        "white-space:nowrap;overflow:hidden;",
        "text-overflow:ellipsis}.sidebar-local-link:hover{color:var(--link)}",
        ".sidebar-button{position:fixed;top:.75rem;left:calc(var(--sidebarWidth) - 2.1rem);",
        "z-index:2;border:0;background:transparent;",
        "font-size:1.35rem;color:var(--icon);width:2rem;height:2rem}.runtime-ready:not(.sidebar-open) ",
        ".sidebar-button{left:.75rem}.content{margin-left:var(--sidebarWidth);min-height:100vh}",
        ".runtime-ready:not(.sidebar-open) .content{margin-left:0}",
        ".content-inner{max-width:55rem;margin:0 auto;padding:0 2rem 4rem}.top-search{position:sticky;top:0;",
        "z-index:1;background:var(--top-search-bg);padding:.55rem 0 1.5rem}.search-settings{position:relative;",
        "display:flex;align-items:center;gap:.75rem}.search-bar{flex:1}.search-label{display:block}",
        ".search-input-wrapper{position:relative;width:100%}.search-input{width:100%;height:2.15rem;",
        "border:1px solid var(--border);border-radius:6px;padding:0 2.25rem 0 .85rem;font:inherit;",
        "color:var(--text);background:var(--input-bg)}.search-input::placeholder{color:var(--input-placeholder)}",
        ".search-close-button{position:absolute;right:.35rem;top:.25rem;width:1.65rem;height:1.65rem;border:0;",
        "background:transparent;color:var(--icon)}.autocomplete{display:none;position:absolute;left:0;right:8.5rem;",
        "top:2.55rem;z-index:3;background:var(--bg);border:1px solid var(--border);border-radius:6px;",
        "box-shadow:0 .75rem 1.5rem rgba(15,23,42,.14);overflow:hidden}.autocomplete.open{display:block}",
        ".autocomplete-item{display:flex;justify-content:space-between;gap:1rem;padding:.5rem .7rem;",
        "text-decoration:none;color:var(--text);border-top:1px solid var(--detail-border)}",
        ".autocomplete-item:first-child{border-top:0}.autocomplete-item:hover{background:var(--code)}",
        ".autocomplete-title{font-weight:600}.autocomplete-type{text-transform:uppercase;color:var(--muted);",
        "font-size:.7rem;letter-spacing:.04em}.engine-selector{position:relative}.engine-button{height:2rem;",
        "display:inline-flex;align-items:center;gap:.25rem;border:1px solid var(--border);border-radius:6px;",
        "background:var(--input-bg);color:var(--text);font:inherit;padding:0 .55rem}",
        ".engine-dropdown[hidden]{display:none}",
        ".icon-settings,.icon-action{display:inline-flex;align-items:center;justify-content:center;width:2rem;",
        "height:2rem;border:0;background:transparent;color:var(--icon);text-decoration:none;font:inherit}",
        ".heading-with-actions{display:flex;align-items:flex-start;justify-content:space-between;gap:1rem;",
        "margin-top:1rem}.heading-with-actions h1{margin:0 0 1.35rem;font-size:1.8rem;line-height:1.2}",
        ".heading-with-actions h1 code{font-size:.86em}.app-vsn{font-size:.85rem;color:var(--muted);",
        "font-weight:400}.content h2{margin:2.2rem 0 1rem;font-size:1.45rem;",
        "line-height:1.25}.content h3{margin:1.75rem 0 .75rem;font-size:1.15rem}.content p{margin:0 0 1.05rem}",
        ".content a{color:var(--link)}.content code{font-family:var(--monoFontFamily);",
        "font-size:.88em;background:var(--inline-code-bg);border:1px solid var(--inline-code-border);",
        "border-radius:4px;padding:.08rem .25rem}.content pre{position:relative;margin:1.25rem 0 1.6rem;",
        "padding:1rem;",
        "border:1px solid var(--pre-border);border-radius:4px;",
        "background:var(--code);overflow:auto}.content pre code{display:block;border:0;background:transparent;",
        "padding:0;color:var(--code-text);line-height:1.55}.section-heading{display:flex;",
        "align-items:center;gap:.35rem}",
        ".copy-button{display:flex;opacity:0;position:absolute;top:7px;right:8px;padding:8px;",
        "background-color:transparent;backdrop-filter:blur(8px);border-radius:var(--borderRadius-sm);",
        "border:1px solid var(--codeBorder);cursor:pointer;transition:var(--transition-all);",
        "font-size:var(--text-sm);line-height:24px;color:currentColor}",
        ".copy-button svg{opacity:.5;transition:var(--transition-all);width:20px}",
        ".copy-button svg[aria-live=polite]{display:none}",
        ".content pre:hover .copy-button,.copy-button:focus,.copy-button.clicked,",
        ".copy-button:is(:hover,:focus-visible) svg{opacity:1}",
        ".copy-button.clicked{color:var(--success)}.copy-button.clicked svg{display:none;color:currentColor}",
        ".copy-button.clicked svg[aria-live=polite]{display:block}",
        ".makeup .c{color:var(--token-comment)}.makeup .k,.makeup .na{color:var(--token-keyword)}",
        ".makeup .nc{color:var(--token-module)}.makeup .nf{color:var(--token-function)}",
        ".makeup .n{color:var(--token-name)}.makeup .ss{color:var(--token-atom)}",
        ".makeup .s{color:var(--token-string)}.makeup .o{color:var(--token-keyword)}",
        ".makeup .mi,.makeup .mf{color:var(--token-number)}",
        ".hover-link{order:-1;text-decoration:none;opacity:0;width:0;overflow:hidden;color:var(--link)}",
        ".section-heading:hover .hover-link{opacity:1;width:auto;overflow:visible}",
        ".ri-lg{font-size:1.3333em;line-height:.75em;vertical-align:-.0667em}",
        ".ri-settings-3-line:before{content:var(--icon-settings-3-line)}",
        ".ri-arrow-down-s-line:before{content:var(--icon-arrow-down-s)}",
        ".ri-search-2-line:before{content:var(--icon-search-2-line)}",
        ".ri-menu-line:before{content:var(--icon-menu-line)}",
        ".ri-close-line:before{content:var(--icon-close-line)}",
        ".ri-link-m:before{content:var(--icon-link-m)}",
        ".ri-code-s-slash-line:before{content:var(--icon-code-s-slash-line)}",
        ".detail{border-top:1px solid var(--detail-border);padding:1.15rem 0 1.35rem}.detail-header{display:flex;",
        "align-items:flex-start;gap:.45rem}.detail-link{flex:0 0 auto;margin-top:.16rem;text-decoration:none;",
        "opacity:0;color:var(--link)}.detail:hover .detail-link{opacity:1}.detail .heading-with-actions{",
        "flex:1;margin:0;align-items:center}.detail .signature{margin:0;font-family:var(--monoFontFamily);",
        "font-size:1.08rem;line-height:1.35;font-weight:600}",
        ".docstring{margin:.7rem 0 0 1.45rem}.specs{margin:.2rem 0 1rem}.specs pre{margin:.65rem 0 1rem}",
        ".details-list{margin:2.2rem 0}.details-list>h1.section-heading{margin:0 0 1rem;font-size:1.45rem;",
        "line-height:1.25}.types-list,.functions-list{margin:0}.summary{border-top:1px solid var(--border)}",
        ".summary h3{margin:0;",
        "padding:.8rem 0 .45rem;font-size:1rem}.summary h3 a{text-decoration:none;color:var(--text)}",
        ".summary-row{display:grid;grid-template-columns:minmax(14rem,1fr) 2fr;gap:1rem;padding:.72rem 0;",
        "border-top:1px solid var(--detail-border)}.summary-signature{font-family:var(--monoFontFamily);",
        "font-size:.92rem}.summary-signature a{text-decoration:none}.summary-synopsis p{",
        "margin:0;color:var(--muted);font-size:.92rem}",
        "#search{margin-top:1rem}.loading{display:flex;gap:.35rem;margin:1rem 0}.loading div{width:.45rem;",
        "height:.45rem;border-radius:50%;background:var(--muted)}.search-results{margin:0;padding:0}",
        "#search .result{margin:2em 0}#search .result p{margin:0}#search .result-id{font-size:1.4em;",
        "margin:0}#search .result-id a{text-decoration:none;color:var(--heading)}",
        "#search .result-id a:visited,#search .result-id a:active{color:var(--heading)}",
        "#search .result-id a:hover,#search .result-id a:focus{color:var(--link)}",
        "#search :is(.result-id,.result-elem) em{font-style:normal;color:var(--accent)}",
        "#search .result-id small{font-weight:400}.result-elem{color:var(--muted);font-size:.95rem}",
        ".tooltip{box-shadow:0 0 10px rgba(15,23,42,.12);max-height:300px;max-width:500px;padding:0;",
        "position:absolute;pointer-events:none;margin:0;z-index:99;top:0;left:0;visibility:hidden;",
        "transform:translateY(20px);opacity:0;transition:.2s visibility ease-out,.2s transform ease-out,",
        ".2s opacity ease-out}.tooltip.tooltip-shown{visibility:visible;transform:translateY(0);opacity:1}",
        ".tooltip .tooltip-body{border:1px solid var(--pre-border);border-radius:4px;overflow:auto;",
        "background:var(--bg)}.tooltip .tooltip-body .signature{min-width:320px;width:100%;line-height:1em;",
        "margin:.75em 0;font-size:1.08rem}.tooltip .tooltip-body .detail-header{border-left:0;margin:0;",
        "padding:0}.tooltip .tooltip-body .docstring{background-color:var(--bg);padding:1.2em;margin:0;",
        "width:498px}.tooltip .tooltip-body .docstring-plain{max-width:498px;width:auto}",
        ".tooltip .tooltip-body .version-info{float:right;font-family:var(--monoFontFamily);font-weight:400;",
        "opacity:.3;padding-left:.3em}",
        ".content-inner .footer{margin:4em auto 1em;text-align:center;font-size:.875rem}",
        ".content-inner .footer .line{display:inline-block}",
        ".content-inner .footer .line :is(a,button){padding:0 4px}",
        ".content-inner .footer button{background-color:transparent;border:0;cursor:pointer;color:var(--link);",
        "font:inherit}.content-inner .footer .built-using{color:var(--muted)}",
        ".modal{animation-duration:.15s;animation-name:keyboard-shortcuts-show;animation-iteration-count:1;",
        "animation-timing-function:ease-in-out;display:none;background-color:rgba(0,0,0,.75);",
        "position:fixed;inset:0;z-index:300}.modal.shown{display:block}",
        ".modal .modal-contents{margin:75px auto 0;max-width:500px;background-color:var(--modalBackground);",
        "border-radius:4px;box-shadow:2px 2px 8px rgba(0,0,0,.2);padding:25px 35px 35px}",
        ".modal .modal-header{display:flex;align-items:start}.modal .modal-title{display:inline-block;",
        "flex-grow:1;font-size:1.2rem;font-weight:700;margin-bottom:20px}.modal .modal-close{cursor:pointer;",
        "display:block;font-size:1.5rem;margin:-8px -8px 0 0;padding:8px;opacity:.7;background-color:transparent;",
        "color:var(--heading);border:0}.modal .modal-close:hover{opacity:1}",
        ".modal .modal-title button{border:0;background-color:transparent;color:var(--heading);font-weight:700;",
        "margin-right:30px;padding-left:0;text-align:left}.modal .modal-title button:hover,",
        ".modal .modal-title button.active{color:var(--main);cursor:pointer}",
        "#settings-modal-content{margin-top:10px}#settings-modal-content .hidden{display:none}",
        "#settings-modal-content .switch-button-container{display:flex;align-items:center;",
        "justify-content:space-between;border-top:1px solid var(--border);padding:10px 0}",
        "#settings-modal-content .switch-button-container:first-of-type{border-top-style:none;padding-top:0}",
        "#settings-modal-content .switch-button-container>div>span{font-size:1rem}",
        "#settings-modal-content .switch-button-container>div>p{font-size:.875rem;line-height:1.4;",
        "margin:0;padding-bottom:6px;padding-right:10px;color:var(--muted)}",
        "#settings-modal-content .settings-select{cursor:pointer;position:relative;border:0;",
        "background-color:transparent;color:var(--text)}#settings-modal-content .settings-select option{",
        "color:initial}#settings-modal-content .switch-button{position:relative;display:inline-block;",
        "flex-shrink:0;width:40px;height:20px;user-select:none}",
        "#settings-modal-content .switch-button__checkbox{appearance:none;position:absolute;display:block;",
        "width:20px;height:20px;border-radius:1000px;background-color:#91a4b7;border:3px solid #e5edf5;",
        "cursor:pointer}#settings-modal-content .switch-button__bg{display:block;width:100%;height:100%;",
        "border-radius:1000px;background-color:#e5edf5;cursor:pointer}",
        "#settings-modal-content .switch-button__checkbox:checked{background-color:white;border-color:var(--main);",
        "transform:translateX(100%)}#settings-modal-content .switch-button__checkbox:checked+",
        ".switch-button__bg{background-color:var(--main)}#settings-modal-content ",
        ".switch-button__checkbox:focus{outline:0}#settings-modal-content .switch-button__checkbox:focus+",
        ".switch-button__bg{outline:1px solid var(--main);outline-offset:1px}",
        "#keyboard-shortcuts-content dl.shortcut-row{display:flex;align-items:center;justify-content:space-between;",
        "margin:0;padding:6px 0 8px;border-bottom:1px solid var(--border)}",
        "#keyboard-shortcuts-content dl.shortcut-row:last-of-type{border-bottom-style:none}",
        "#keyboard-shortcuts-content .shortcut-keys,#keyboard-shortcuts-content .shortcut-description{",
        "display:inline-block;margin:0}#keyboard-shortcuts-content kbd>kbd{background-color:var(--border);",
        "color:var(--heading);border-radius:3px;font-family:inherit;font-weight:700;display:inline-block;",
        "line-height:1;padding:4px 7px 6px;min-width:26px;text-align:center;font-size:.875rem}",
        "#quick-switch-modal-body{width:100%;position:relative}#quick-switch-modal-body .ri-search-2-line{",
        "position:absolute;left:0;top:0;padding:4px 10px;color:var(--quickSwitchContour);font-weight:700}",
        "#quick-switch-modal-body #quick-switch-input{width:100%;padding:8px 6px 8px 38px;border:0;",
        "color:var(--quickSwitchInput);background-color:transparent;border-bottom:1px solid var(--quickSwitchContour);",
        "box-sizing:border-box;transition:all .12s ease-out}",
        "#quick-switch-modal-body #quick-switch-results{margin:0}",
        "#quick-switch-modal-body .quick-switch-result{display:block;padding:2px 5px;border-bottom:1px dotted ",
        "var(--quickSwitchContour);transition:all .12s ease-out;text-decoration:none;color:var(--text)}",
        "#quick-switch-modal-body .quick-switch-result:last-child{border-bottom:0}",
        "#quick-switch-modal-body .quick-switch-result:hover{cursor:pointer}",
        "#quick-switch-modal-body .quick-switch-result:is(:hover,.selected){border-left:4px solid var(--main);",
        "background-color:var(--codeBackground)}@keyframes keyboard-shortcuts-show{from{opacity:0}to{opacity:1}}",
        ".sr-only{position:absolute;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip:rect(0,0,0,0);",
        "white-space:nowrap;border:0}@media(max-width:800px){.sidebar{position:static;width:auto;max-height:none;",
        "border-right:0;border-bottom:1px solid var(--border);transform:none!important;visibility:visible!important}",
        ".sidebar-button{display:none}.content{margin-left:0!important}",
        ".content-inner{padding:0 1rem 3rem}.top-search{position:static}.autocomplete{right:0}",
        ".engine-name{display:none}.summary-row{grid-template-columns:1fr;gap:.25rem}}\n"
    >>.

%% @private
-spec binary_value(Key, Terms, Default) -> binary() | undefined when
    Key :: atom(), Terms :: [{atom(), dynamic()}], Default :: binary() | undefined.
binary_value(Key, Terms, Default) ->
    case proplists:get_value(Key, Terms, Default) of
        undefined ->
            undefined;
        Value ->
            path_binary(Value)
    end.

%% @private
-spec path_binary(Value) -> binary() when Value :: dynamic().
path_binary(Value) when is_binary(Value) ->
    Value;
path_binary(Value) when is_list(Value) ->
    unicode_binary(Value);
path_binary(Value) when is_atom(Value) ->
    atom_to_binary(Value);
path_binary(_Value) ->
    <<>>.

%% @private
-spec unicode_binary(Value) -> binary() when Value :: unicode:chardata().
unicode_binary(Value) ->
    case unicode:characters_to_binary(Value) of
        Binary when is_binary(Binary) ->
            Binary;
        {error, Binary, _Rest} ->
            Binary;
        {incomplete, Binary, _Rest} ->
            Binary
    end.

%% @private
-spec path_string(Value) -> string() when Value :: dynamic().
path_string(Value) when is_binary(Value) ->
    binary_to_list(Value);
path_string(Value) when is_list(Value) ->
    Value;
path_string(Value) when is_atom(Value) ->
    atom_to_list(Value).

%% @private
-spec normalize_path(Path) -> Normalized when Path :: file:filename_all(), Normalized :: string().
normalize_path(Path) ->
    Parts = [path_string(Part) || Part <- filename:split(path_string(Path))],
    filename:join(normalize_path_parts(Parts, [])).

%% @private
-spec normalize_path_parts(Parts, Acc) -> NormalizedParts when
    Parts :: [string()], Acc :: [string()], NormalizedParts :: [string()].
normalize_path_parts(["." | Parts], Acc) ->
    normalize_path_parts(Parts, Acc);
normalize_path_parts(["" | Parts], Acc) ->
    normalize_path_parts(Parts, Acc);
normalize_path_parts([".." | Parts], ["/"] = Acc) ->
    normalize_path_parts(Parts, Acc);
normalize_path_parts([".." | Parts], [_Parent | Acc]) ->
    normalize_path_parts(Parts, Acc);
normalize_path_parts([Part | Parts], Acc) ->
    normalize_path_parts(Parts, [Part | Acc]);
normalize_path_parts([], Acc) ->
    lists:reverse(Acc).

%% @private
-spec title_from_path(Path) -> Title when Path :: file:filename_all(), Title :: binary().
title_from_path(Path) ->
    PathString = path_string(Path),
    path_binary(filename:basename(PathString, filename:extension(PathString))).

%% @private
-spec slug_from_path(Path) -> Slug when Path :: file:filename_all(), Slug :: string().
slug_from_path(Path) ->
    PathString = path_string(Path),
    slug(path_string(filename:basename(PathString, filename:extension(PathString)))).

%% @private
-spec slug(Value) -> Slug when Value :: string(), Slug :: string().
slug(Value) ->
    case slug_loop(Value, []) of
        [] ->
            "page";
        Reversed ->
            lists:reverse(trim_dash(Reversed))
    end.

%% @private
-spec slug_loop(Value, Acc) -> Acc when Value :: string(), Acc :: string().
slug_loop([Char | Rest], Acc) when Char >= $A andalso Char =< $Z ->
    slug_loop(Rest, [Char + 32 | Acc]);
slug_loop([Char | Rest], Acc) when
    (Char >= $a andalso Char =< $z) orelse
        (Char >= $0 andalso Char =< $9) orelse
        Char =:= $_
->
    slug_loop(Rest, [Char | Acc]);
slug_loop([_Char | Rest], [$- | _] = Acc) ->
    slug_loop(Rest, Acc);
slug_loop([_Char | Rest], Acc) ->
    slug_loop(Rest, [$- | Acc]);
slug_loop([], Acc) ->
    trim_dash(Acc).

%% @private
-spec trim_dash(Value) -> string() when Value :: string().
trim_dash([$- | Rest]) ->
    trim_dash(Rest);
trim_dash(Value) ->
    Value.
