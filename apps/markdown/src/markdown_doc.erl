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
    generate/3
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
module documentation pages rendered from `-moduledoc` attributes.
""".
-spec generate(ProjectRoot, OutputDir, Options) -> result([page()]) when
    ProjectRoot :: file:filename_all(),
    OutputDir :: file:filename_all(),
    Options :: options().
generate(ProjectRoot0, OutputDir0, Options) when is_map(Options) ->
    ProjectRoot = path_string(filename:absname(path_string(ProjectRoot0))),
    OutputDir = path_string(filename:absname(path_string(OutputDir0))),
    AppDir = app_dir(ProjectRoot, Options),
    SourceDir = path_string(maps:get(source_dir, Options, filename:join(AppDir, "src"))),
    RenderOptions = maps:get(render_options, Options, markdown_options:gfm()),
    case config(AppDir) of
        {ok, Config} ->
            Extras = maps:get(extras, Options, maps:get(extras, Config)),
            Modules = maps:get(modules, Options, []),
            case ensure_output_dir(OutputDir) of
                ok ->
                    generate_pages(Extras, Modules, AppDir, SourceDir, OutputDir, RenderOptions, Config);
                {error, Reason} ->
                    {error, {output_dir, OutputDir, Reason}}
            end;
        Error = {error, _Reason} ->
            Error
    end.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec app_dir(ProjectRoot, Options) -> AppDir when
    ProjectRoot :: file:filename_all(), Options :: options(), AppDir :: string().
app_dir(ProjectRoot, Options) ->
    path_string(maps:get(app_dir, Options, filename:join([ProjectRoot, "apps", "markdown"]))).

%% @private
-spec generate_pages(Extras, Modules, AppDir, SourceDir, OutputDir, RenderOptions, Config) -> result([page()]) when
    Extras :: [binary()],
    Modules :: [module()],
    AppDir :: file:filename_all(),
    SourceDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable(),
    Config :: doc_config().
generate_pages(Extras, Modules, AppDir, SourceDir, OutputDir, RenderOptions, Config) ->
    case render_extra_pages(Extras, AppDir, OutputDir, RenderOptions) of
        {ok, ExtraPages} ->
            case render_module_pages(Modules, SourceDir, OutputDir, RenderOptions) of
                {ok, ModulePages} ->
                    maybe_write_index(Config, OutputDir, ExtraPages ++ ModulePages);
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec render_extra_pages(Extras, AppDir, OutputDir, RenderOptions) -> result([page()]) when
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
-spec render_extra_page(Extra, AppDir, OutputDir, RenderOptions) -> result(page()) when
    Extra :: binary(),
    AppDir :: file:filename_all(),
    OutputDir :: file:filename_all(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
render_extra_page(Extra, AppDir, OutputDir, RenderOptions) ->
    Source = path_string(filename:absname(binary_to_list(Extra), path_string(AppDir))),
    case file:read_file(Source) of
        {ok, Markdown} ->
            Title = title_from_path(Source),
            Output = filename:join(OutputDir, slug_from_path(Source) ++ ".html"),
            write_markdown_page(extra, Source, Output, Title, Markdown, RenderOptions);
        {error, Reason} ->
            {error, {extra, Source, Reason}}
    end.

%% @private
-spec render_module_pages(Modules, SourceDir, OutputDir, RenderOptions) -> result([page()]) when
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
-spec render_module_page(Module, SourceDir, OutputDir, RenderOptions) -> result(page()) when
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
                    write_markdown_page(module, Source, Output, ModuleName, Markdown, RenderOptions);
                Error = {error, _Reason} ->
                    Error
            end;
        Error = {error, _Reason} ->
            Error
    end.

%% @private
-spec write_markdown_page(Kind, Source, Output, Title, Markdown, RenderOptions) -> result(page()) when
    Kind :: page_kind(),
    Source :: file:filename_all(),
    Output :: file:filename_all(),
    Title :: binary(),
    Markdown :: binary(),
    RenderOptions :: markdown_options:t() | markdown_options:castable().
write_markdown_page(Kind, Source, Output, Title, Markdown, RenderOptions) ->
    {ok, Body} = markdown:to_html_with_options(Markdown, RenderOptions),
    case file:write_file(Output, html_page(Title, Body)) of
        ok ->
            {ok, #{kind => Kind, source => Source, output => Output, title => Title}};
        {error, Reason} ->
            {error, {write, Output, Reason}}
    end.

%% @private
-spec maybe_write_index(Config, OutputDir, Pages) -> result([page()]) when
    Config :: doc_config(), OutputDir :: file:filename_all(), Pages :: [page()].
maybe_write_index(#{main := Main}, OutputDir, Pages) when is_binary(Main) ->
    case main_page(Main, Pages) of
        {ok, Page = #{output := Source, title := Title}} ->
            Output = filename:join(OutputDir, "index.html"),
            case file:copy(Source, Output) of
                {ok, _BytesCopied} ->
                    {ok, [Page#{kind => index, output => Output, title => Title} | Pages]};
                {error, Reason} ->
                    {error, {index, Output, Reason}}
            end;
        not_found ->
            {ok, Pages}
    end;
maybe_write_index(_Config, _OutputDir, Pages) ->
    {ok, Pages}.

%% @private
-spec main_page(Main, Pages) -> {ok, page()} | not_found when Main :: binary(), Pages :: [page()].
main_page(Main, Pages) ->
    main_page_loop(binary_to_list(Main), Pages).

%% @private
-spec main_page_loop(Main, Pages) -> {ok, page()} | not_found when Main :: string(), Pages :: [page()].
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
-spec html_page(Title, Body) -> Html when Title :: binary(), Body :: binary(), Html :: binary().
html_page(Title, Body) ->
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
