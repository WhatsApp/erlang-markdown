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
-module(rebar3_markdown_ex_doc_prv).
-moduledoc """
Generate documentation with the local `markdown_ex_doc` fork.

This provider mirrors the upstream `rebar3_ex_doc` option
surface, compile-then-edoc-chunks shape, and `docs.config` layout — but
invokes the umbrella `markdown_ex_doc` Mix project instead of a public
ExDoc escript.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-28", modified => "2026-05-28"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    do/1,
    format_error/1,
    init/1
]).

-define(PROVIDER, markdown_ex_doc).
-define(DEPS, [{default, lock}]).
-define(DEFAULT_DOC_DIR, "doc").
-define(DEFAULT_DOC_LANG, "en").
-define(DEFAULT_MERMAID_VSN, "10.2.4").

-define(RAISE(Reason), erlang:error({?MODULE, Reason})).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Add the `markdown_ex_doc` provider to the Rebar state.
""".
-spec init(State) -> {ok, State1} when State :: rebar_state:t(), State1 :: rebar_state:t().
init(State) ->
    Provider = providers:create([
        {name, ?PROVIDER},
        {module, ?MODULE},
        {bare, true},
        {deps, ?DEPS},
        {example, "rebar3 markdown_ex_doc"},
        {short_desc, "Generate documentation using markdown_ex_doc."},
        {desc,
            "Generate documentation using the local markdown_ex_doc fork "
            "(no earmark/earmark_parser, no public ExDoc escript)."},
        {opts, [
            {app, $a, "app", string, help(app)},
            {canonical, $n, "canonical", string, help(canonical)},
            {output, $o, "output", {string, ?DEFAULT_DOC_DIR}, help(output)},
            {language, undefined, "language", {string, ?DEFAULT_DOC_LANG}, help(language)},
            {logo, $l, "logo", string, help(logo)},
            {formatter, $f, "formatter", string, help(formatter)}
        ]},
        {profiles, [docs]}
    ]),
    {ok, rebar_state:add_provider(State, Provider)}.

-doc """
Run `markdown_ex_doc` against every project app in scope.
""".
-spec do(State) -> {ok, State1} | {error, {?MODULE, term()}} when
    State :: rebar_state:t(), State1 :: rebar_state:t().
do(State) ->
    case otp_release() of
        Min when Min >= 25 ->
            Apps = get_apps(State),
            State1 = compile(State),
            lists:foreach(
                fun(App) ->
                    {State2, App1, EdocOutDir} = gen_chunks(State1, App),
                    run_markdown_ex_doc(State2, App1, EdocOutDir)
                end,
                Apps
            ),
            {ok, State};
        Ver ->
            {error, {?MODULE, {unsupported_otp, Ver}}}
    end.

-doc """
Format provider errors using the upstream message shapes where possible.
""".
-spec format_error(Reason) -> iolist() when Reason :: term().
format_error({app_not_found, AppName}) ->
    io_lib:format("The app '~ts' specified was not found.", [AppName]);
format_error({unsupported_otp, Ver}) ->
    io_lib:format(
        "You are using Erlang/OTP '~ts', but this plugin requires at least Erlang/OTP 25.",
        [integer_to_list(Ver)]
    );
format_error({mix_not_found, _Reason}) ->
    "Could not find `mix` on PATH; markdown_ex_doc requires the Elixir tooling that "
    "ships with the project's OTP/Elixir combo.";
format_error({mix_failed, ExitCode, Output}) ->
    io_lib:format(
        "markdown_ex_doc invocation failed (exit ~B):~n~ts", [ExitCode, Output]
    );
format_error({write_config, Err}) ->
    io_lib:format("Failed to write docs.config: ~p", [Err]);
format_error({mermaid_vsn_not_string, Vsn}) ->
    io_lib:format(
        "markdown_ex_doc option 'with_mermaid' should be 'true', 'false', or string(). Got: ~p",
        [Vsn]
    );
format_error({compile, Err}) ->
    io_lib:format("Failed to compile apps before doc generation: ~p", [Err]);
format_error({gen_chunks, Err}) ->
    io_lib:format("Failed to generate edoc chunks: ~p", [Err]);
format_error({clean_chunks, Err}) ->
    io_lib:format("Failed to clean generated edoc chunks: ~p", [Err]);
