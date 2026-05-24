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
-type page_kind() :: extra | index | module.
-type page() :: #{
    kind := page_kind(),
    source := file:filename_all(),
    output := file:filename_all(),
    title := binary()
}.
-type rendered_page() :: #{
    kind := page_kind(),
    source := file:filename_all(),
    output := file:filename_all(),
    title := binary(),
    body := binary()
}.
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
    generate(ProjectRoot, OutputDir, #{modules => modules()}).

-doc """
Generate static documentation for this project with explicit options.

The generator reads extras from `apps/markdown/rebar.config` by default and
renders them through `markdown:to_html_with_options/2`. Pass `modules` to add
module documentation pages rendered from `-moduledoc` attributes.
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
            Extras = maps:get(extras, Options, maps:get(extras, Config)),
            Modules = maps:get(modules, Options, []),
            case ensure_output_dir(OutputDir) of
                ok ->
                    generate_pages(Extras, Modules, ProjectRoot, AppDir, SourceDir, OutputDir, RenderOptions, Config);
                {error, Reason} ->
                    {error, {output_dir, OutputDir, Reason}}
            end;
        Error = {error, _Reason} ->
            Error
    end.

-doc """
Return the explicit module list used by self-rendered documentation.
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
    markdown_options:gfm(#{extensions => [markdown_ial, markdown_doc_heading_anchor]}).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec app_dir(ProjectRoot, Options) -> AppDir when
    ProjectRoot :: file:filename_all(), Options :: options(), AppDir :: string().
app_dir(ProjectRoot, Options) ->
    normalize_path(maps:get(app_dir, Options, filename:join([ProjectRoot, "apps", "markdown"]))).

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
            case render_module_pages(Modules, SourceDir, OutputDir, RenderOptions) of
                {ok, ModulePages} ->
                    write_pages(maybe_add_index(Config, OutputDir, ExtraPages ++ ModulePages), ProjectRoot, Config);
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
            render_markdown_page(extra, Source, Output, Title, Markdown, RenderOptions);
        {error, Reason} ->
            {error, {extra, Source, Reason}}
    end.

%% @private
-spec render_module_pages(Modules, SourceDir, OutputDir, RenderOptions) -> result([rendered_page()]) when
    Modules :: [module()],
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_module_pages([], _SourceDir, _OutputDir, _RenderOptions) ->
    {ok, []};
render_module_pages([Module | Rest], SourceDir, OutputDir, RenderOptions) ->
    case render_module_page(Module, SourceDir, OutputDir, RenderOptions) of
        {ok, Page} ->
            case render_module_pages(Rest, SourceDir, OutputDir, RenderOptions) of
                {ok, Pages} ->
                    {ok, [Page | Pages]};
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec render_module_page(Module, SourceDir, OutputDir, RenderOptions) -> result(rendered_page()) when
    Module :: module(),
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_module_page(Module, SourceDir, OutputDir, RenderOptions) ->
    case source_file(SourceDir, Module) of
        {ok, Source} ->
            case module_doc(Source, SourceDir) of
                {ok, Doc} ->
                    ModuleName = atom_to_binary(Module),
                    Markdown = <<"# `", ModuleName/bytes, "`\n\n", Doc/bytes, "\n">>,
                    Output = filename:join(OutputDir, atom_to_list(Module) ++ ".html"),
                    render_markdown_page(module, Source, Output, ModuleName, Markdown, RenderOptions);
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec render_markdown_page(Kind, Source, Output, Title, Markdown, RenderOptions) -> result(rendered_page()) when
    Kind :: page_kind(),
    Source :: file:filename_all(),
    Output :: file:filename_all(),
    Title :: binary(),
    Markdown :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_markdown_page(Kind, Source, Output, Title, Markdown, RenderOptions) ->
    {ok, Body} = markdown:to_html_with_options(Markdown, RenderOptions),
    {ok, #{kind => Kind, source => Source, output => Output, title => Title, body => Body}}.

%% @private
-spec maybe_add_index(Config, OutputDir, Pages) -> PagesWithIndex when
    Config :: doc_config(),
    OutputDir :: file:filename_all(),
    Pages :: [rendered_page()],
    PagesWithIndex :: [rendered_page()].
maybe_add_index(#{main := Main}, OutputDir, Pages) when is_binary(Main) ->
    case main_page(Main, Pages) of
        {ok, #{source := Source, title := Title, body := Body}} ->
            Output = filename:join(OutputDir, "index.html"),
            [#{kind => index, source => Source, output => Output, title => Title, body => Body} | Pages];
        not_found ->
            Pages
    end;
maybe_add_index(_Config, _OutputDir, Pages) ->
    Pages.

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
    write_pages_loop(Pages, Pages, ProjectRoot, Config, []).

%% @private
-spec write_pages_loop(Remaining, AllPages, ProjectRoot, Config, Acc) -> result([page()]) when
    Remaining :: [rendered_page()],
    AllPages :: [rendered_page()],
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    Acc :: [page()].
write_pages_loop([Page | Rest], AllPages, ProjectRoot, Config, Acc) ->
    case write_page(Page, AllPages, ProjectRoot, Config) of
        ok ->
            write_pages_loop(Rest, AllPages, ProjectRoot, Config, [public_page(Page) | Acc]);
        Error = {error, _Reason} ->
            Error
    end;
write_pages_loop([], _AllPages, _ProjectRoot, _Config, Acc) ->
    {ok, lists:reverse(Acc)}.

%% @private
-spec write_page(Page, AllPages, ProjectRoot, Config) -> ok | {error, dynamic()} when
    Page :: rendered_page(),
    AllPages :: [rendered_page()],
    ProjectRoot :: file:filename_all(),
    Config :: doc_config().
write_page(Page = #{output := Output, title := Title, body := Body}, AllPages, ProjectRoot, Config) ->
    Navigation = navigation_html(AllPages),
    SourceLink = source_link(Page, ProjectRoot, Config),
    case file:write_file(Output, html_page(Title, Body, Navigation, source_link_html(SourceLink))) of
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
-spec module_doc(Source, SourceDir) -> result(binary()) when
    Source :: file:filename_all(), SourceDir :: file:filename_all().
module_doc(Source, SourceDir) ->
    IncludeDir = filename:join(filename:dirname(path_string(SourceDir)), "include"),
    case epp:parse_file(path_string(Source), [IncludeDir], []) of
        {ok, Forms} ->
            {ok, join_docs(doc_binaries(Forms))};
        {error, Reason} ->
            {error, {module_doc, Source, Reason}}
    end.

%% @private
-spec doc_binaries(Forms) -> [binary()] when Forms :: [dynamic()].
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
-spec navigation_html(Pages) -> Html when Pages :: [rendered_page()], Html :: binary().
navigation_html(Pages) ->
    PageItems = nav_items(page_nav_pages(Pages)),
    ModuleItems = nav_items(kind_pages(module, Pages)),
    <<
        "<nav aria-label=\"Documentation\">\n",
        "<section>\n",
        "<h2>Pages</h2>\n",
        "<ul>\n",
        PageItems/bytes,
        "</ul>\n",
        "</section>\n",
        "<section>\n",
        "<h2>Modules</h2>\n",
        "<ul>\n",
        ModuleItems/bytes,
        "</ul>\n",
        "</section>\n",
        "</nav>\n"
    >>.

%% @private
-spec page_nav_pages(Pages) -> NavPages when Pages :: [rendered_page()], NavPages :: [rendered_page()].
page_nav_pages(Pages) ->
    MainSources = [Source || #{kind := index, source := Source} <- Pages],
    [
        Page
     || Page = #{kind := Kind, source := Source} <- Pages,
        (Kind =:= index) orelse (Kind =:= extra andalso not lists:member(Source, MainSources))
    ].

%% @private
-spec kind_pages(Kind, Pages) -> NavPages when
    Kind :: page_kind(), Pages :: [rendered_page()], NavPages :: [rendered_page()].
kind_pages(Kind, Pages) ->
    [Page || Page = #{kind := PageKind} <- Pages, PageKind =:= Kind].

%% @private
-spec nav_items(Pages) -> Html when Pages :: [rendered_page()], Html :: binary().
nav_items(Pages) ->
    iolist_to_binary([nav_item(Page) || Page <- Pages]).

%% @private
-spec nav_item(Page) -> Html when Page :: rendered_page(), Html :: binary().
nav_item(#{output := Output, title := Title}) ->
    Href = markdown_util_encode:encode(path_binary(filename:basename(path_string(Output))), true),
    EscapedTitle = markdown_util_encode:encode(Title, true),
    <<"<li><a href=\"", Href/bytes, "\">", EscapedTitle/bytes, "</a></li>\n">>.

%% @private
-spec source_link(Page, ProjectRoot, Config) -> SourceUrl when
    Page :: rendered_page(),
    ProjectRoot :: file:filename_all(),
    Config :: doc_config(),
    SourceUrl :: binary() | undefined.
source_link(_Page, _ProjectRoot, #{source_url := undefined}) ->
    undefined;
source_link(#{source := Source}, ProjectRoot, #{source_url := SourceUrl}) when is_binary(SourceUrl) ->
    BaseUrl = trim_trailing_slashes(SourceUrl),
    RelativeSource = path_binary(relative_source(ProjectRoot, Source)),
    <<BaseUrl/bytes, "/blob/main/", RelativeSource/bytes>>.

%% @private
-spec source_link_html(SourceUrl) -> Html when SourceUrl :: binary() | undefined, Html :: binary().
source_link_html(undefined) ->
    <<>>;
source_link_html(SourceUrl) ->
    EscapedUrl = markdown_util_encode:encode(SourceUrl, true),
    <<"<p class=\"source-link\"><a href=\"", EscapedUrl/bytes, "\">View source</a></p>\n">>.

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
-spec html_page(Title, Body, Navigation, SourceLink) -> Html when
    Title :: binary(),
    Body :: binary(),
    Navigation :: binary(),
    SourceLink :: binary(),
    Html :: binary().
html_page(Title, Body, Navigation, SourceLink) ->
    EscapedTitle = markdown_util_encode:encode(Title, true),
    <<
        "<!doctype html>\n",
        "<html lang=\"en\">\n",
        "<head>\n",
        "<meta charset=\"utf-8\">\n",
        "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n",
        "<title>",
        EscapedTitle/bytes,
        "</title>\n",
        "</head>\n",
        "<body>\n",
        Navigation/bytes,
        SourceLink/bytes,
        "<main>\n",
        Body/bytes,
        "</main>\n",
        "</body>\n",
        "</html>\n"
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
        (Char >= $0 andalso Char =< $9)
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
