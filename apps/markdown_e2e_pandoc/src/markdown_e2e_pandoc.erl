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
-module(markdown_e2e_pandoc).
-moduledoc """
Pandoc command runner for external markdown renderer comparisons.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% Public API
-export([
    available/0,
    to_html/1,
    version/0
]).

-type error_reason() ::
    not_available
    | {exit_status, non_neg_integer(), binary()}
    | {file, file:posix() | badarg | terminated | system_limit}.

%%%=============================================================================
%%% Public API
%%%=============================================================================

-doc """
Return whether the `pandoc` executable can be found on `PATH`.

This is an availability check only; it does not start pandoc or verify that
rendering succeeds. The e2e comparison tests use this to skip when pandoc is not
installed.
""".
-spec available() -> boolean().
available() ->
    os:find_executable("pandoc") =/= false.

-doc """
Render CommonMark markdown by writing `Markdown` to a temporary file and running
`pandoc --from=commonmark --to=html --wrap=none` with that file path.

On success, returns `{ok, Html}` with pandoc's standard output as a `binary()`.
If pandoc is missing, the temporary file cannot be written, or pandoc exits with
a nonzero status, returns `{error, Reason}`. Command standard error is merged
into standard output, so `{exit_status, Status, Output}` includes the captured
diagnostic output.

This adapter is intended for e2e comparison tests against the library renderer.
Use `markdown:to_html/1` for normal in-process rendering.
""".
-spec to_html(Markdown) -> {ok, Html} | {error, Reason} when
    Markdown :: binary(),
    Html :: binary(),
    Reason :: error_reason().
to_html(Markdown) when is_binary(Markdown) ->
    with_temp_file(Markdown, fun(Filename) ->
        run_pandoc(["--from=commonmark", "--to=html", "--wrap=none", Filename])
    end).

-doc """
Return the `pandoc --version` output.

The result shape matches `to_html/1`: `{ok, Version}` contains the command's
standard output as a `binary()`, and `{error, Reason}` reports missing pandoc,
command exit status, or file-related errors.
""".
-spec version() -> {ok, Version} | {error, Reason} when
    Version :: binary(),
    Reason :: error_reason().
version() ->
    run_pandoc(["--version"]).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec with_temp_file(Markdown, Fun) -> Result when
    Markdown :: binary(),
    Fun :: fun((file:filename()) -> Result),
    Result :: {ok, binary()} | {error, error_reason()}.
with_temp_file(Markdown, Fun) ->
    Filename = temp_filename(),
    case file:write_file(Filename, Markdown) of
        ok ->
            try
                Fun(Filename)
            after
                _ = file:delete(Filename)
            end;
        {error, Reason} ->
            {error, {file, Reason}}
    end.

-spec temp_filename() -> file:filename().
temp_filename() ->
    Base =
        case os:getenv("TMPDIR") of
            false -> "/tmp";
            Dir -> Dir
        end,
    Name = io_lib:format("markdown-e2e-pandoc-~p-~p.md", [self(), erlang:unique_integer([positive])]),
    filename:join(Base, lists:flatten(Name)).

-spec run_pandoc([string()]) -> {ok, binary()} | {error, error_reason()}.
run_pandoc(Args) ->
    case os:find_executable("pandoc") of
        false ->
            {error, not_available};
        Pandoc ->
            collect_port(open_port({spawn_executable, Pandoc}, port_options(Args)), [])
    end.

-spec port_options([string()]) -> [dynamic()].
port_options(Args) ->
    [
        binary,
        exit_status,
        stderr_to_stdout,
        use_stdio,
        {args, Args}
    ].

-spec collect_port(Port, Acc) -> {ok, Output} | {error, Reason} when
    Port :: port(),
    Acc :: [binary()],
    Output :: binary(),
    Reason :: error_reason().
collect_port(Port, Acc) ->
    receive
        {Port, {data, Data}} ->
            collect_port(Port, [Data | Acc]);
        {Port, {exit_status, 0}} ->
            {ok, iolist_to_binary(lists:reverse(Acc))};
        {Port, {exit_status, Status}} ->
            {error, {exit_status, Status, iolist_to_binary(lists:reverse(Acc))}}
    end.