format_error(Reason) ->
    io_lib:format("~p", [Reason]).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec otp_release() -> OTPRelease when OTPRelease :: pos_integer().
otp_release() ->
    list_to_integer(erlang:system_info(otp_release)).

-spec get_apps(rebar_state:t()) -> [rebar_app_info:t()].
get_apps(State) ->
    case rebar_state:current_app(State) of
        undefined ->
            {Opts, _Args} = rebar_state:command_parsed_args(State),
            case proplists:get_value(app, Opts, undefined) of
                undefined ->
                    rebar_state:project_apps(State);
                AppName ->
                    {ok, App} = find_app(rebar_state:project_apps(State), AppName),
                    [App]
            end;
        AppInfo ->
            [AppInfo]
    end.

-spec find_app([rebar_app_info:t()], string()) -> {ok, rebar_app_info:t()}.
find_app(Apps, Name) ->
    Pred = fun(App) ->
        rebar_app_info:name(App) =:= rebar_utils:to_binary(Name)
    end,
    case lists:filter(Pred, Apps) of
        [App] ->
            {ok, App};
        _ ->
            ?RAISE({app_not_found, Name})
    end.

-spec compile(rebar_state:t()) -> rebar_state:t().
compile(State) ->
    Prv = providers:get_provider(compile, rebar_state:providers(State)),
    case providers:do(Prv, State) of
        {ok, State1} ->
            State1;
        {error, Err} ->
            ?RAISE({compile, Err})
    end.

-spec gen_chunks(rebar_state:t(), rebar_app_info:t()) ->
    {rebar_state:t(), rebar_app_info:t(), file:filename()}.
gen_chunks(State, App) ->
    OutDir = filename:join(rebar_app_info:out_dir(App), "doc"),
    ErlOpts = rebar_state:get(State, erl_opts, []),
    EdocOptsFromRebarConfig = lists:keysort(
        1, proplists:unfold(rebar_state:get(State, edoc_opts, []))
    ),
    Prv = providers:get_provider(edoc, rebar_state:providers(State)),
    EdocOptsDefault = lists:keysort(1, [
        {preprocess, true},
        {doclet, edoc_doclet_chunks},
        {layout, edoc_layout_chunks},
        {dir, OutDir},
        {includes, ["src", "include"] ++ [Path || {i, Path} <- ErlOpts]}
    ]),
    EdocOpts = lists:keymerge(1, EdocOptsFromRebarConfig, EdocOptsDefault),
    State1 = rebar_state:set(State, edoc_opts, EdocOpts),
    AppOpts = rebar_app_info:opts(App),
    AppOpts1 = rebar_opts:set(AppOpts, edoc_opts, EdocOpts),
    App1 = rebar_app_info:opts(App, AppOpts1),
    State2 = rebar_state:project_apps(State1, [App1]),
    case providers:do(Prv, State2) of
        {ok, State3} ->
            ok = write_docs_chunks(App1, OutDir),
            {State3, App1, OutDir};
        {error, Err} ->
            ?RAISE({gen_chunks, Err})
    end.

-spec write_docs_chunks(rebar_app_info:t(), file:filename()) -> ok.
write_docs_chunks(App, OutDir) ->
    AppName = rebar_utils:to_list(rebar_app_info:name(App)),
    ChunksDir = filename:join(OutDir, "chunks"),
    ok = reset_dir(ChunksDir),
    BeamFiles = docs_beam_files(docs_ebin_dirs(App, OutDir, AppName)),
    lists:foreach(fun(BeamFile) -> maybe_write_docs_chunk(BeamFile, ChunksDir) end, BeamFiles).

-spec reset_dir(file:filename()) -> ok.
reset_dir(Dir) ->
    case file:del_dir_r(Dir) of
        ok ->
            ok;
        {error, enoent} ->
            ok;
        {error, Err} ->
            ?RAISE({clean_chunks, Err})
    end,
    ok = filelib:ensure_dir(filename:join(Dir, ".keep")).

