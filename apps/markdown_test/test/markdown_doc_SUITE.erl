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
-module(markdown_doc_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("stdlib/include/assert.hrl").

-behaviour(ct_suite).

%% ct_suite callbacks
-export([
    all/0,
    groups/0,
    init_per_suite/1,
    end_per_suite/1,
    init_per_group/2,
    end_per_group/2
]).

%% Test Cases
-export([
    test_self_docs_accepts_render_options_override/1,
    test_self_docs_defaults_to_docs_render_options/1,
    test_self_docs_reads_existing_metadata/1,
    test_self_docs_writes_navigation_and_source_links/1,
    test_self_docs_renders_readme_and_module/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        {group, static}
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            test_self_docs_accepts_render_options_override,
            test_self_docs_defaults_to_docs_render_options,
            test_self_docs_reads_existing_metadata,
            test_self_docs_writes_navigation_and_source_links,
            test_self_docs_renders_readme_and_module
        ]}
    ].

-spec init_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:init_per_suite().
init_per_suite(Config) ->
    Config.

-spec end_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:end_per_suite().
end_per_suite(_Config) ->
    ok.

-spec init_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:init_per_group().
init_per_group(_Group, Config) ->
    Config.

-spec end_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:end_per_group().
end_per_group(_Group, _Config) ->
    ok.

%%%=============================================================================
%%% Test Cases
%%%=============================================================================

-spec test_self_docs_accepts_render_options_override(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_accepts_render_options_override(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{
        modules => [markdown_doc_fixture],
        render_options => markdown_options:gfm()
    }),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    ?assertEqual(
        nomatch,
        binary:match(ReadmeHtml, <<"heading-anchor">>),
        "explicit render options should override the default docs anchor policy"
    ),
    assert_contains(ReadmeHtml, <<"<h2>Reference</h2>">>, "plain GFM should keep the default heading shape").

-spec test_self_docs_defaults_to_docs_render_options(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_defaults_to_docs_render_options(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    assert_contains(
        ReadmeHtml,
        <<
            "<h2 id=\"reference\" class=\"section-heading\"><a href=\"#reference\" class=\"heading-anchor\" ",
            "aria-label=\"Link to this section\"><span aria-hidden=\"true\">#</span></a>",
            "<span class=\"heading-text\">Reference</span></h2>"
        >>,
        "default docs render options should add anchors to h2 headings"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<h3 id=\"reference-1\" class=\"section-heading\"><a href=\"#reference-1\" class=\"heading-anchor\" ",
            "aria-label=\"Link to this section\"><span aria-hidden=\"true\">#</span></a>",
            "<span class=\"heading-text\">Reference</span></h3>"
        >>,
        "default docs render options should make duplicate heading ids stable"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<h2 id=\"manual\" class=\"topic section-heading\" title=\"Guide\"><a href=\"#manual\" ",
            "class=\"heading-anchor\" aria-label=\"Link to this section\"><span aria-hidden=\"true\">#</span></a>",
            "<span class=\"heading-text\">Manual</span></h2>"
        >>,
        "default docs render options should preserve explicit IAL ids and attributes"
    ).

-spec test_self_docs_reads_existing_metadata(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reads_existing_metadata(Config) ->
    {Root, _OutputDir} = fixture_project(Config),
    AppDir = filename:join([Root, "apps", "markdown"]),
    ?assertEqual(
        {ok, #{
            source_url => <<"https://example.invalid/markdown">>,
            extras => [<<"../../README.md">>],
            main => <<"readme">>
        }},
        markdown_doc:config(AppDir),
        "should reuse docs metadata from the application rebar config"
    ).

-spec test_self_docs_writes_navigation_and_source_links(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_writes_navigation_and_source_links(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    assert_contains(ReadmeHtml, <<"<title>README</title>">>, "should use a stable page title"),
    assert_contains(
        ReadmeHtml,
        <<"<nav aria-label=\"Documentation\">">>,
        "should add cross-page documentation navigation"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<li><a href=\"index.html\">README</a></li>">>,
        "should link the configured main page through index.html"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<li><a href=\"markdown_doc_fixture.html\">markdown_doc_fixture</a></li>">>,
        "should list generated module pages"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://example.invalid/markdown/blob/main/README.md\">View source</a>">>,
        "should link extras to their source file"
    ),
    assert_contains(
        ModuleHtml,
        <<"<title>markdown_doc_fixture</title>">>,
        "should use the module name as the module page title"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<a href=\"https://example.invalid/markdown/blob/main/apps/markdown/src/markdown_doc_fixture.erl\">",
            "View source</a>"
        >>,
        "should link modules to their source file"
    ).

-spec test_self_docs_renders_readme_and_module(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_renders_readme_and_module(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    IndexPath = filename:join(OutputDir, "index.html"),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    {ok, IndexHtml} = file:read_file(IndexPath),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    ?assertEqual(ReadmeHtml, IndexHtml, "should copy the configured main extra to index.html"),
    ?assertNotEqual(
        nomatch,
        binary:match(ReadmeHtml, <<"<strong>self-rendered</strong>">>),
        "should render README markdown through markdown:to_html_with_options/2"
    ),
    ?assertNotEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<code>module</code>">>),
        "should render module -moduledoc markdown through markdown:to_html_with_options/2"
    ),
    ?assert(lists:any(fun(#{output := Output}) -> Output =:= ModulePath end, Pages)).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec assert_contains(Haystack, Needle, Comment) -> ok when
    Haystack :: binary(), Needle :: binary(), Comment :: string().
assert_contains(Haystack, Needle, Comment) ->
    ?assertNotEqual(nomatch, binary:match(Haystack, Needle), Comment).

%% @private
-spec fixture_project(Config) -> {Root, OutputDir} when
    Config :: ct_suite:ct_config(), Root :: file:filename(), OutputDir :: file:filename().
fixture_project(Config) ->
    PrivDir = proplists:get_value(priv_dir, Config),
    Suffix = integer_to_list(erlang:unique_integer([positive])),
    Root = filename:join(PrivDir, "fixture-" ++ Suffix),
    AppDir = filename:join([Root, "apps", "markdown"]),
    SrcDir = filename:join([AppDir, "src"]),
    OutputDir = filename:join(PrivDir, "docs-" ++ Suffix),
    ok = filelib:ensure_dir(filename:join(SrcDir, ".keep")),
    ok = file:write_file(filename:join(Root, "README.md"), readme_fixture()),
    ok = file:write_file(filename:join(AppDir, "rebar.config"), rebar_config_fixture()),
    ok = file:write_file(filename:join(SrcDir, "markdown_doc_fixture.erl"), module_fixture()),
    {Root, OutputDir}.

%% @private
-spec readme_fixture() -> binary().
readme_fixture() ->
    <<
        "# Fixture\n\n",
        "These are **self-rendered** docs.\n\n",
        "## Reference\n\n",
        "### Reference\n\n",
        "## Manual{: #manual .topic title=\"Guide\"}\n"
    >>.

%% @private
-spec rebar_config_fixture() -> binary().
rebar_config_fixture() ->
    <<
        "{ex_doc, [\n",
        "    {source_url, <<\"https://example.invalid/markdown\">>},\n",
        "    {extras, [<<\"../../README.md\">>]},\n",
        "    {main, <<\"readme\">>}\n",
        "]}.\n"
    >>.

%% @private
-spec module_fixture() -> binary().
module_fixture() ->
    <<
        "-module(markdown_doc_fixture).\n",
        "-moduledoc \"Fixture `module` docs.\".\n",
        "-export([ok/0]).\n",
        "ok() -> ok.\n"
    >>.