-spec docs_ebin_dirs(rebar_app_info:t(), file:filename(), string()) -> [file:filename()].
docs_ebin_dirs(App, OutDir, AppName) ->
    EbinDir = rebar_app_info:ebin_dir(App),
    OutEbinDir = filename:join(filename:dirname(OutDir), "ebin"),
    DefaultEbinDir =
        case filename:split(EbinDir) of
            ["_build", _Profile, "lib", AppName, "ebin"] ->
                filename:join(["_build", "default", "lib", AppName, "ebin"]);
            _ ->
                filename:join(["_build", "default", "lib", AppName, "ebin"])
        end,
    unique_paths([OutEbinDir, EbinDir, DefaultEbinDir]).

-spec docs_beam_files([file:filename()]) -> [file:filename()].
docs_beam_files([EbinDir | EbinDirs]) ->
    case filelib:wildcard(filename:join(EbinDir, "*.beam")) of
        [] ->
            docs_beam_files(EbinDirs);
        BeamFiles ->
            BeamFiles
    end;
docs_beam_files([]) ->
    [].

-spec unique_paths([file:filename()]) -> [file:filename()].
unique_paths(Paths) ->
    unique_paths(Paths, []).

-spec unique_paths([file:filename()], [file:filename()]) -> [file:filename()].
unique_paths([Path | Paths], Seen) ->
    AbsPath = filename:absname(Path),
    case lists:member(AbsPath, Seen) of
        true ->
            unique_paths(Paths, Seen);
        false ->
            [Path | unique_paths(Paths, [AbsPath | Seen])]
    end;
unique_paths([], _Seen) ->
    [].

-spec maybe_write_docs_chunk(file:filename(), file:filename()) -> ok.
maybe_write_docs_chunk(BeamFile, ChunksDir) ->
    case beam_lib:chunks(BeamFile, ["Docs"]) of
        {ok, {Module, [{"Docs", DocsBin}]}} ->
            ChunkFile = filename:join(ChunksDir, atom_to_list(Module) ++ ".chunk"),
            ok = file:write_file(ChunkFile, term_to_binary(binary_to_term(DocsBin)));
        {error, beam_lib, {unknown_chunk, _BeamFile, "Docs"}} ->
            ok;
        {error, beam_lib, {file_error, _BeamFile, enoent}} ->
            ok
    end.

-spec run_markdown_ex_doc(rebar_state:t(), rebar_app_info:t(), file:filename()) -> ok.
run_markdown_ex_doc(State, App, EdocOutDir) ->
    AppName = rebar_utils:to_list(rebar_app_info:name(App)),
    {Opts, _Args} = rebar_state:command_parsed_args(State),
    Opts1 = lists:map(
        fun
            ({output, "doc"}) -> {output, undefined};
            (Prop) -> Prop
        end,
        Opts
    ),
    Args = build_args(State, App, EdocOutDir, Opts1),
    rebar_api:info("Running markdown_ex_doc for ~ts", [AppName]),
    invoke_markdown_ex_doc(State, Args).

-spec build_args(
    rebar_state:t(), rebar_app_info:t(), file:filename(), proplists:proplist()
) -> [string()].
build_args(State, App, EdocOutDir, Opts) ->
    AppName = rebar_utils:to_list(rebar_app_info:name(App)),
    AppSrcFile = rebar_app_info:app_file_src(App),
    AppSrc = rebar_file_utils:try_consult(AppSrcFile),
    PkgName = proplists:get_value(pkg_name, AppSrc, AppName),
    ExDocOpts = get_exdoc_opts(App),
    ExDocOptList = ex_doc_opt_list(ExDocOpts),
    Vsn = vcs_vsn(State, App),
    SourceRefVer = maybe_prefix_with_v(Vsn, ExDocOptList),
    Ebin = rebar_app_info:ebin_dir(App),
    BaseArgs =
        [
            AppName,
            Vsn,
            Ebin,
            "--source-ref",
            SourceRefVer,
            "--config",
            ex_doc_config_file(App, EdocOutDir),
            "--quiet"
        ] ++
            maybe_add_output_dir(App, Opts) ++
            maybe_package_arg(PkgName, ExDocOptList),
    DepPaths = rebar_state:code_paths(State, all_deps),
    PathArgs = lists:foldl(
        fun(Path, Args) -> ["--paths", Path | Args] end,
        [],
        DepPaths
    ),
    Optionals = [canonical, language, logo, formatter],
    lists:foldl(
        fun(Opt, Args) -> Args ++ maybe_add_opt(Opt, Opts) end,
        BaseArgs ++ PathArgs,
        Optionals
    ).

-spec invoke_markdown_ex_doc(rebar_state:t(), [string()]) -> ok.
invoke_markdown_ex_doc(_State, Args) ->
    MixExe =
        case os:find_executable("mix") of
            false -> ?RAISE({mix_not_found, no_mix_on_path});
            Path -> Path
        end,
    AppDir = markdown_ex_doc_app_dir(),
    ok = invoke_mix(MixExe, AppDir, ["deps.get"]),
    invoke_mix(MixExe, AppDir, ["markdown_ex_doc" | Args]).

-spec invoke_mix(file:filename(), file:filename(), [string()]) -> ok.
invoke_mix(MixExe, AppDir, MixArgs) ->
    rebar_api:debug("invoking mix ~ts in ~ts", [string:join(MixArgs, " "), AppDir]),
    Cmd = string:join([shell_quote(Arg) || Arg <- [MixExe | MixArgs]], " "),
    case rebar_utils:sh(Cmd, [{cd, AppDir}, {return_on_error, true}]) of
        {ok, _Output} ->
            ok;
        {error, {ExitCode, Output}} ->
            rebar_api:error("~ts", [Output]),
            ?RAISE({mix_failed, ExitCode, Output})
    end.

-spec markdown_ex_doc_app_dir() -> file:filename().
markdown_ex_doc_app_dir() ->
    PluginDir = filename:dirname(filename:dirname(code:which(?MODULE))),
    %% _build/default/plugins/rebar3_markdown_ex_doc/ebin -> umbrella root via 4 parents.
    Candidates = [
        filename:join([PluginDir, "..", "..", "..", "..", "apps", "markdown_ex_doc"]),
        filename:join(["apps", "markdown_ex_doc"])
    ],
    pick_existing(Candidates).

-spec pick_existing([file:filename()]) -> file:filename().
pick_existing([Path | Rest]) ->
    case filelib:is_dir(Path) of
        true -> filename:absname(Path);
        false -> pick_existing(Rest)
    end;
pick_existing([]) ->
    ?RAISE({mix_not_found, apps_markdown_ex_doc_missing}).

-spec shell_quote(string()) -> string().
shell_quote(Arg) ->
    case re:run(Arg, "^[A-Za-z0-9._/:@%+=,-]+$", [{capture, none}]) of
        match ->
            Arg;
        nomatch ->
            "'" ++ lists:flatten(string:replace(Arg, "'", "'\\''", all)) ++ "'"
    end.

-spec maybe_add_output_dir(rebar_app_info:t(), proplists:proplist()) -> [string()].
maybe_add_output_dir(App, Opts) ->
    case {proplists:get_value(output, Opts, undefined), get_exdoc_opt(App, output)} of
        {undefined, undefined} ->
            ["--output", output_dir(App, ?DEFAULT_DOC_DIR)];
        {OutputDir, _} when OutputDir =/= undefined ->
            ["--output", output_dir(App, OutputDir)];
        {undefined, Specified} ->
            ["--output", output_dir(App, Specified)]
    end.

-spec output_dir(rebar_app_info:t(), file:filename()) -> file:filename().
output_dir(App, Dir) ->
    filename:join(rebar_app_info:dir(App), Dir).

-spec maybe_package_arg(string() | atom() | binary(), term()) -> [string()].
maybe_package_arg(PkgName, Opts) when
    Opts =:= [] orelse is_tuple(hd(Opts)) orelse is_atom(hd(Opts))
->
    case proplists:get_value(package, Opts, true) of
        true ->
            ["--package", rebar_utils:to_list(PkgName)];
        false ->
            []
    end;
maybe_package_arg(_, _) ->
    [].

-spec maybe_prefix_with_v(string(), term()) -> string().
maybe_prefix_with_v(Vsn, Opts) ->
    case proplists:get_value(prefix_ref_vsn_with_v, Opts, true) of
        true ->
            lists:flatten(io_lib:format("v~ts", [Vsn]));
        false ->
            Vsn
    end.

-spec ex_doc_config_file(rebar_app_info:t(), file:filename()) -> file:filename().
ex_doc_config_file(App, EdocOutDir) ->
    case get_exdoc_opts(App) of
        {config_file, FilePath} ->
            FilePath;
        Opts ->
            ExDocOpts = to_ex_doc_format(Opts),
            ExDocConfigFile = filename:join([EdocOutDir, "docs.config"]),
            ok = write_config(ExDocConfigFile, ExDocOpts),
            ExDocConfigFile
    end.

-spec get_exdoc_opts(rebar_app_info:t()) -> proplists:proplist() | {config_file, file:filename()}.
get_exdoc_opts(App) ->
    ExDocOpts = normalize_exdoc_opts(rebar_app_info:get(App, ex_doc, [])),
    MarkdownExDocOpts = normalize_exdoc_opts(rebar_app_info:get(App, markdown_ex_doc, [])),
    case {ExDocOpts, MarkdownExDocOpts} of
        {_, {config_file, _} = ConfigFile} ->
            ConfigFile;
        {{config_file, _} = ConfigFile, []} ->
            ConfigFile;
        {{config_file, _} = ConfigFile, _LocalOpts} ->
            ConfigFile;
        {BaseOpts, LocalOpts} ->
            ex_doc_opts_defaults(merge_exdoc_opts(BaseOpts, LocalOpts))
    end.

-spec normalize_exdoc_opts(term()) -> proplists:proplist() | {config_file, file:filename()}.
normalize_exdoc_opts(Opts) when
    Opts =:= [] orelse is_tuple(hd(Opts)) orelse is_atom(hd(Opts))
->
    Opts;
normalize_exdoc_opts(ConfigFile) ->
    {config_file, ConfigFile}.

-spec merge_exdoc_opts(proplists:proplist(), proplists:proplist()) -> proplists:proplist().
merge_exdoc_opts(BaseOpts, LocalOpts) ->
    lists:foldl(fun merge_exdoc_opt/2, BaseOpts, LocalOpts).

-spec merge_exdoc_opt(term(), proplists:proplist()) -> proplists:proplist().
merge_exdoc_opt({Key, _Value} = Opt, Opts) ->
    lists:keystore(Key, 1, Opts, Opt);
merge_exdoc_opt(Opt, Opts) ->
    case lists:member(Opt, Opts) of
        true -> Opts;
        false -> [Opt | Opts]
    end.

-spec ex_doc_opt_list(proplists:proplist() | {config_file, file:filename()}) -> proplists:proplist().
ex_doc_opt_list({config_file, _}) ->
    [];
ex_doc_opt_list(Opts) ->
    Opts.

-spec get_exdoc_opt(rebar_app_info:t(), atom()) -> term() | undefined.
get_exdoc_opt(App, OptName) ->
    case get_exdoc_opts(App) of
        {config_file, _} ->
            undefined;
        Opts ->
            proplists:get_value(OptName, Opts, undefined)
    end.

-spec ex_doc_opts_defaults(proplists:proplist()) -> proplists:proplist().
ex_doc_opts_defaults(Opts) ->
    case proplists:get_value(proglang, Opts, undefined) of
        undefined ->
            Opts ++ [{proglang, erlang}];
        _ ->
            Opts
    end.

-spec to_ex_doc_format(proplists:proplist()) -> proplists:proplist().
to_ex_doc_format(ExDocOpts0) ->
    ExDocOpts = lists:keysort(1, ExDocOpts0),
    lists:foldl(
        fun
            ({api_reference = K, APIReference}, Opts) ->
                [{K, APIReference} | Opts];
            ({assets = K, Assets}, Opts) when is_map(Assets) ->
                [
                    {K,
                        maps:fold(
                            fun(Src, Target, Acc) ->
                                Acc#{to_binary(Src) => to_binary(Target)}
                            end,
                            #{},
                            Assets
                        )}
                    | Opts
                ];
            ({assets = K, Assets}, Opts) ->
                [{K, to_binary(Assets)} | Opts];
            ({extras = K, Extras}, Opts) ->
                [{K, to_ex_doc_format_extras(Extras)} | Opts];
            ({deps = K, Deps}, Opts) when is_list(Deps) ->
                [{K, [{Dep, to_binary(Url)} || {Dep, Url} <- Deps]} | Opts];
            ({groups_for_modules = K, Groups}, Opts) when is_list(Groups) ->
                [{K, [{to_binary(GroupName), L} || {GroupName, L} <- Groups]} | Opts];
            ({groups_for_extras = K, Groups}, Opts) when is_list(Groups) ->
                [{K, [{to_binary(GroupName), L} || {GroupName, L} <- Groups]} | Opts];
            ({filter_modules = K, Filter}, Opts) ->
                [{K, to_binary(Filter)} | Opts];
            ({homepage_url = K, HomepageURL}, Opts) ->
                [{K, to_binary(HomepageURL)} | Opts];
            ({main = K, Main}, Opts) ->
                FilenameNoExt = filename:rootname(Main),
                [{K, to_lower_binary(FilenameNoExt)} | Opts];
            ({source_url = K, SourceURL}, Opts) ->
                [{K, to_binary(SourceURL)} | Opts];
            ({source_url_pattern = K, Pattern}, Opts) ->
                [{K, to_binary(Pattern)} | Opts];
            % internal exception
            ({proglang, _} = V, Opts) ->
                [V | Opts];
            ({logo, _} = V, Opts) ->
                [V | Opts];
            ({before_closing_body_tag, _} = V, Opts) ->
                [V | Opts];
            ({before_closing_head_tag, _} = V, Opts) ->
                [V | Opts];
            ({before_closing_footer_tag, _} = V, Opts) ->
                [V | Opts];
            ({skip_undefined_reference_warnings_on = K, Skips0}, Opts) ->
                Skips = [to_binary(Skip) || Skip <- Skips0],
                [{K, Skips} | Opts];
            ({output = K, OutputDir}, Opts) ->
                [{K, to_binary(OutputDir)} | Opts];
            ({prefix_ref_vsn_with_v, _}, Opts) ->
                Opts;
            ({with_mermaid, Vsn}, Opts) ->
                Key = before_closing_body_tag,
                Existing = proplists:get_value(Key, Opts),
                Mermaid =
                    case mermaid_add(Vsn) of
                        "" -> undefined;
                        [{Key, MermaidMap}] -> MermaidMap
                    end,
                New = merge_before_closing_body_tag(Mermaid, Existing),
                lists:keyreplace(Key, 1, Opts, {Key, New});
            (OtherOpt, Opts) ->
                rebar_api:warn("unknown ex_doc option ~p", [OtherOpt]),
                [OtherOpt | Opts]
        end,
        [],
        ExDocOpts
    ).

-spec to_ex_doc_format_extras(term()) -> [term()].
to_ex_doc_format_extras(Extras0) ->
    lists:foldr(
        fun
            ({Extra, ExtraOpts}, Extras) ->
                [{to_atom(Extra), to_ex_doc_format_extras_opts(ExtraOpts)} | Extras];
            (Extra, Extras) when is_list(Extra) ->
                [to_binary(Extra) | Extras];
            % unknown: leaving as is
            (OtherExtra, Extras) ->
                [OtherExtra | Extras]
        end,
        [],
        Extras0
    ).

-spec to_ex_doc_format_extras_opts(map()) -> [{atom(), term()}].
to_ex_doc_format_extras_opts(Extras) ->
    maps:to_list(
        maps:map(
            fun
                (filename, Filename) ->
                    to_binary(Filename);
                (title, Title) ->
                    to_binary(Title);
                (Key, Value) ->
                    rebar_api:warn("unknown ex_doc.extras option ~p := ~p", [Key, Value]),
                    Value
            end,
            Extras
        )
    ).

-spec to_binary(term()) -> binary().
to_binary(Term) when is_list(Term) ->
    list_to_binary(Term);
to_binary(Term) when is_atom(Term) ->
    atom_to_binary(Term, latin1);
% unknown: leaving as is
to_binary(Term) ->
    Term.

-spec to_lower_binary(term()) -> binary().
to_lower_binary(Term) when is_binary(Term) ->
    to_lower_binary(binary_to_list(Term));
to_lower_binary(Term) when is_list(Term) ->
    list_to_binary(string:to_lower(Term)).

-spec to_atom(term()) -> atom().
to_atom(Term) when is_list(Term) ->
    list_to_atom(Term);
% unknown: leaving as is
to_atom(Term) ->
    Term.

-spec maybe_add_opt(atom(), proplists:proplist()) -> [string()].
maybe_add_opt(formatter, Opts) ->
    case proplists:get_all_values(formatter, Opts) of
        [] ->
            ["-f", "html", "-f", "epub"];
        [Formatter] ->
            ["-f", Formatter];
        Formatters ->
            ["-f"] ++ lists:join("-f", Formatters)
    end;
maybe_add_opt(canonical, Opts) ->
    case proplists:get_value(canonical, Opts, undefined) of
        undefined ->
            [];
        Canonical ->
            ["--canonical", Canonical]
    end;
maybe_add_opt(language, Opts) ->
    Lang = proplists:get_value(language, Opts, ?DEFAULT_DOC_LANG),
    ["--language", Lang];
maybe_add_opt(logo, Opts) ->
    case proplists:get_value(logo, Opts, undefined) of
        undefined ->
            [];
        Logo ->
            ["--logo", Logo]
    end.

-spec write_config(file:filename(), proplists:proplist()) -> ok.
write_config(File, Config) ->
    ok = filelib:ensure_dir(File),
    NewConfig = [[io_lib:print(Prop), ".", io_lib:nl()] || Prop <- Config],
    BinConfig = iolist_to_binary(["%% coding: utf-8", io_lib:nl(), NewConfig]),
    case file:write_file(File, BinConfig, [{encoding, utf8}]) of
        ok ->
            ok;
        {error, Err} ->
            ?RAISE({write_config, Err})
    end.

-spec vcs_vsn(rebar_state:t(), rebar_app_info:t()) -> string().
vcs_vsn(State, App) ->
    Version = rebar_app_info:original_vsn(App),
    AppDir = rebar_app_info:dir(App),
    Resources = rebar_state:resources(State),
    vcs_vsn(Version, AppDir, Resources).

-spec vcs_vsn(term(), file:filename(), [term()]) -> string().
vcs_vsn(OriginalVsn, Dir, Resources) when is_list(Dir), is_list(Resources) ->
    FakeState = rebar_state:new(),
    {ok, AppInfo} = rebar_app_info:new(fake, OriginalVsn, Dir),
    vcs_vsn_resolve(
        AppInfo,
        OriginalVsn,
        rebar_state:set_resources(FakeState, Resources)
    ).

-spec vcs_vsn_resolve(rebar_app_info:t(), term(), rebar_state:t()) -> string().
vcs_vsn_resolve(AppInfo, Vcs, State) ->
    case vcs_vsn_cmd(AppInfo, Vcs, State) of
        {plain, VsnString} ->
            VsnString;
        {cmd, CmdString} ->
            cmd_vsn_invoke(CmdString, rebar_app_info:dir(AppInfo));
        unknown ->
            rebar_utils:abort("vcs_vsn: Unknown vsn format: ~p", [Vcs]);
        {error, Reason} ->
            rebar_utils:abort("vcs_vsn: ~ts", [Reason])
    end.

-spec vcs_vsn_cmd(rebar_app_info:t(), term(), rebar_state:t()) ->
    {plain, string()} | {cmd, string()} | unknown | {error, term()}.
vcs_vsn_cmd(_, Vsn, _) when is_binary(Vsn) ->
    {plain, Vsn};
vcs_vsn_cmd(AppInfo, VCS, State) when VCS =:= semver; VCS =:= "semver" ->
    vcs_vsn_cmd(AppInfo, git, State);
vcs_vsn_cmd(_AppInfo, {cmd, _Cmd} = Custom, _) ->
    Custom;
vcs_vsn_cmd(AppInfo, {file, File}, _) ->
    Path = filename:join(rebar_app_info:dir(AppInfo), File),
    {ok, Vsn} = file:read_file(Path),
    {plain, rebar_utils:to_list(rebar_string:trim(Vsn))};
vcs_vsn_cmd(AppInfo, VCS, State) when is_atom(VCS) ->
    rebar_resource_v2:make_vsn(AppInfo, VCS, State);
vcs_vsn_cmd(AppInfo, {VCS, _} = V, State) when is_atom(VCS) ->
    rebar_resource_v2:make_vsn(AppInfo, V, State);
vcs_vsn_cmd(AppInfo, VCS, State) when is_list(VCS) ->
    try list_to_existing_atom(VCS) of
        AVCS ->
            case vcs_vsn_cmd(AppInfo, AVCS, State) of
                unknown -> {plain, VCS};
                Other -> Other
            end
    catch
        error:badarg ->
            {plain, VCS}
    end;
vcs_vsn_cmd(_, _, _) ->
    unknown.

-spec cmd_vsn_invoke(string(), file:filename()) -> string().
cmd_vsn_invoke(Cmd, Dir) ->
    {ok, VsnString} = rebar_utils:sh(Cmd, [{cd, Dir}, {use_stdout, false}]),
    rebar_string:trim(VsnString, trailing, "\n").

-spec help(atom()) -> string().
help(app) ->
    "Specify which app to generate docs for within an umbrella project.";
help(canonical) ->
    "Indicate the preferred URL with rel=\"canonical\" link element, "
    "defaults to no canonical path.";
help(output) ->
    "Output directory for the generated docs.";
help(formatter) ->
    "Which formatters to use, \"html\" or \"epub\". "
    "This option can be given more than once. "
    "By default, both html and epub are generated.";
help(language) ->
    "Identify the primary language of the documents, "
    "its value must be a valid BCP 47 language tag. "
    "See https://tools.ietf.org/html/bcp47 BCP 47 for details.";
help(logo) ->
    "Path to the image logo of the project (only PNG or JPEG accepted). "
    "The image size will be 64x64 and copied to the assets directory.".

-spec mermaid_add(term()) -> [] | [{atom(), map()}].
mermaid_add(false) ->
    "";
mermaid_add(true) ->
    mermaid_add(?DEFAULT_MERMAID_VSN);
mermaid_add(Vsn) when is_list(Vsn) ->
    [
        {before_closing_body_tag, #{
            html =>
                "<script src=\"https://cdn.jsdelivr.net/npm/mermaid@" ++ Vsn ++
                "/dist/mermaid.min.js\"></script>"
                "<script>"
                "document.addEventListener(\"DOMContentLoaded\", function () {"
                "mermaid.initialize({"
                "startOnLoad: false,"
                "theme: document.body.className.includes(\"dark\") ? \"dark\" : \"default\""
                "});"
                "let id = 0;"
                "for (const codeEl of document.querySelectorAll(\"pre code.mermaid\")) {"
                "const preEl = codeEl.parentElement;"
                "const graphDefinition = codeEl.textContent;"
                "const graphEl = document.createElement(\"div\");"
                "const graphId = \"mermaid-graph-\" + id++;"
                "mermaid.render(graphId, graphDefinition).then(({svg, bindFunctions}) => {"
                "graphEl.innerHTML = svg;"
                "bindFunctions?.(graphEl);"
                "preEl.insertAdjacentElement(\"afterend\", graphEl);"
                "preEl.remove();"
                "});"
                "}"
                "});"
                "</script>"
        }}
    ];
mermaid_add(Vsn) ->
    ?RAISE({mermaid_vsn_not_string, Vsn}).

-spec merge_before_closing_body_tag(undefined | map(), undefined | map() | function() | tuple()) ->
    undefined | map().
merge_before_closing_body_tag(MermaidMap, Custom) ->
    try
        do_merge_before_closing_body_tag(MermaidMap, Custom)
    catch
        _:_:_ ->
            ?RAISE({invalid_before_closing_body_tag, Custom})
    end.

-spec do_merge_before_closing_body_tag(
    undefined | map(), undefined | map() | function() | tuple()
) -> undefined | map().
do_merge_before_closing_body_tag(undefined, Custom) ->
    Custom;
do_merge_before_closing_body_tag(MermaidMap, undefined) ->
    MermaidMap;
do_merge_before_closing_body_tag(MermaidMap, {M, F, Args}) when
    is_atom(M) and is_atom(F) and is_list(Args)
->
    CustomMap = #{
        html => erlang:apply(M, F, [html | Args]),
        epub => erlang:apply(M, F, [epub | Args])
    },
    do_merge_before_closing_body_tag(MermaidMap, CustomMap);
do_merge_before_closing_body_tag(MermaidMap, CustomFun) when
    is_function(CustomFun, 1)
->
    CustomMap = #{
        html => CustomFun(html),
        epub => CustomFun(epub)
    },
    do_merge_before_closing_body_tag(MermaidMap, CustomMap);
do_merge_before_closing_body_tag(MermaidMap, CustomMap) ->
    maps:merge_with(
        fun
            (html, Mermaid, Custom) ->
                Mermaid ++ Custom;
            (_, _, V2) ->
                V2
        end,
        MermaidMap,
        CustomMap
    ).
