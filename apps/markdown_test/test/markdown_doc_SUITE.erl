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
    end_per_group/2,
    init_per_testcase/2
]).

%% Test Cases
-export([
    test_self_docs_reports_invalid_module_source/1,
    test_self_docs_reports_invalid_output_path/1,
    test_self_docs_reports_invalid_rebar_config/1,
    test_self_docs_reports_missing_extra_file/1,
    test_self_docs_reports_missing_module_source/1,
    test_self_docs_reports_missing_rebar_config/1,
    test_self_docs_accepts_render_options_override/1,
    test_self_docs_defaults_to_docs_render_options/1,
    test_self_docs_highlights_erlang_fences/1,
    test_self_docs_generates_default_module_pages/1,
    test_self_docs_has_curated_modules/1,
    test_self_docs_generates_search_page/1,
    test_self_docs_generates_epub_archive/1,
    test_self_docs_generates_auxiliary_pages/1,
    test_self_docs_respects_module_override/1,
    test_self_docs_renders_module_summary/1,
    test_self_docs_renders_public_functions/1,
    test_self_docs_renders_public_types/1,
    test_self_docs_reads_existing_metadata/1,
    test_self_docs_writes_runtime_shell/1,
    test_self_docs_writes_current_sidebar_navigation/1,
    test_self_docs_writes_navigation_and_source_links/1,
    test_self_docs_renders_readme_and_module/1,
    test_rebar3_markdown_doc_command_generates_docs/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        {group, static},
        {group, provider}
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            test_self_docs_reports_invalid_module_source,
            test_self_docs_reports_invalid_output_path,
            test_self_docs_reports_invalid_rebar_config,
            test_self_docs_reports_missing_extra_file,
            test_self_docs_reports_missing_module_source,
            test_self_docs_reports_missing_rebar_config,
            test_self_docs_accepts_render_options_override,
            test_self_docs_defaults_to_docs_render_options,
            test_self_docs_highlights_erlang_fences,
            test_self_docs_generates_default_module_pages,
            test_self_docs_has_curated_modules,
            test_self_docs_generates_search_page,
            test_self_docs_generates_epub_archive,
            test_self_docs_generates_auxiliary_pages,
            test_self_docs_respects_module_override,
            test_self_docs_renders_module_summary,
            test_self_docs_renders_public_functions,
            test_self_docs_renders_public_types,
            test_self_docs_reads_existing_metadata,
            test_self_docs_writes_runtime_shell,
            test_self_docs_writes_current_sidebar_navigation,
            test_self_docs_writes_navigation_and_source_links,
            test_self_docs_renders_readme_and_module
        ]},
        {provider, [], [
            test_rebar3_markdown_doc_command_generates_docs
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

-spec init_per_testcase(TestCase :: ct_suite:ct_testname(), Config :: ct_suite:ct_config()) ->
    markdown_test:init_per_testcase().
init_per_testcase(test_rebar3_markdown_doc_command_generates_docs, _Config) ->
    {skip, "provider documentation generation is too slow"};
init_per_testcase(_TestCase, Config) ->
    Config.

%%%=============================================================================
%%% Test Cases
%%%=============================================================================

-spec test_self_docs_reports_invalid_module_source(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reports_invalid_module_source(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    Source = fixture_module_path(Root, markdown_doc_fixture),
    ok = file:write_file(Source, <<"-module(markdown_doc_fixture).\n-export([broken/0]).\nbroken( -> ok.\n">>),
    ?assertMatch(
        {error, {module_doc, Source, _Reason}},
        markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
        "invalid Erlang source should be reported as a module-doc error"
    ).

-spec test_self_docs_reports_invalid_output_path(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reports_invalid_output_path(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    ok = file:write_file(OutputDir, <<"not a directory">>),
    ?assertMatch(
        {error, {output_dir, OutputDir, _Reason}},
        markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
        "an existing output file should be reported as an output directory error"
    ).

-spec test_self_docs_reports_invalid_rebar_config(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reports_invalid_rebar_config(Config) ->
    {Root, _OutputDir} = fixture_project(Config),
    AppDir = fixture_app_dir(Root),
    ConfigPath = filename:join(AppDir, "rebar.config"),
    ok = file:write_file(ConfigPath, <<"{ex_doc, [invalid.\n">>),
    ?assertMatch(
        {error, {config, ConfigPath, _Reason}},
        markdown_doc:config(AppDir),
        "invalid rebar.config terms should be reported as config errors"
    ).

-spec test_self_docs_reports_missing_extra_file(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reports_missing_extra_file(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    MissingExtra = filename:join(Root, "MISSING.md"),
    ?assertEqual(
        {error, {extra, MissingExtra, enoent}},
        markdown_doc:generate(Root, OutputDir, #{extras => [<<"../../MISSING.md">>], modules => []}),
        "missing extra files should be reported before writing pages"
    ).

-spec test_self_docs_reports_missing_module_source(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reports_missing_module_source(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    SourceDir = fixture_source_dir(Root),
    ?assertEqual(
        {error, {module_source_not_found, missing_markdown_doc_fixture, SourceDir}},
        markdown_doc:generate(Root, OutputDir, #{extras => [], modules => [missing_markdown_doc_fixture]}),
        "missing module source should be reported with the searched source directory"
    ).

-spec test_self_docs_reports_missing_rebar_config(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_reports_missing_rebar_config(Config) ->
    PrivDir = proplists:get_value(priv_dir, Config),
    Suffix = integer_to_list(erlang:unique_integer([positive])),
    AppDir = filename:join([PrivDir, "missing-config-" ++ Suffix, "apps", "markdown"]),
    ConfigPath = filename:join(AppDir, "rebar.config"),
    ?assertEqual(
        {error, {config, ConfigPath, enoent}},
        markdown_doc:config(AppDir),
        "missing rebar.config should be reported as a config error"
    ).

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
        binary:match(ReadmeHtml, <<"class=\"heading-anchor\"">>),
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
            "<h2 id=\"reference\" class=\"section-heading\"><a href=\"#reference\" class=\"hover-link\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Reference</span></h2>"
        >>,
        "default docs render options should add anchors to h2 headings"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<h3 id=\"reference-1\" class=\"section-heading\"><a href=\"#reference-1\" class=\"hover-link\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Reference</span></h3>"
        >>,
        "default docs render options should make duplicate heading ids stable"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<h2 id=\"manual\" class=\"topic section-heading\" title=\"Guide\"><a href=\"#manual\" ",
            "class=\"hover-link\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Manual</span></h2>"
        >>,
        "default docs render options should preserve explicit IAL ids and attributes"
    ).

-spec test_self_docs_highlights_erlang_fences(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_highlights_erlang_fences(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    assert_contains(
        ReadmeHtml,
        <<
            "<code class=\"makeup erlang\" translate=\"no\"><span class=\"nf\">fixture_fun</span>",
            "<span class=\"p\">(</span><span class=\"p\">)</span><span class=\"w\"> </span>",
            "<span class=\"p\">-&gt;</span><span class=\"w\"> </span><span class=\"ss\">ok</span>"
        >>,
        "valid Erlang fences should render ExDoc-shaped Makeup token spans"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<code class=\"language-text\">plain fallback">>,
        "non-Erlang fences should stay on the default code-block path"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<code class=\"language-erlang\">broken &quot;unterminated">>,
        "invalid Erlang fences should stay on the default code-block path"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<code class=\"makeup erlang\" translate=\"no\"><span class=\"nc\">markdown_doc_fixture</span>",
            "<span class=\"p\">:</span><span class=\"nf\">documented</span>"
        >>,
        "module documentation examples should use the same Erlang highlighter"
    ).

-spec test_self_docs_generates_default_module_pages(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_generates_default_module_pages(Config) ->
    Modules = [markdown_doc_fixture, markdown_doc_nested_fixture],
    {Root, OutputDir} = fixture_project(Config, Modules),
    {ok, Pages} = markdown_doc:generate(Root, OutputDir),
    ExpectedOutputs = [filename:join(OutputDir, atom_to_list(Module) ++ ".html") || Module <- Modules],
    ModuleOutputs = [Output || #{kind := module, output := Output} <- Pages],
    ?assertEqual(ExpectedOutputs, ModuleOutputs, "module pages should follow the default module order"),
    FixturePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    NestedPath = filename:join(OutputDir, "markdown_doc_nested_fixture.html"),
    SidebarDataPath = hashed_asset_path(OutputDir, "sidebar_items", ".js"),
    {ok, SidebarData} = file:read_file(SidebarDataPath),
    {ok, FixtureHtml} = file:read_file(FixturePath),
    {ok, NestedHtml} = file:read_file(NestedPath),
    assert_order(
        SidebarData,
        <<"\"id\":\"markdown_doc_fixture\"">>,
        <<"\"id\":\"markdown_doc_nested_fixture\"">>,
        "sidebar data should list every default module in order"
    ),
    assert_contains(
        FixtureHtml,
        <<"<title>markdown_doc_fixture - markdown v1.0.0</title>">>,
        "module pages should use stable module-name titles"
    ),
    assert_contains(
        FixtureHtml,
        <<"<a href=\"https://example.invalid/markdown/blob/v1.0.0/apps/markdown/src/markdown_doc_fixture.erl#L1\" ">>,
        "root module pages should link to their source module line with the version tag"
    ),
    assert_contains(
        NestedHtml,
        <<
            "<a href=\"https://example.invalid/markdown/blob/v1.0.0/apps/markdown/src/nested/",
            "markdown_doc_nested_fixture.erl#L1\" "
        >>,
        "nested module pages should link to their source module line with the version tag"
    ),
    assert_contains(
        FixtureHtml,
        <<
            "<h2 id=\"module-module-reference\" class=\"section-heading\"><a href=\"#module-module-reference\" ",
            "class=\"hover-link\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Module Reference</span></h2>"
        >>,
        "default module pages should use production heading anchors"
    ).

-spec test_self_docs_has_curated_modules(Config) -> markdown_test:testcase() when Config :: ct_suite:ct_config().
test_self_docs_has_curated_modules(_Config) ->
    ExpectedModules = [
        markdown_doc,
        markdown_doc_heading_anchor,
        markdown_extension,
        markdown_extension_html,
        markdown_extension_mdast,
        markdown_extension_parser,
        markdown_ial,
        markdown_options
    ],
    ?assertEqual(ExpectedModules, markdown_doc:modules(), "curated module coverage should stay explicit"),
    ?assertEqual(
        lists:sort(ExpectedModules),
        ExpectedModules,
        "curated module coverage should stay deterministically sorted"
    ).

-spec test_self_docs_generates_search_page(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_generates_search_page(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    SearchPath = filename:join(OutputDir, "search.html"),
    SearchDataPath = hashed_asset_path(OutputDir, "search_data", ".js"),
    SidebarDataPath = hashed_asset_path(OutputDir, "sidebar_items", ".js"),
    HtmlRuntimePath = hashed_asset_path(OutputDir, "html", ".js"),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    {ok, SearchHtml} = file:read_file(SearchPath),
    {ok, SearchData} = file:read_file(SearchDataPath),
    {ok, SidebarData} = file:read_file(SidebarDataPath),
    {ok, HtmlRuntime} = file:read_file(HtmlRuntimePath),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    SearchDataHref = asset_href(SearchDataPath),
    SidebarDataHref = asset_href(SidebarDataPath),
    HtmlRuntimeHref = asset_href(HtmlRuntimePath),
    assert_contains(
        ReadmeHtml,
        <<"<form class=\"search-bar\" action=\"search.html\">">>,
        "generated pages should submit top search queries to the search page"
    ),
    assert_contains(
        SearchHtml,
        <<"<main class=\"content page-search\" id=\"main\" data-type=\"search\">">>,
        "search page should use the ExDoc-like search page shell"
    ),
    assert_contains(ReadmeHtml, <<"<footer class=\"footer\">">>, "generated pages should include a footer"),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://hex.pm/packages/markdown/1.0.0\" class=\"footer-hex-package\">Hex Package</a>">>,
        "footer should link to the package release"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://preview.hex.pm/preview/markdown/1.0.0\">Hex Preview</a>">>,
        "footer should link to the package preview"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://preview.hex.pm/preview/markdown/1.0.0/show/../../README.md\">current file</a>">>,
        "extra-page footers should link to the package preview current file"
    ),
    assert_contains(
        SearchHtml,
        <<"<button class=\"a-main footer-button display-quick-switch\" title=\"Search HexDocs packages\">",
            "Search HexDocs</button>">>,
        "search-page footer should expose the quick-switch entry point"
    ),
    assert_contains(
        ReadmeHtml,
        <<"Built using <span translate=\"no\">markdown_doc</span> for the ">>,
        "footer should keep built-with text truthful"
    ),
    ?assertEqual(
        nomatch,
        binary:match(SearchHtml, <<"current file</a>">>),
        "search-page footer should not expose an unreliable current-file link"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"markdown.epub\" title=\"ePub version\">Download ePub version</a>">>,
        "footer should link to the generated ePub file"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<button type=\"button\" tabindex=\"-1\" class=\"search-close-button\" aria-hidden=\"true\">">>,
        "top search should expose the ExDoc-shaped close button shell"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<div class=\"autocomplete\"></div>">>,
        "top search should expose an autocomplete container"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<div class=\"engine-selector\" data-multiple=\"false\">">>,
        "top search should expose the ExDoc-shaped engine selector shell"
    ),
    assert_contains(
        SearchHtml,
        <<"<script src=\"", SearchDataHref/bytes, "\"></script>">>,
        "search page should load external search data"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"", HtmlRuntimeHref/bytes, "\"></script>">>,
        "generated pages should load the combined HTML runtime asset"
    ),
    assert_order(
        ReadmeHtml,
        <<"<script defer src=\"", SidebarDataHref/bytes, "\"></script>">>,
        <<"<script defer src=\"docs_config.js\"></script>">>,
        "generated pages should load sidebar data before the docs_config hook"
    ),
    assert_order(
        ReadmeHtml,
        <<"<script defer src=\"docs_config.js\"></script>">>,
        <<"<script defer src=\"", HtmlRuntimeHref/bytes, "\"></script>">>,
        "generated pages should load the combined HTML runtime after the docs_config hook"
    ),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "search-*.js"]))),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "sidebar-*.js"]))),
    ?assertEqual(
        nomatch,
        binary:match(SearchHtml, <<"searchData={\"items\":[">>),
        "search page should not duplicate the search data payload inline"
    ),
    assert_contains(
        SearchData,
        <<"searchData={\"items\":[">>,
        "search data asset should include deterministic search data"
    ),
    assert_contains(
        SearchData,
        <<"{\"type\":\"module\",\"title\":\"markdown_doc_fixture\"">>,
        "search data should include generated module pages"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"function\",\"title\":\"markdown_doc_fixture.documented/1\"">>,
        "search data should include public functions"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown_doc_fixture.html#documented/1\"">>,
        "function search refs should target ExDoc-style detail anchors"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown_doc_fixture.html#t:public_type/0\"">>,
        "type search refs should target ExDoc-style detail anchors"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"type\",\"title\":\"markdown_doc_fixture.public_type/0\"">>,
        "search data should include public types"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"module\",\"title\":\"Module Reference - markdown_doc_fixture\"">>,
        "search data should include module documentation sections"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown_doc_fixture.html#module-module-reference\"">>,
        "module documentation section search refs should target rendered heading anchors"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"extras\",\"title\":\"Manual - Fixture\"">>,
        "search data should include extra page documentation sections"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"readme.html#manual\"">>,
        "extra documentation section search refs should target rendered heading anchors"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"extras\",\"title\":\"README\"">>,
        "search data should include rendered extras"
    ),
    assert_contains(
        SearchData,
        <<"fixture_fun">>,
        "extra page search docs should include the rendered pre-section body"
    ),
    assert_contains(
        SearchData,
        <<"Use `fixture_fun/0` from [Fixture](readme.html).">>,
        "extra section search docs should preserve source Markdown markers"
    ),
    assert_contains(
        SearchData,
        <<"Raw inline source marker.">>,
        "extra section search docs should strip source HTML tags outside fenced code"
    ),
    ?assertEqual(
        nomatch,
        binary:match(SearchData, <<"\\u003Csmall\\u003E">>),
        "extra section search docs should not preserve raw source HTML tags"
    ),
    assert_contains(
        SearchData,
        <<"```html\\n\\u003Cspan\\u003Einside fence\\u003C/span\\u003E\\n```">>,
        "extra section search docs should keep source HTML inside fenced code"
    ),
    assert_contains(
        SearchData,
        <<"Fixture `module` docs for `markdown_doc_fixture`.">>,
        "module search docs should preserve source Markdown markers"
    ),
    assert_contains(
        SearchData,
        <<"Documented function docs for `Input`.">>,
        "function search docs should preserve source Markdown markers"
    ),
    assert_contains(
        HtmlRuntime,
        <<"Sorry, we couldn't find anything for ">>,
        "combined HTML runtime should have an ExDoc-like no-results state"
    ),
    assert_contains(
        HtmlRuntime,
        <<"Please type something into the search bar to perform a search.">>,
        "combined HTML runtime should render the ExDoc-like empty-search help state"
    ),
    assert_contains(
        HtmlRuntime,
        <<"Use <code>*</code> anywhere">>,
        "combined HTML runtime should render ExDoc-like full-text search tips"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function renderAutocomplete(input,box)">>,
        "combined HTML runtime should populate the top-search autocomplete"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function tokenParts(token)">>,
        "combined HTML runtime should split ExDoc-like search tokens"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function stemTerm(term)">>,
        "combined HTML runtime should stem search tokens for generated/generator matches"
    ),
    assert_contains(
        HtmlRuntime,
        <<"[\"ic\",\"\"]">>,
        "combined HTML runtime should stem generic/generate matches like ExDoc search"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function scoreItem(item,queryTerms,query)">>,
        "combined HTML runtime should score search results by indexed fields"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function docScoreNormalizer(item)">>,
        "combined HTML runtime should length-normalize documentation field scores"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function termCount(value,term)">>,
        "combined HTML runtime should consider repeated stemmed documentation matches"
    ),
    ?assertEqual(
        nomatch,
        binary:match(HtmlRuntime, <<"normalize(item.doc).indexOf(exact)">>),
        "combined HTML runtime should not boost broad documentation substrings as exact matches"
    ),
    assert_contains(
        HtmlRuntime,
        <<"link.className=\"autocomplete-item\"">>,
        "combined HTML runtime should render clickable autocomplete suggestions"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initSearchShortcuts()">>,
        "combined HTML runtime should wire ExDoc-like search focus shortcuts"
    ),
    assert_contains(
        HtmlRuntime,
        <<"key===\"/\"||key===\"s\"">>,
        "combined HTML runtime should focus search from slash or s"
    ),
    assert_contains(
        HtmlRuntime,
        <<"key.toLowerCase()===\"k\"">>,
        "combined HTML runtime should focus search from Ctrl/Cmd-K"
    ),
    assert_contains(
        HtmlRuntime,
        <<"row.className=\"result\"">>,
        "combined HTML runtime should render ExDoc-like search result rows"
    ),
    assert_contains(
        HtmlRuntime,
        <<"heading.className=\"result-id\"">>,
        "combined HTML runtime should render ExDoc-like search result headings"
    ),
    assert_contains(
        HtmlRuntime,
        <<"excerpt.className=\"result-elem\"">>,
        "combined HTML runtime should render ExDoc-like highlighted search excerpts"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function appendHighlighted(parent,value,queryTerms)">>,
        "combined HTML runtime should highlight matched search excerpt text without raw HTML insertion"
    ),
    assert_contains(
        HtmlRuntime,
        <<"paragraph.push(line);">>,
        "combined HTML runtime should preserve source indentation in search excerpts"
    ),
    ?assertEqual(
        nomatch,
        binary:match(HtmlRuntime, <<"paragraph.push(line.trim())">>),
        "combined HTML runtime should not strip meaningful leading spaces from excerpt lines"
    ),
    ?assertEqual(
        nomatch,
        binary:match(HtmlRuntime, <<"li.className=\"search-result\"">>),
        "combined HTML runtime should not keep the old search result list item renderer"
    ),
    assert_contains(
        HtmlRuntime,
        <<"script.src=\"", SearchDataHref/bytes, "\";">>,
        "combined HTML runtime should lazy-load the hashed search data asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initQuickSwitch()">>,
        "combined HTML runtime should initialize the quick-switch modal"
    ),
    assert_contains(
        HtmlRuntime,
        <<"key!==\"g\"">>,
        "combined HTML runtime should open quick switch from the g shortcut"
    ),
    assert_contains(
        HtmlRuntime,
        <<"var HEX_SEARCH_ENDPOINT=\"https://hex.pm/api/packages?search=name:\";">>,
        "combined HTML runtime should know the Hex package search endpoint"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function scheduleLiveResults(query)">>,
        "combined HTML runtime should debounce live quick-switch lookup"
    ),
    assert_contains(
        HtmlRuntime,
        <<"fetch(HEX_SEARCH_ENDPOINT+encodeURIComponent(query)+\"*\")">>,
        "combined HTML runtime should fetch live quick-switch results"
    ),
    assert_contains(
        HtmlRuntime,
        <<".filter(docsPublished)">>,
        "combined HTML runtime should filter quick-switch packages without docs"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initSettingsModal()">>,
        "combined HTML runtime should initialize the settings modal"
    ),
    assert_contains(
        HtmlRuntime,
        <<"id=\\\"settings-modal-content\\\"">>,
        "combined HTML runtime should render settings modal content"
    ),
    assert_contains(
        HtmlRuntime,
        <<"id=\\\"modal-keyboard-shortcuts-tab\\\"">>,
        "combined HTML runtime should render the keyboard shortcuts tab"
    ),
    assert_contains(
        HtmlRuntime,
        <<"name=\\\"theme\\\" class=\\\"settings-select\\\"">>,
        "combined HTML runtime should render the settings theme select"
    ),
    assert_contains(
        HtmlRuntime,
        <<"storeSettings({tooltips:changeEvent.target.checked});">>,
        "combined HTML runtime should persist tooltip settings"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function questionShortcut(event)">>,
        "combined HTML runtime should open shortcut help from the question-mark shortcut"
    ),
    assert_contains(
        HtmlRuntime,
        <<"https://www.erlang.org/doc/apps/">>,
        "combined HTML runtime should know static OTP documentation targets"
    ),
    assert_contains(
        HtmlRuntime,
        <<"\"kernel\"">>,
        "combined HTML runtime should include static OTP suggestions"
    ),
    assert_contains(
        HtmlRuntime,
        <<"https://hexdocs.pm/">>,
        "combined HTML runtime should know package documentation targets"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initSwupNavigation()">>,
        "combined HTML runtime should initialize same-origin page navigation"
    ),
    assert_contains(
        HtmlRuntime,
        <<"window.location.protocol!==\"file:\"">>,
        "combined HTML runtime should leave file-protocol navigation untouched"
    ),
    assert_contains(
        HtmlRuntime,
        <<"current.replaceWith(document.importNode(next,true));">>,
        "combined HTML runtime should replace the main content on page navigation"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function emitLoaded(){window.dispatchEvent(new Event(\"exdoc:loaded\"));}">>,
        "combined HTML runtime should notify listeners after dynamic page navigation"
    ),
    assert_contains(
        HtmlRuntime,
        <<"history.pushState({markdownDocSwup:true}">>,
        "combined HTML runtime should update browser history after page navigation"
    ),
    assert_contains(
        HtmlRuntime,
        <<"updateSidebar(doc);">>,
        "combined HTML runtime should refresh sidebar current-page state after navigation"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"", SidebarDataHref/bytes, "\"></script>">>,
        "generated pages should link external sidebar data"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function renderSidebar()">>,
        "combined HTML runtime should render the visible sidebar from the data asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"window.sidebarNodes||{modules:[],extras:[]}">>,
        "combined HTML runtime should read external sidebarNodes"
    ),
    assert_contains(
        SidebarData,
        <<"sidebarNodes={\"modules\":[">>,
        "sidebar data asset should expose ExDoc-shaped sidebar nodes"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"markdown_doc_fixture\"">>,
        "sidebar data should include generated module pages"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"readme\"">>,
        "sidebar data should include rendered extras"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"summary\"">>,
        "sidebar data should include module section anchors"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"t:public_type/0\"">>,
        "sidebar data should include type anchors"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"documented/1\"">>,
        "sidebar data should include function anchors"
    ).

-spec test_self_docs_generates_epub_archive(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_generates_epub_archive(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    EpubPath = filename:join(OutputDir, "markdown.epub"),
    ?assert(filelib:is_file(EpubPath), "docs generation should write markdown.epub"),
    {ok, ZipEntries0} = zip:list_dir(EpubPath),
    ZipEntries = zip_files(ZipEntries0),
    ZipNames = zip_file_names(ZipEntries),
    ?assertMatch(["mimetype" | _Rest], ZipNames, "mimetype should be the first archive entry"),
    MimetypeEntry = zip_file_entry("mimetype", ZipEntries),
    ?assertEqual(20, zip_file_size(MimetypeEntry), "mimetype should have the EPUB media-type length"),
    ?assertEqual(
        zip_file_size(MimetypeEntry),
        zip_file_compressed_size(MimetypeEntry),
        "mimetype should be stored without compression"
    ),
    ?assert(lists:member("META-INF/container.xml", ZipNames), "ePub archive should include the container"),
    ?assert(lists:member("OEBPS/content.opf", ZipNames), "ePub archive should include package metadata"),
    ?assert(lists:member("OEBPS/nav.xhtml", ZipNames), "ePub archive should include navigation"),
    ?assert(lists:member("OEBPS/title.xhtml", ZipNames), "ePub archive should include a cover page"),
    ?assert(lists:member("OEBPS/readme.xhtml", ZipNames), "ePub archive should include the README"),
    ?assert(lists:member("OEBPS/markdown_doc_fixture.xhtml", ZipNames), "ePub archive should include modules"),
    ?assertNot(lists:member("OEBPS/index.xhtml", ZipNames)),
    ?assertNot(lists:member("OEBPS/search.xhtml", ZipNames)),
    ?assertNot(lists:member("OEBPS/404.xhtml", ZipNames)),
    ?assertNot(lists:member("OEBPS/api-reference.xhtml", ZipNames)),
    ?assertMatch([_Path], zip_entry_paths(ZipNames, "OEBPS/dist/epub-erlang-", ".css")),
    ?assertMatch([_Path], zip_entry_paths(ZipNames, "OEBPS/dist/epub-", ".js")),
    {ok, Files} = zip:extract(EpubPath, [
        memory,
        {file_list, [
            "mimetype",
            "META-INF/container.xml",
            "OEBPS/content.opf",
            "OEBPS/nav.xhtml",
            "OEBPS/readme.xhtml",
            "OEBPS/markdown_doc_fixture.xhtml"
        ]}
    ]),
    ?assertEqual(<<"application/epub+zip">>, proplists:get_value("mimetype", Files)),
    Container = proplists:get_value("META-INF/container.xml", Files),
    Content = proplists:get_value("OEBPS/content.opf", Files),
    Nav = proplists:get_value("OEBPS/nav.xhtml", Files),
    Readme = proplists:get_value("OEBPS/readme.xhtml", Files),
    Module = proplists:get_value("OEBPS/markdown_doc_fixture.xhtml", Files),
    assert_contains(
        Container,
        <<"<rootfile full-path=\"OEBPS/content.opf\" media-type=\"application/oebps-package+xml\"/>">>,
        "container should point at the package document"
    ),
    assert_contains(
        Content,
        <<"<item id=\"readme\" href=\"readme.xhtml\" media-type=\"application/xhtml+xml\" properties=\"scripted\"/>">>,
        "content.opf should manifest the README"
    ),
    assert_contains(
        Content,
        <<"<item id=\"markdown_doc_fixture\" href=\"markdown_doc_fixture.xhtml\" ",
            "media-type=\"application/xhtml+xml\" properties=\"scripted\"/>">>,
        "content.opf should manifest module pages"
    ),
    assert_contains(Nav, <<"<li><a href=\"readme.xhtml\">README</a></li>">>, "nav should link to README"),
    assert_contains(
        Nav,
        <<"<li><a href=\"markdown_doc_fixture.xhtml\">markdown_doc_fixture</a></li>">>,
        "nav should link to module pages"
    ),
    assert_contains(Readme, <<"<strong>self-rendered</strong>">>, "README XHTML should reuse rendered docs"),
    assert_contains(Module, <<"<code>module</code>">>, "module XHTML should reuse rendered module docs").

-spec test_self_docs_generates_auxiliary_pages(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_generates_auxiliary_pages(Config) ->
    {Root, OutputDir} = fixture_project(Config, [markdown_doc_fixture, markdown_ial]),
    ok = file:write_file(filename:join(Root, "CODE_OF_CONDUCT.md"), <<"# Code of Conduct\n\nBe kind.\n">>),
    {ok, Pages} = markdown_doc:generate(Root, OutputDir, #{
        extras => [<<"../../README.md">>, <<"../../CODE_OF_CONDUCT.md">>],
        modules => [markdown_doc_fixture, markdown_ial]
    }),
    ApiPath = filename:join(OutputDir, "api-reference.html"),
    NotFoundPath = filename:join(OutputDir, "404.html"),
    CodeOfConductPath = filename:join(OutputDir, "code_of_conduct.html"),
    OldCodeOfConductPath = filename:join(OutputDir, "code-of-conduct.html"),
    ?assert(
        lists:any(
            fun
                (#{kind := api_reference, output := Output}) -> Output =:= ApiPath;
                (_) -> false
            end,
            Pages
        )
    ),
    ?assert(
        lists:any(
            fun
                (#{kind := not_found, output := Output}) -> Output =:= NotFoundPath;
                (_) -> false
            end,
            Pages
        )
    ),
    ?assert(filelib:is_file(ApiPath)),
    ?assert(filelib:is_file(NotFoundPath)),
    ?assert(filelib:is_file(CodeOfConductPath)),
    ?assertNot(filelib:is_file(OldCodeOfConductPath)),
    SearchPath = filename:join(OutputDir, "search.html"),
    SearchDataPath = hashed_asset_path(OutputDir, "search_data", ".js"),
    SidebarDataPath = hashed_asset_path(OutputDir, "sidebar_items", ".js"),
    {ok, ApiHtml} = file:read_file(ApiPath),
    {ok, NotFoundHtml} = file:read_file(NotFoundPath),
    {ok, _SearchHtml} = file:read_file(SearchPath),
    {ok, SearchData} = file:read_file(SearchDataPath),
    {ok, SidebarData} = file:read_file(SidebarDataPath),
    assert_contains(
        ApiHtml,
        <<"<main class=\"content page-extra\" id=\"main\" data-type=\"extras\">">>,
        "API Reference should use the ExDoc-like extra page shell"
    ),
    assert_contains(
        ApiHtml,
        <<"<h1>API Reference <small class=\"app-vsn\">markdown v#1.0.0</small></h1>">>,
        "API Reference should use an ExDoc-like heading"
    ),
    assert_contains(
        ApiHtml,
        <<"<h2 id=\"modules\" class=\"section-heading\">Modules</h2>">>,
        "API Reference should expose a Modules details list"
    ),
    assert_contains(
        ApiHtml,
        <<"<div class=\"summary-signature\"><a href=\"markdown_doc_fixture.html\" translate=\"no\">",
            "markdown_doc_fixture</a></div>">>,
        "API Reference should link root module rows"
    ),
    assert_contains(
        ApiHtml,
        <<"<div class=\"summary-synopsis\"><p>Fixture <code>module</code> docs for ",
            "<code>markdown_doc_fixture</code>.</p></div>">>,
        "API Reference should render module synopsis text"
    ),
    assert_contains(
        ApiHtml,
        <<"<div class=\"summary-signature\"><a href=\"markdown_ial.html\" translate=\"no\">markdown_ial</a></div>">>,
        "API Reference should link nested module rows"
    ),
    assert_contains(
        ApiHtml,
        <<
            "<a href=\"https://example.invalid/markdown\" title=\"View Source\" ",
            "class=\"icon-action\" rel=\"help\" aria-label=\"View Source\">",
            "<i class=\"ri-code-s-slash-line\" aria-hidden=\"true\"></i>"
        >>,
        "API Reference should link to the project source root"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"api-reference\",\"group\":\"\",\"title\":\"API Reference\"">>,
        "sidebar data should include API Reference"
    ),
    assert_contains(NotFoundHtml, <<"<meta name=\"robots\" content=\"noindex\">">>, "404 should be noindexed"),
    assert_contains(NotFoundHtml, <<"Page not found">>, "404 should explain that the page was not found"),
    assert_contains(
        NotFoundHtml,
        <<"<a href=\"api-reference.html\">API Reference</a>">>,
        "404 should link back to API Reference"
    ),
    ?assertEqual(
        nomatch,
        binary:match(NotFoundHtml, <<"class=\"icon-action\"">>),
        "404 should not expose a source link"
    ),
    assert_contains(
        SearchData,
        <<"{\"type\":\"extras\",\"title\":\"API Reference\"">>,
        "search data should include API Reference"
    ),
    ?assertEqual(
        nomatch,
        binary:match(SearchData, <<"Page not found">>),
        "search data should not include the 404 page"
    ).

-spec test_self_docs_respects_module_override(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_respects_module_override(Config) ->
    {Root, OutputDir} = fixture_project(Config, [markdown_doc_fixture, markdown_doc_nested_fixture]),
    {ok, Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ModuleOutputs = [filename:basename(Output) || #{kind := module, output := Output} <- Pages],
    ?assertEqual(["markdown_doc_fixture.html"], ModuleOutputs, "explicit modules should limit generated modules"),
    ?assert(filelib:is_file(filename:join(OutputDir, "markdown_doc_fixture.html"))),
    ?assertNot(filelib:is_file(filename:join(OutputDir, "markdown_doc_nested_fixture.html"))),
    {ok, SearchData} = file:read_file(hashed_asset_path(OutputDir, "search_data", ".js")),
    assert_contains(
        SearchData,
        <<"{\"type\":\"module\",\"title\":\"markdown_doc_fixture\"">>,
        "search should include explicitly rendered modules"
    ),
    ?assertEqual(
        nomatch,
        binary:match(SearchData, <<"markdown_doc_nested_fixture">>),
        "search should not include modules filtered out by the explicit override"
    ).

-spec test_self_docs_renders_module_summary(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_renders_module_summary(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    assert_contains(
        ModuleHtml,
        <<"<section id=\"summary\" class=\"details-list\">">>,
        "module pages should render an ExDoc-like summary section"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div class=\"summary-types summary\">">>,
        "summary should include a types block when public types exist"
    ),
    assert_contains(
        ModuleHtml,
        <<"<a href=\"#t:public_type/0\" data-no-tooltip=\"\" translate=\"no\">public_type()</a>">>,
        "type summary rows should link to ExDoc-style type detail anchors"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div class=\"summary-functions summary\">">>,
        "summary should include a functions block when public functions exist"
    ),
    assert_contains(
        ModuleHtml,
        <<"<a href=\"#documented/1\" data-no-tooltip=\"\" translate=\"no\">documented(binary())</a>">>,
        "function summary rows should prefer readable signatures from specs"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"#documented-1">>),
        "function summary rows should not retain old generated heading anchors"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div class=\"summary-synopsis\"><p>Documented function docs for <code>Input</code>.</p></div>">>,
        "function summary rows should include the first documentation paragraph"
    ),
    assert_order(
        ModuleHtml,
        <<"<p>Fixture <code>module</code> docs for <code>markdown_doc_fixture</code>.</p>">>,
        <<"<section id=\"summary\" class=\"details-list\">">>,
        "summary should follow moduledoc content"
    ),
    assert_order(
        ModuleHtml,
        <<"<section id=\"summary\" class=\"details-list\">">>,
        <<"<section id=\"types\" class=\"details-list\">">>,
        "summary should appear before detail sections"
    ).

-spec test_self_docs_renders_public_functions(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_renders_public_functions(Config) ->
    {Root, OutputDir} = fixture_project(Config, [markdown_doc_fixture, markdown_doc_nested_fixture]),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    assert_contains(
        ModuleHtml,
        <<"<section id=\"functions\" class=\"details-list\">">>,
        "module pages should render a public function details-list section"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<h1 class=\"section-heading\"><a class=\"hover-link\" href=\"#functions\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Functions</span></h1>"
        >>,
        "function sections should use an ExDoc-like details-list heading"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div class=\"functions-list\">">>,
        "function details should be wrapped in a functions-list container"
    ),
    assert_order(
        ModuleHtml,
        <<"<div class=\"functions-list\">">>,
        <<"<section class=\"detail\" id=\"documented/1\">">>,
        "function details should render inside the functions-list container"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"documented/1\">">>,
        "documented exported functions should render as ExDoc-style detail sections"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<a href=\"#documented/1\" class=\"detail-link\" data-no-tooltip=\"\" ",
            "aria-label=\"Link to this function\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>"
        >>,
        "function details should expose ExDoc-style self links"
    ),
    assert_contains(
        ModuleHtml,
        <<"<h1 class=\"signature\" translate=\"no\">documented(binary())</h1>">>,
        "function details should render ExDoc-style signatures"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"docstring\">">>,
        "function details should wrap documentation in a docstring section"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div class=\"specs\">">>,
        "function details should wrap specs in a specs block"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<h3 id=\"documented/1\"">>),
        "function details should not retain old plain h3 detail headings"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<h2 id=\"functions\"">>),
        "function sections should not retain old plain h2 wrappers"
    ),
    assert_contains(
        ModuleHtml,
        <<"<pre translate=\"no\"><span class=\"attribute\">-spec</span> documented(",
            "<a href=\"https://www.erlang.org/doc/apps/erts/erlang.html#t:binary/0\">binary</a>()) ->">>,
        "documented exported functions should render ExDoc-style spec markup"
    ),
    assert_contains(
        ModuleHtml,
        <<"<a href=\"#t:public_type/0\">public_type</a>()">>,
        "function specs should link local public types"
    ),
    assert_contains(
        ModuleHtml,
        <<"<a href=\"markdown_doc_nested_fixture.html#t:public_type/0\">",
            "markdown_doc_nested_fixture:public_type</a>()">>,
        "function specs should link cross-module public types"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<pre><code class=\"language-erlang\">-spec">>),
        "function specs should not retain old code block wrappers"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<a href=\"https://example.invalid/markdown/blob/v1.0.0/apps/markdown/src/markdown_doc_fixture.erl#L21\" ",
            "title=\"View Source\" class=\"icon-action\" rel=\"help\" aria-label=\"View Source\">",
            "<i class=\"ri-code-s-slash-line\" aria-hidden=\"true\"></i>"
        >>,
        "function details should expose source action links to their function line"
    ),
    assert_contains(
        ModuleHtml,
        <<"<p>Documented function docs for <code>Input</code>.</p>">>,
        "documented exported functions should render their -doc text"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"undocumented/0\">">>,
        "undocumented exported functions should still appear in the public API"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"private_function">>),
        "private function docs and specs should stay out of generated public docs"
    ),
    assert_order(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"documented/1\">">>,
        <<"<section class=\"detail\" id=\"undocumented/0\">">>,
        "functions should follow deterministic source order"
    ).

-spec test_self_docs_renders_public_types(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_renders_public_types(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    assert_contains(
        ModuleHtml,
        <<"<section id=\"types\" class=\"details-list\">">>,
        "module pages should render a public type details-list section"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<h1 class=\"section-heading\"><a class=\"hover-link\" href=\"#types\">",
            "<i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>",
            "<span class=\"text\">Types</span></h1>"
        >>,
        "type sections should use an ExDoc-like details-list heading"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div class=\"types-list\">">>,
        "type details should be wrapped in a types-list container"
    ),
    assert_order(
        ModuleHtml,
        <<"<div class=\"types-list\">">>,
        <<"<section class=\"detail\" id=\"t:public_type/0\">">>,
        "type details should render inside the types-list container"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"t:public_type/0\">">>,
        "exported types should render as ExDoc-style detail sections"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<a href=\"#t:public_type/0\" class=\"detail-link\" data-no-tooltip=\"\" ",
            "aria-label=\"Link to this type\"><i class=\"ri-link-m\" aria-hidden=\"true\"></i></a>"
        >>,
        "type details should expose ExDoc-style self links"
    ),
    assert_contains(
        ModuleHtml,
        <<"<h1 class=\"signature\" translate=\"no\">public_type()</h1>">>,
        "type details should render ExDoc-style signatures"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<h3 id=\"t:public_type/0\"">>),
        "type details should not retain old plain h3 detail headings"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<h2 id=\"types\"">>),
        "type sections should not retain old plain h2 wrappers"
    ),
    assert_contains(
        ModuleHtml,
        <<"<pre translate=\"no\"><span class=\"attribute\">-type</span> public_label() :: ",
            "<a href=\"https://www.erlang.org/doc/apps/erts/erlang.html#t:binary/0\">binary</a>().</pre>">>,
        "exported type declarations should link OTP built-in types"
    ),
    assert_contains(
        ModuleHtml,
        <<"<pre translate=\"no\"><span class=\"attribute\">-type</span> public_type() :: ",
            "#{label := <a href=\"#t:public_label/0\">public_label</a>(), ",
            "kind := <a href=\"#t:helper_kind/0\">helper_kind</a>()}.</pre>">>,
        "exported type declarations should link local public types"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"t:helper_kind/0\">">>,
        "private helper types reachable from exported types should render"
    ),
    assert_contains(
        ModuleHtml,
        <<"<pre translate=\"no\"><span class=\"attribute\">-type</span> helper_kind() :: alpha | beta.</pre>">>,
        "simple helper union type declarations should stay compact"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"t:helper_result/0\">">>,
        "private helper types reachable from public function specs should render"
    ),
    assert_contains(
        ModuleHtml,
        <<"<a href=\"#t:helper_result/0\">helper_result</a>()">>,
        "function specs should link rendered helper types"
    ),
    assert_contains(
        ModuleHtml,
        <<"<pre translate=\"no\"><span class=\"attribute\">-type</span> record_type() ::\n",
            "          #markdown_doc_fixture_options{label :: ", "<a href=\"#t:public_label/0\">public_label</a>(),\n",
            "                                        kind :: ",
            "<a href=\"#t:helper_kind/0\">helper_kind</a>()}.</pre>">>,
        "record-backed type declarations should expand with ExDoc-like field alignment"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<pre><code class=\"language-erlang\">-type">>),
        "type declarations should not retain old code block wrappers"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<a href=\"https://example.invalid/markdown/blob/v1.0.0/apps/markdown/src/markdown_doc_fixture.erl#L36\" ",
            "title=\"View Source\" class=\"icon-action\" rel=\"help\" aria-label=\"View Source\">",
            "<i class=\"ri-code-s-slash-line\" aria-hidden=\"true\"></i>"
        >>,
        "type details should expose source action links to their type line"
    ),
    assert_contains(
        ModuleHtml,
        <<"<p>Public type docs.</p>">>,
        "exported types should render their -doc text"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"private_type">>),
        "private type docs and declarations should stay out of generated public docs"
    ),
    assert_order(
        ModuleHtml,
        <<"<section id=\"types\" class=\"details-list\">">>,
        <<"<section id=\"functions\" class=\"details-list\">">>,
        "type details should appear before function details like ExDoc"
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

-spec test_self_docs_writes_runtime_shell(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_writes_runtime_shell(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    StylesheetPath = hashed_asset_path(OutputDir, "html-erlang", ".css"),
    HtmlRuntimePath = hashed_asset_path(OutputDir, "html", ".js"),
    LatoLatin400Path = hashed_asset_path(OutputDir, "lato-latin-400-normal", ".woff2"),
    LatoLatinExt400Path = hashed_asset_path(OutputDir, "lato-latin-ext-400-normal", ".woff2"),
    LatoLatin700Path = hashed_asset_path(OutputDir, "lato-latin-700-normal", ".woff2"),
    LatoLatinExt700Path = hashed_asset_path(OutputDir, "lato-latin-ext-700-normal", ".woff2"),
    RemixIconPath = hashed_asset_path(OutputDir, "remixicon", ".woff2"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    {ok, Stylesheet} = file:read_file(StylesheetPath),
    {ok, HtmlRuntime} = file:read_file(HtmlRuntimePath),
    StylesheetHref = asset_href(StylesheetPath),
    LatoLatin400Name = list_to_binary(filename:basename(LatoLatin400Path)),
    LatoLatinExt400Name = list_to_binary(filename:basename(LatoLatinExt400Path)),
    LatoLatin700Name = list_to_binary(filename:basename(LatoLatin700Path)),
    LatoLatinExt700Name = list_to_binary(filename:basename(LatoLatinExt700Path)),
    RemixIconName = list_to_binary(filename:basename(RemixIconPath)),
    assert_contains(
        ReadmeHtml,
        <<"<link rel=\"stylesheet\" href=\"", StylesheetHref/bytes, "\">">>,
        "pages should load generated stylesheet asset"
    ),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "html-erlang.css"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "lato-latin-400-normal.woff2"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "remixicon.woff2"]))),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatin400Name/bytes, ") format(\"woff2\")">>,
        "stylesheet should reference the hashed Lato latin regular asset"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatinExt400Name/bytes, ") format(\"woff2\")">>,
        "stylesheet should reference the hashed Lato latin-ext regular asset"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatin700Name/bytes, ") format(\"woff2\")">>,
        "stylesheet should reference the hashed Lato latin bold asset"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatinExt700Name/bytes, ") format(\"woff2\")">>,
        "stylesheet should reference the hashed Lato latin-ext bold asset"
    ),
    assert_contains(
        Stylesheet,
        <<"@font-face{font-family:remixicon;src:url(./", RemixIconName/bytes, ") format(\"woff2\")">>,
        "stylesheet should reference the hashed Remix Icon asset"
    ),
    assert_contains(
        Stylesheet,
        <<"[class^=ri-],[class*=\" ri-\"],.remix-icon{font-family:remixicon">>,
        "stylesheet should use the Remix icon font for ri-* classes"
    ),
    assert_contains(
        Stylesheet,
        <<".ri-link-m:before{content:var(--icon-link-m)}">>,
        "stylesheet should use Remix icon variables instead of text fallbacks"
    ),
    ?assertEqual(
        nomatch,
        binary:match(Stylesheet, <<".ri-link-m::before{content:\"#\"}">>),
        "stylesheet should not keep the temporary link icon text fallback"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"docs_config.js\"></script>">>,
        "pages should keep ExDoc's optional docs_config.js hook"
    ),
    ?assertNot(filelib:is_file(filename:join(OutputDir, "docs_config.js"))),
    ?assertEqual(nomatch, binary:match(ReadmeHtml, <<"<style>">>), "pages should not inline the stylesheet"),
    assert_contains(
        ReadmeHtml,
        <<"<body>\n<script>\n(function(){">>,
        "runtime bootstrap should run before the documentation shell is rendered"
    ),
    assert_contains(
        ReadmeHtml,
        <<"var settingsKey=\"ex_doc:settings\";var dark=\"dark\";var light=\"light\";">>,
        "runtime bootstrap should share ExDoc's localStorage settings key"
    ),
    assert_contains(
        ReadmeHtml,
        <<"new URLSearchParams(window.location.search).get(\"theme\")">>,
        "runtime bootstrap should honor the theme query parameter"
    ),
    assert_contains(
        ReadmeHtml,
        <<"document.body.classList.toggle(dark,">>,
        "runtime bootstrap should toggle body.dark"
    ),
    assert_contains(
        ReadmeHtml,
        <<"document.body.classList.toggle(sidebarOpen,open);">>,
        "runtime bootstrap should toggle body.sidebar-open"
    ),
    assert_contains(
        ReadmeHtml,
        <<"sessionStorage.setItem(sidebarState,closed);">>,
        "runtime bootstrap should persist closed sidebar state"
    ),
    assert_contains(
        ReadmeHtml,
        <<"var sidebarWidth=\"sidebar_width\";var runtimeReady=\"runtime-ready\";">>,
        "runtime bootstrap should share ExDoc's sidebar width storage key"
    ),
    assert_contains(
        ReadmeHtml,
        <<"document.body.style.setProperty(\"--sidebarWidth\",width+\"px\");">>,
        "runtime bootstrap should apply persisted sidebar width before rendering the shell"
    ),
    assert_contains(
        ReadmeHtml,
        <<"sessionStorage.setItem(sidebarWidth,String(valid));">>,
        "runtime bootstrap should persist valid sidebar resize widths"
    ),
    assert_contains(
        ReadmeHtml,
        <<"var observer=new ResizeObserver(function(entries){var entry=entries[0];">>,
        "runtime bootstrap should watch sidebar resize changes"
    ),
    assert_contains(
        Stylesheet,
        <<"body.dark{--bg:">>,
        "stylesheet should define dark-mode CSS variables"
    ),
    assert_contains(
        Stylesheet,
        <<".runtime-ready:not(.sidebar-open) .content{margin-left:0}">>,
        "stylesheet should let the runtime collapse the sidebar"
    ),
    assert_contains(
        Stylesheet,
        <<".content-inner .footer{margin:4em auto 1em;text-align:center;">>,
        "stylesheet should include the ExDoc-shaped footer layout"
    ),
    assert_contains(
        Stylesheet,
        <<".modal{animation-duration:.15s;">>,
        "stylesheet should include modal layout for quick switch"
    ),
    assert_contains(
        Stylesheet,
        <<"#quick-switch-modal-body{width:100%;position:relative}">>,
        "stylesheet should include quick-switch modal body layout"
    ),
    assert_contains(
        Stylesheet,
        <<"#settings-modal-content{margin-top:10px}">>,
        "stylesheet should include settings modal body layout"
    ),
    assert_contains(
        Stylesheet,
        <<"#keyboard-shortcuts-content dl.shortcut-row{display:flex;">>,
        "stylesheet should include keyboard shortcut row layout"
    ),
    assert_contains(
        Stylesheet,
        <<".tooltip{box-shadow:0 0 10px">>,
        "stylesheet should include ExDoc-like tooltip layout"
    ),
    assert_contains(
        Stylesheet,
        <<".tooltip.tooltip-shown{visibility:visible;">>,
        "stylesheet should include visible tooltip state"
    ),
    assert_contains(
        Stylesheet,
        <<".content pre{position:relative;">>,
        "stylesheet should position code blocks for copy buttons"
    ),
    assert_contains(
        Stylesheet,
        <<".copy-button{display:flex;opacity:0;position:absolute;top:7px;right:8px;">>,
        "stylesheet should include ExDoc-like copy button layout"
    ),
    assert_contains(
        Stylesheet,
        <<".copy-button.clicked{color:var(--success)}">>,
        "stylesheet should include the clicked copy-button state"
    ),
    assert_contains(
        Stylesheet,
        <<".quick-switch-result:is(:hover,.selected)">>,
        "stylesheet should include quick-switch selection styling"
    ),
    assert_contains(
        Stylesheet,
        <<".swup-progress-bar{height:2px;">>,
        "stylesheet should include ExDoc-like page navigation progress styling"
    ),
    assert_contains(
        HtmlRuntime,
        <<"var selector=\".content a:not([data-no-tooltip=\\\"\\\"])\";">>,
        "combined HTML runtime should attach tooltips to eligible content links"
    ),
    assert_contains(
        HtmlRuntime,
        <<"settings().tooltips===false">>,
        "combined HTML runtime should respect persisted tooltip settings"
    ),
    assert_contains(
        HtmlRuntime,
        <<"next.search=\"?hint=true\";">>,
        "combined HTML runtime should request local tooltip hint pages"
    ),
    assert_contains(
        HtmlRuntime,
        <<"(?:-[^#]+)?$/.test(target.hash)">>,
        "combined HTML runtime should treat API child-section hashes as hintable"
    ),
    assert_contains(
        HtmlRuntime,
        <<"window.parent.postMessage({href:window.location.href,">>,
        "combined HTML runtime should post extracted hints to the parent page"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function extractDetailHint(element)">>,
        "combined HTML runtime should extract API detail hints"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function extractSectionHint(element)">>,
        "combined HTML runtime should extract API child-section hints"
    ),
    assert_contains(
        HtmlRuntime,
        <<"window.addEventListener(\"exdoc:loaded\",init);">>,
        "combined HTML runtime should reattach tooltip handlers after dynamic content loads"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function extractModuleHint()">>,
        "combined HTML runtime should extract module hints"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initCopyButtons()">>,
        "combined HTML runtime should initialize code-block copy buttons"
    ),
    assert_contains(
        HtmlRuntime,
        <<"if(!(\"clipboard\" in navigator)){return;}">>,
        "combined HTML runtime should only add copy buttons when clipboard is available"
    ),
    assert_contains(
        HtmlRuntime,
        <<"code.tagName.toLowerCase()===\"code\"&&!pre.querySelector(\".copy-button\")">>,
        "combined HTML runtime should avoid duplicate copy buttons"
    ),
    assert_contains(
        HtmlRuntime,
        <<"navigator.clipboard.writeText(copyText(pre));">>,
        "combined HTML runtime should copy rendered code text"
    ),
    assert_contains(
        HtmlRuntime,
        <<"element.classList.contains(\"unselectable\")&&element.textContent===\"$ \"">>,
        "combined HTML runtime should filter shell prompts from copied code"
    ),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "copy-*.js"]))),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "swup-*.js"]))),
    ?assertEqual(
        nomatch,
        binary:match(ReadmeHtml, <<"copy-button">>),
        "copy buttons should be injected by the runtime instead of static page HTML"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ReadmeHtml, <<"copy-markdown">>),
        "pages should not emit copy-markdown links without generated Markdown output files"
    ),
    assert_contains(
        Stylesheet,
        <<"resize:horizontal;">>,
        "stylesheet should expose the browser sidebar resize affordance"
    ),
    assert_contains(
        Stylesheet,
        <<".sidebar-button{position:fixed;top:.75rem;left:calc(var(--sidebarWidth) - 2.1rem);">>,
        "stylesheet should position the sidebar button from the dynamic width"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<button id=\"sidebar-menu\" class=\"sidebar-button sidebar-toggle\" aria-label=\"toggle sidebar\" ",
            "aria-controls=\"sidebar\" aria-expanded=\"false\"><i class=\"ri-menu-line ri-lg\" "
        >>,
        "sidebar button should expose the ExDoc-style icon shell and expanded state"
    ),
    assert_contains(
        ModuleHtml,
        <<"<button class=\"icon-settings display-settings\" type=\"button\" aria-label=\"Settings\">",
            "<i class=\"ri-settings-3-line\" aria-hidden=\"true\"></i>">>,
        "settings button should expose the ExDoc-style icon shell"
    ).

-spec test_self_docs_writes_current_sidebar_navigation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_writes_current_sidebar_navigation(Config) ->
    {Root, OutputDir} = fixture_project(Config, [markdown_doc_fixture, markdown_doc_nested_fixture]),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    NestedModulePath = filename:join(OutputDir, "markdown_doc_nested_fixture.html"),
    ApiPath = filename:join(OutputDir, "api-reference.html"),
    SidebarDataPath = hashed_asset_path(OutputDir, "sidebar_items", ".js"),
    HtmlRuntimePath = hashed_asset_path(OutputDir, "html", ".js"),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    {ok, NestedModuleHtml} = file:read_file(NestedModulePath),
    {ok, ApiHtml} = file:read_file(ApiPath),
    {ok, SidebarData} = file:read_file(SidebarDataPath),
    {ok, HtmlRuntime} = file:read_file(HtmlRuntimePath),
    assert_contains(
        ModuleHtml,
        <<
            "<nav id=\"sidebar\" class=\"sidebar\" aria-label=\"Documentation\" ",
            "data-current-id=\"markdown_doc_fixture\" data-current-ref=\"markdown_doc_fixture.html\">"
        >>,
        "module pages should expose the current page to the sidebar runtime"
    ),
    assert_contains(
        ModuleHtml,
        <<"<ul id=\"sidebar-list-nav\" class=\"sidebar-list-nav\" role=\"tablist\" data-extras=\"\"></ul>">>,
        "module pages should render an ExDoc-shaped runtime sidebar tab shell"
    ),
    assert_contains(
        ModuleHtml,
        <<"<div id=\"sidebar-list-content\" class=\"sidebar-scroll\"></div>">>,
        "module pages should leave visible sidebar links for the runtime to fill"
    ),
    assert_contains(
        HtmlRuntime,
        <<"link.setAttribute(\"aria-current\",\"page\");">>,
        "combined HTML runtime should mark the active page link"
    ),
    assert_contains(
        HtmlRuntime,
        <<"var list=makeEl(\"ul\",\"sidebar-sublist sidebar-local\");">>,
        "combined HTML runtime should expand current pages with local navigation"
    ),
    assert_contains(
        HtmlRuntime,
        <<"link.setAttribute(\"translate\",\"no\");">>,
        "combined HTML runtime should preserve translate markers for API links"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"summary\"">>,
        "sidebar data should include the summary section"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"types\"">>,
        "sidebar data should include the type section"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"t:public_type/0\"">>,
        "sidebar data should include public type anchors"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"functions\"">>,
        "sidebar data should include the function section"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"documented/1\"">>,
        "sidebar data should include public function anchors"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<li class=\"sidebar-listItem current\">">>),
        "current sidebar entries should be runtime-rendered, not duplicated in page HTML"
    ),
    assert_contains(
        NestedModuleHtml,
        <<"data-current-id=\"markdown_doc_nested_fixture\" data-current-ref=\"markdown_doc_nested_fixture.html\"">>,
        "the current-page marker should follow the rendered module shell"
    ),
    assert_contains(
        ApiHtml,
        <<"data-current-id=\"api-reference\" data-current-ref=\"api-reference.html\"">>,
        "API Reference should expose its current page to the sidebar runtime"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"Modules\",\"anchor\":\"modules\"">>,
        "API Reference should expose its Modules section in sidebar data"
    ).

-spec test_self_docs_writes_navigation_and_source_links(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_self_docs_writes_navigation_and_source_links(Config) ->
    {Root, OutputDir} = fixture_project(Config),
    {ok, _Pages} = markdown_doc:generate(Root, OutputDir, #{modules => [markdown_doc_fixture]}),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    ModulePath = filename:join(OutputDir, "markdown_doc_fixture.html"),
    HtmlRuntimePath = hashed_asset_path(OutputDir, "html", ".js"),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    HtmlRuntimeHref = asset_href(HtmlRuntimePath),
    assert_contains(ReadmeHtml, <<"<title>README - markdown v1.0.0</title>">>, "should use a stable page title"),
    assert_contains(
        ReadmeHtml,
        <<"<div class=\"body-wrapper\">">>,
        "should wrap pages in the documentation shell"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<nav id=\"sidebar\" class=\"sidebar\" aria-label=\"Documentation\" ",
            "data-current-id=\"readme\" data-current-ref=\"readme.html\">"
        >>,
        "should add ExDoc-like sidebar navigation"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"index.html\" class=\"sidebar-projectName\" translate=\"no\">markdown</a>">>,
        "should show the project name in the sidebar"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<div class=\"top-search\">">>,
        "should add the top search row shell"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<main class=\"content page-extra\" id=\"main\" data-type=\"extras\">">>,
        "extras should use the ExDoc extra page class"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<div id=\"content\" class=\"content-inner\">">>,
        "should constrain page content inside the ExDoc content wrapper"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<div class=\"heading-with-actions top-heading\">">>,
        "should place source actions beside the top heading"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"", HtmlRuntimeHref/bytes, "\"></script>">>,
        "should load sidebar navigation from the combined HTML runtime asset"
    ),
    assert_contains(
        ReadmeHtml,
        <<
            "<a href=\"https://example.invalid/markdown/blob/v1.0.0/README.md\" ",
            "title=\"View Source\" class=\"icon-action\" rel=\"help\" aria-label=\"View Source\">",
            "<i class=\"ri-code-s-slash-line\" aria-hidden=\"true\"></i>"
        >>,
        "should link extras to their source file with the version tag"
    ),
    assert_contains(
        ModuleHtml,
        <<"<title>markdown_doc_fixture - markdown v1.0.0</title>">>,
        "should use the module name as the module page title"
    ),
    assert_contains(
        ModuleHtml,
        <<"<main class=\"content page-module\" id=\"main\" data-type=\"modules\">">>,
        "modules should use the ExDoc module page class"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "<a href=\"https://example.invalid/markdown/blob/v1.0.0/apps/markdown/src/markdown_doc_fixture.erl#L1\" ",
            "title=\"View Source\" class=\"icon-action\" rel=\"help\" aria-label=\"View Source\">",
            "<i class=\"ri-code-s-slash-line\" aria-hidden=\"true\"></i>"
        >>,
        "should link modules to their source line with the version tag"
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
    ?assertNotEqual(
        nomatch,
        binary:match(ReadmeHtml, <<"<strong>self-rendered</strong>">>),
        "should render README markdown through markdown:to_html_with_options/2"
    ),
    ?assertNotEqual(
        nomatch,
        binary:match(IndexHtml, <<"<strong>self-rendered</strong>">>),
        "should render the configured main extra at index.html"
    ),
    ?assertNotEqual(
        nomatch,
        binary:match(ModuleHtml, <<"<code>module</code>">>),
        "should render module -moduledoc markdown through markdown:to_html_with_options/2"
    ),
    ?assert(lists:any(fun(#{output := Output}) -> Output =:= ModulePath end, Pages)).

-spec test_rebar3_markdown_doc_command_generates_docs(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_rebar3_markdown_doc_command_generates_docs(Config) ->
    Root = project_root(),
    PrivDir = proplists:get_value(priv_dir, Config),
    Suffix = integer_to_list(erlang:unique_integer([positive])),
    OutputDir = filename:join(PrivDir, "provider-docs-" ++ Suffix),
    {Status, Output} = run_command("rebar3 markdown_doc --output " ++ shell_quote(OutputDir), Root),
    ?assertEqual(0, Status, binary_to_list(Output)),
    ReadmePath = filename:join(OutputDir, "readme.html"),
    IndexPath = filename:join(OutputDir, "index.html"),
    ModulePath = filename:join(OutputDir, "markdown_doc.html"),
    MarkdownPath = filename:join(OutputDir, "markdown.html"),
    OptionsPath = filename:join(OutputDir, "markdown_options.html"),
    ExtensionPath = filename:join(OutputDir, "markdown_extension.html"),
    ConstructPath = filename:join(OutputDir, "markdown_construct_attention.html"),
    HtmlPath = filename:join(OutputDir, "markdown_html.html"),
    MdastPath = filename:join(OutputDir, "markdown_mdast_blockquote.html"),
    ApiPath = filename:join(OutputDir, "api-reference.html"),
    NotFoundPath = filename:join(OutputDir, "404.html"),
    SearchPath = filename:join(OutputDir, "search.html"),
    EpubPath = filename:join(OutputDir, "markdown.epub"),
    StylesheetPath = hashed_asset_path(OutputDir, "html-erlang", ".css"),
    LatoLatin400Path = hashed_asset_path(OutputDir, "lato-latin-400-normal", ".woff2"),
    LatoLatinExt400Path = hashed_asset_path(OutputDir, "lato-latin-ext-400-normal", ".woff2"),
    LatoLatin700Path = hashed_asset_path(OutputDir, "lato-latin-700-normal", ".woff2"),
    LatoLatinExt700Path = hashed_asset_path(OutputDir, "lato-latin-ext-700-normal", ".woff2"),
    RemixIconPath = hashed_asset_path(OutputDir, "remixicon", ".woff2"),
    SearchDataPath = hashed_asset_path(OutputDir, "search_data", ".js"),
    SidebarDataPath = hashed_asset_path(OutputDir, "sidebar_items", ".js"),
    HtmlRuntimePath = hashed_asset_path(OutputDir, "html", ".js"),
    CodeOfConductPath = filename:join(OutputDir, "code_of_conduct.html"),
    OldCodeOfConductPath = filename:join(OutputDir, "code-of-conduct.html"),
    ?assert(filelib:is_file(ReadmePath), binary_to_list(Output)),
    ?assert(filelib:is_file(IndexPath), binary_to_list(Output)),
    ?assert(filelib:is_file(ModulePath), binary_to_list(Output)),
    ?assert(filelib:is_file(MarkdownPath), binary_to_list(Output)),
    ?assert(filelib:is_file(OptionsPath), binary_to_list(Output)),
    ?assert(filelib:is_file(ExtensionPath), binary_to_list(Output)),
    ?assert(filelib:is_file(ConstructPath), binary_to_list(Output)),
    ?assert(filelib:is_file(HtmlPath), binary_to_list(Output)),
    ?assert(filelib:is_file(MdastPath), binary_to_list(Output)),
    ?assert(filelib:is_file(ApiPath), binary_to_list(Output)),
    ?assert(filelib:is_file(NotFoundPath), binary_to_list(Output)),
    ?assert(filelib:is_file(SearchPath), binary_to_list(Output)),
    ?assert(filelib:is_file(EpubPath), binary_to_list(Output)),
    ?assert(filelib:is_file(StylesheetPath), binary_to_list(Output)),
    ?assert(filelib:is_file(LatoLatin400Path), binary_to_list(Output)),
    ?assert(filelib:is_file(LatoLatinExt400Path), binary_to_list(Output)),
    ?assert(filelib:is_file(LatoLatin700Path), binary_to_list(Output)),
    ?assert(filelib:is_file(LatoLatinExt700Path), binary_to_list(Output)),
    ?assert(filelib:is_file(RemixIconPath), binary_to_list(Output)),
    ?assert(filelib:is_file(SearchDataPath), binary_to_list(Output)),
    ?assert(filelib:is_file(SidebarDataPath), binary_to_list(Output)),
    ?assert(filelib:is_file(HtmlRuntimePath), binary_to_list(Output)),
    ?assert(filelib:is_file(CodeOfConductPath), binary_to_list(Output)),
    ?assertNot(filelib:is_file(OldCodeOfConductPath)),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "copy-*.js"]))),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "swup-*.js"]))),
    {ok, ReadmeHtml} = file:read_file(ReadmePath),
    {ok, ModuleHtml} = file:read_file(ModulePath),
    {ok, MarkdownHtml} = file:read_file(MarkdownPath),
    {ok, OptionsHtml} = file:read_file(OptionsPath),
    {ok, ExtensionHtml} = file:read_file(ExtensionPath),
    {ok, ApiHtml} = file:read_file(ApiPath),
    {ok, NotFoundHtml} = file:read_file(NotFoundPath),
    {ok, SearchHtml} = file:read_file(SearchPath),
    {ok, Stylesheet} = file:read_file(StylesheetPath),
    {ok, SearchData} = file:read_file(SearchDataPath),
    {ok, SidebarData} = file:read_file(SidebarDataPath),
    {ok, HtmlRuntime} = file:read_file(HtmlRuntimePath),
    StylesheetHref = asset_href(StylesheetPath),
    LatoLatin400Name = list_to_binary(filename:basename(LatoLatin400Path)),
    LatoLatinExt400Name = list_to_binary(filename:basename(LatoLatinExt400Path)),
    LatoLatin700Name = list_to_binary(filename:basename(LatoLatin700Path)),
    LatoLatinExt700Name = list_to_binary(filename:basename(LatoLatinExt700Path)),
    RemixIconName = list_to_binary(filename:basename(RemixIconPath)),
    SearchDataHref = asset_href(SearchDataPath),
    SidebarDataHref = asset_href(SidebarDataPath),
    HtmlRuntimeHref = asset_href(HtmlRuntimePath),
    assert_contains(Output, <<"Generated 176 documentation pages">>, "provider should report generated page count"),
    assert_contains(
        ReadmeHtml,
        <<
            "<nav id=\"sidebar\" class=\"sidebar\" aria-label=\"Documentation\" ",
            "data-current-id=\"readme\" data-current-ref=\"readme.html\">"
        >>,
        "provider command should generate navigable HTML"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<link rel=\"stylesheet\" href=\"", StylesheetHref/bytes, "\">">>,
        "provider pages should load the generated stylesheet asset"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<footer class=\"footer\">">>,
        "provider pages should include the documentation footer"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://hex.pm/packages/markdown/1.0.0\" class=\"footer-hex-package\">Hex Package</a>">>,
        "provider footer should link to the package release"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://preview.hex.pm/preview/markdown/1.0.0\">Hex Preview</a>">>,
        "provider footer should link to the package preview"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"https://preview.hex.pm/preview/markdown/1.0.0/show/../../README.md\">current file</a>">>,
        "provider extra-page footers should link to the package preview current file"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<button class=\"a-main footer-button display-quick-switch\" title=\"Search HexDocs packages\">",
            "Search HexDocs</button>">>,
        "provider footer should expose the quick-switch entry point"
    ),
    assert_contains(
        ReadmeHtml,
        <<"Built using <span translate=\"no\">markdown_doc</span> for the ">>,
        "provider footer should keep built-with text truthful"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<a href=\"markdown.epub\" title=\"ePub version\">Download ePub version</a>">>,
        "provider footer should link to the generated ePub file"
    ),
    ?assertEqual(
        nomatch,
        binary:match(ReadmeHtml, <<"copy-markdown">>),
        "provider pages should not emit copy-markdown links without generated Markdown output files"
    ),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "html-erlang.css"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "search_data.js"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "sidebar_items.js"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "search.js"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "sidebar.js"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "html.js"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "lato-latin-400-normal.woff2"]))),
    ?assertNot(filelib:is_file(filename:join([OutputDir, "dist", "remixicon.woff2"]))),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"", SidebarDataHref/bytes, "\"></script>">>,
        "provider pages should load the hashed sidebar data asset"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"docs_config.js\"></script>">>,
        "provider pages should keep ExDoc's optional docs_config.js hook"
    ),
    assert_order(
        ReadmeHtml,
        <<"<script defer src=\"", SidebarDataHref/bytes, "\"></script>">>,
        <<"<script defer src=\"docs_config.js\"></script>">>,
        "provider pages should load sidebar data before the docs_config hook"
    ),
    assert_order(
        ReadmeHtml,
        <<"<script defer src=\"docs_config.js\"></script>">>,
        <<"<script defer src=\"", HtmlRuntimeHref/bytes, "\"></script>">>,
        "provider pages should load the combined HTML runtime after the docs_config hook"
    ),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "search-*.js"]))),
    ?assertEqual([], filelib:wildcard(filename:join([OutputDir, "dist", "sidebar-*.js"]))),
    ?assertNot(filelib:is_file(filename:join(OutputDir, "docs_config.js"))),
    ?assertEqual(nomatch, binary:match(ReadmeHtml, <<"<style>">>), "provider pages should not inline stylesheet CSS"),
    assert_contains(
        Stylesheet,
        <<"--sidebarWidth:16rem">>,
        "provider stylesheet should retain sidebar width variables"
    ),
    assert_contains(
        Stylesheet,
        <<"--sansFontFamily:\"Lato\",system-ui">>,
        "provider stylesheet should prefer the vendored Lato font"
    ),
    assert_contains(
        Stylesheet,
        <<"font-family:var(--sansFontFamily)">>,
        "provider stylesheet should use the documentation sans font variable"
    ),
    assert_contains(
        Stylesheet,
        <<"body.dark{--bg:">>,
        "provider stylesheet should retain dark-mode variables"
    ),
    assert_contains(
        Stylesheet,
        <<".top-search{position:sticky;">>,
        "provider stylesheet should retain top search layout"
    ),
    assert_contains(
        Stylesheet,
        <<".autocomplete{display:none;">>,
        "provider stylesheet should retain autocomplete layout"
    ),
    assert_contains(
        Stylesheet,
        <<".content-inner .footer{margin:4em auto 1em;text-align:center;">>,
        "provider stylesheet should include the footer layout"
    ),
    assert_contains(
        Stylesheet,
        <<".modal{animation-duration:.15s;">>,
        "provider stylesheet should include quick-switch modal layout"
    ),
    assert_contains(
        Stylesheet,
        <<"#quick-switch-modal-body{width:100%;position:relative}">>,
        "provider stylesheet should include quick-switch body layout"
    ),
    assert_contains(
        Stylesheet,
        <<"#settings-modal-content{margin-top:10px}">>,
        "provider stylesheet should include settings modal body layout"
    ),
    assert_contains(
        Stylesheet,
        <<"#keyboard-shortcuts-content dl.shortcut-row{display:flex;">>,
        "provider stylesheet should include keyboard shortcut row layout"
    ),
    assert_contains(
        Stylesheet,
        <<".swup-progress-bar{height:2px;">>,
        "provider stylesheet should include page navigation progress styling"
    ),
    assert_contains(
        Stylesheet,
        <<".tooltip{box-shadow:0 0 10px">>,
        "provider stylesheet should include tooltip layout"
    ),
    assert_contains(
        Stylesheet,
        <<".tooltip .tooltip-body .version-info{float:right;">>,
        "provider stylesheet should include tooltip version layout"
    ),
    assert_contains(
        Stylesheet,
        <<".makeup .nc{color:var(--token-module)}">>,
        "provider stylesheet should retain Makeup token colors"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatin400Name/bytes, ") format(\"woff2\")">>,
        "provider stylesheet should reference the hashed Lato latin regular asset"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatinExt400Name/bytes, ") format(\"woff2\")">>,
        "provider stylesheet should reference the hashed Lato latin-ext regular asset"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatin700Name/bytes, ") format(\"woff2\")">>,
        "provider stylesheet should reference the hashed Lato latin bold asset"
    ),
    assert_contains(
        Stylesheet,
        <<"url(./", LatoLatinExt700Name/bytes, ") format(\"woff2\")">>,
        "provider stylesheet should reference the hashed Lato latin-ext bold asset"
    ),
    assert_contains(
        Stylesheet,
        <<"@font-face{font-family:remixicon;src:url(./", RemixIconName/bytes, ") format(\"woff2\")">>,
        "provider stylesheet should reference the hashed Remix Icon asset"
    ),
    assert_contains(
        Stylesheet,
        <<"[class^=ri-],[class*=\" ri-\"],.remix-icon{font-family:remixicon">>,
        "provider stylesheet should use the Remix icon font for ri-* classes"
    ),
    assert_contains(
        Stylesheet,
        <<".ri-code-s-slash-line:before{content:var(--icon-code-s-slash-line)}">>,
        "provider stylesheet should use Remix icon variables for source actions"
    ),
    assert_contains(
        Stylesheet,
        <<".copy-button{display:flex;opacity:0;position:absolute;top:7px;right:8px;">>,
        "provider stylesheet should include code-block copy button layout"
    ),
    assert_contains(
        Stylesheet,
        <<".copy-button.clicked{color:var(--success)}">>,
        "provider stylesheet should include the clicked copy-button state"
    ),
    ?assertEqual(
        nomatch,
        binary:match(Stylesheet, <<".ri-link-m::before{content:\"#\"}">>),
        "provider stylesheet should not keep temporary Remix text fallbacks"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"", HtmlRuntimeHref/bytes, "\"></script>">>,
        "provider pages should load the combined HTML runtime asset"
    ),
    assert_contains(
        ApiHtml,
        <<"<div class=\"summary-signature\"><a href=\"markdown_construct_attention.html\" translate=\"no\">",
            "markdown_construct_attention</a></div>">>,
        "provider API Reference should include discovered source modules"
    ),
    assert_contains(
        ApiHtml,
        <<"<div class=\"summary-signature\"><a href=\"markdown_mdast_blockquote.html\" translate=\"no\">",
            "markdown_mdast_blockquote</a></div>">>,
        "provider API Reference should include mdast source modules"
    ),
    assert_contains(
        NotFoundHtml,
        <<"<a href=\"api-reference.html\">API Reference</a>">>,
        "provider 404 page should link to API Reference"
    ),
    ?assertEqual(
        nomatch,
        binary:match(NotFoundHtml, <<"class=\"icon-action\"">>),
        "provider 404 should not expose source"
    ),
    assert_contains(
        SearchHtml,
        <<"<script src=\"", SearchDataHref/bytes, "\"></script>">>,
        "provider search page should load external search data"
    ),
    assert_contains(
        ReadmeHtml,
        <<"<script defer src=\"", HtmlRuntimeHref/bytes, "\"></script>">>,
        "provider pages should load the combined HTML runtime asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"script.src=\"", SearchDataHref/bytes, "\";">>,
        "provider combined HTML runtime should lazy-load the hashed search data asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function renderSearchPage()">>,
        "provider should emit the browser search-page runtime in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initQuickSwitch()">>,
        "provider should emit quick-switch runtime in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function scheduleLiveResults(query)">>,
        "provider quick-switch runtime should debounce live package lookup"
    ),
    assert_contains(
        HtmlRuntime,
        <<"fetch(HEX_SEARCH_ENDPOINT+encodeURIComponent(query)+\"*\")">>,
        "provider quick-switch runtime should fetch live package results"
    ),
    assert_contains(
        HtmlRuntime,
        <<".filter(docsPublished)">>,
        "provider quick-switch runtime should keep only packages with docs"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initSettingsModal()">>,
        "provider should emit settings modal runtime in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initCopyButtons()">>,
        "provider should emit copy-button runtime in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"navigator.clipboard.writeText(copyText(pre));">>,
        "provider copy-button runtime should write rendered code to the clipboard"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function validHintTarget(href)">>,
        "provider should emit local tooltip target validation in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"(?:-[^#]+)?$/.test(target.hash)">>,
        "provider tooltip target validation should allow API child-section hashes"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function maybePostHint()">>,
        "provider should emit tooltip hint-page extraction in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function extractSectionHint(element)">>,
        "provider should emit API child-section tooltip extraction"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function notifyLoaded()">>,
        "provider search runtime should notify dynamic content loads"
    ),
    assert_contains(
        HtmlRuntime,
        <<"settings().tooltips===false">>,
        "provider tooltip runtime should respect the persisted settings checkbox"
    ),
    assert_contains(
        HtmlRuntime,
        <<"id=\\\"modal-keyboard-shortcuts-tab\\\"">>,
        "provider settings modal should include the keyboard shortcuts tab"
    ),
    assert_contains(
        HtmlRuntime,
        <<"https://www.erlang.org/doc/apps/">>,
        "provider quick switch should know OTP documentation targets"
    ),
    assert_contains(
        HtmlRuntime,
        <<"https://hexdocs.pm/">>,
        "provider quick switch should know package documentation targets"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function initSwupNavigation()">>,
        "provider should emit same-origin page navigation in the combined asset"
    ),
    assert_contains(
        HtmlRuntime,
        <<"window.location.protocol!==\"file:\"">>,
        "provider page navigation should stay disabled on file protocol"
    ),
    assert_contains(
        HtmlRuntime,
        <<"current.replaceWith(document.importNode(next,true));">>,
        "provider page navigation should replace the main content"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function emitLoaded(){window.dispatchEvent(new Event(\"exdoc:loaded\"));}">>,
        "provider page navigation should notify dynamic-content listeners"
    ),
    assert_contains(
        HtmlRuntime,
        <<"history.pushState({markdownDocSwup:true}">>,
        "provider page navigation should update browser history"
    ),
    assert_contains(
        HtmlRuntime,
        <<"updateSidebar(doc);">>,
        "provider page navigation should refresh sidebar state"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function stemTerm(term)">>,
        "provider combined HTML runtime should stem search terms"
    ),
    assert_contains(
        SearchData,
        <<"generated documentation">>,
        "provider search should index full extra-page text for license search matches"
    ),
    assert_contains(
        SearchData,
        <<"Apache License\\n                           Version 2.0, January 2004">>,
        "provider search should preserve license indentation in source-backed search data"
    ),
    assert_contains(
        SearchData,
        <<"Generate static documentation for this project into `OutputDir`.">>,
        "provider search should preserve source Markdown markers in API docs"
    ),
    assert_contains(
        SearchData,
        <<"Run `make self-docs` to generate static documentation">>,
        "provider search should preserve source Markdown markers in extra sections"
    ),
    assert_contains(
        SearchData,
        <<"Autolink forms with the following BNF\\n( see construct documentation for character groups ):">>,
        "provider search should strip source HTML tags outside fenced code"
    ),
    ?assertEqual(
        nomatch,
        binary:match(SearchData, <<"\\u003Csmall\\u003Esee construct">>),
        "provider search should not preserve raw source HTML tags in excerpts"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function scoreItem(item,queryTerms,query)">>,
        "provider combined HTML runtime should score search results"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function docScoreNormalizer(item)">>,
        "provider combined HTML runtime should length-normalize documentation field scores"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function termCount(value,term)">>,
        "provider combined HTML runtime should consider repeated stemmed documentation matches"
    ),
    assert_contains(
        HtmlRuntime,
        <<"row.className=\"result\"">>,
        "provider combined HTML runtime should render ExDoc-like search result rows"
    ),
    assert_contains(
        HtmlRuntime,
        <<"excerpt.className=\"result-elem\"">>,
        "provider combined HTML runtime should render highlighted search excerpts"
    ),
    assert_contains(
        HtmlRuntime,
        <<"paragraph.push(line);">>,
        "provider combined HTML runtime should preserve source indentation in search excerpts"
    ),
    ?assertEqual(
        nomatch,
        binary:match(HtmlRuntime, <<"paragraph.push(line.trim())">>),
        "provider combined HTML runtime should not strip meaningful leading spaces from excerpt lines"
    ),
    assert_contains(
        Stylesheet,
        <<"#search .result-id{font-size:1.4em;">>,
        "provider stylesheet should include ExDoc-like result heading layout"
    ),
    assert_contains(
        HtmlRuntime,
        <<"function renderSidebar()">>,
        "provider should emit the browser sidebar runtime in the combined asset"
    ),
    assert_contains(
        SearchData,
        <<"{\"type\":\"module\",\"title\":\"markdown_html\"">>,
        "provider search should include discovered source modules"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown_doc.html#generate/2\"">>,
        "provider search should deep-link function results to ExDoc-style anchors"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"readme.html#documentation\"">>,
        "provider search should include extra page section entries"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown_construct_autolink.html#module-html\"">>,
        "provider search should include module documentation section entries"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown.html#to_html/1-examples\"">>,
        "provider search should include API child-section entries"
    ),
    assert_contains(
        MarkdownHtml,
        <<"<h2 id=\"to_html/1-examples\" class=\"section-heading\">">>,
        "provider API child-section anchors should match search refs"
    ),
    assert_contains(
        ExtensionHtml,
        <<"<section id=\"callbacks\" class=\"details-list\">">>,
        "provider behaviour modules should render callback sections"
    ),
    assert_contains(
        ExtensionHtml,
        <<"<section class=\"detail\" id=\"c:id/0\">">>,
        "provider callback details should expose ExDoc-style anchors"
    ),
    assert_contains(
        SearchData,
        <<"{\"type\":\"behaviour\",\"title\":\"markdown_extension\"">>,
        "provider search should classify behaviour modules"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"callback\",\"title\":\"markdown_extension.id/0\"">>,
        "provider search should include callback entries"
    ),
    assert_contains(
        SearchData,
        <<"\"type\":\"opaque\",\"title\":\"markdown_extension_html.context/0\"">>,
        "provider search should classify opaque types"
    ),
    assert_contains(
        SearchData,
        <<"\"ref\":\"markdown_doc.html#t:doc_config/0\"">>,
        "provider search should deep-link type results to ExDoc-style anchors"
    ),
    assert_contains(
        SidebarData,
        <<"sidebarNodes={\"modules\":[">>,
        "provider should emit external sidebar nodes"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"markdown_doc\"">>,
        "provider sidebar data should include module nodes"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"markdown_construct_attention\"">>,
        "provider sidebar data should include discovered nested source modules"
    ),
    assert_contains(
        SidebarData,
        <<"\"id\":\"readme\"">>,
        "provider sidebar data should include extra nodes"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"summary\"">>,
        "provider sidebar data should include module section anchors"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"generate/2\"">>,
        "provider sidebar data should include function anchors"
    ),
    assert_contains(
        SidebarData,
        <<"\"anchor\":\"t:doc_config/0\"">>,
        "provider sidebar data should include type anchors"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "https://github.com/WhatsApp/erlang-markdown/blob/v1.0.0/apps/markdown/src/",
            "markdown_doc.erl#L24"
        >>,
        "provider module heading should link to the source module line"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "https://github.com/WhatsApp/erlang-markdown/blob/v1.0.0/apps/markdown/src/",
            "markdown_doc.erl#L44"
        >>,
        "provider type details should link to the source type line"
    ),
    assert_contains(
        ModuleHtml,
        <<
            "https://github.com/WhatsApp/erlang-markdown/blob/v1.0.0/apps/markdown/src/",
            "markdown_doc.erl#L197"
        >>,
        "provider function details should link to the source function line"
    ),
    assert_contains(
        OptionsHtml,
        <<
            "https://github.com/WhatsApp/erlang-markdown/blob/v1.0.0/apps/markdown/src/",
            "markdown_options.erl#L86"
        >>,
        "provider should link type details on other modules to their source lines"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"t:page_kind/0\">">>,
        "provider should render helper types reachable from exported type declarations"
    ),
    assert_contains(
        ModuleHtml,
        <<"<pre translate=\"no\"><span class=\"attribute\">-type</span> page_kind() :: ",
            "api_reference | extra | index | module | not_found | search.</pre>">>,
        "provider should keep simple helper unions compact"
    ),
    assert_contains(
        ModuleHtml,
        <<"<section class=\"detail\" id=\"t:result/1\">">>,
        "provider should render helper types reachable from public function specs"
    ),
    assert_contains(
        ModuleHtml,
        <<"<a href=\"#t:result/1\">result</a>(">>,
        "provider should link public specs to rendered helper types"
    ),
    assert_contains(
        ModuleHtml,
        <<"<span class=\"attribute\">-spec</span> generate(ProjectRoot, OutputDir) -> ",
            "<a href=\"#t:result/1\">result</a>([<a href=\"#t:page/0\">page</a>()])\n",
            "                  when ProjectRoot :: ">>,
        "provider should keep generate/2 when clauses compact"
    ),
    assert_contains(
        OptionsHtml,
        <<"#markdown_options{parse :: <a href=\"markdown_parse_options.html#t:t/0\">",
            "markdown_parse_options:t</a>(),\n                            compile :: ",
            "<a href=\"markdown_compile_options.html#t:t/0\">markdown_compile_options:t</a>()}">>,
        "provider should expand record-backed type declarations with ExDoc-like field alignment"
    ).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec assert_contains(Haystack, Needle, Comment) -> ok when
    Haystack :: binary(), Needle :: binary(), Comment :: string().
assert_contains(Haystack, Needle, Comment) ->
    ?assertNotEqual(nomatch, binary:match(Haystack, Needle), Comment).

%% @private
-spec assert_order(Haystack, Earlier, Later, Comment) -> ok when
    Haystack :: binary(), Earlier :: binary(), Later :: binary(), Comment :: string().
assert_order(Haystack, Earlier, Later, Comment) ->
    {EarlierAt, _} = binary:match(Haystack, Earlier),
    {LaterAt, _} = binary:match(Haystack, Later),
    ?assert(EarlierAt < LaterAt, Comment).

%% @private
-spec zip_files(Entries) -> Files when Entries :: [dynamic()], Files :: [dynamic()].
zip_files(Entries) ->
    [Entry || Entry <- Entries, element(1, Entry) =:= zip_file].

%% @private
-spec zip_file_names(Files) -> Names when Files :: [dynamic()], Names :: [string()].
zip_file_names(Files) ->
    [Name || {zip_file, Name, _Info, _Comment, _Offset, _CompressedSize} <- Files].

%% @private
-spec zip_file_entry(Name, Files) -> Entry when Name :: string(), Files :: [dynamic()], Entry :: dynamic().
zip_file_entry(Name, Files) ->
    lists:keyfind(Name, 2, Files).

%% @private
-spec zip_file_size(Entry) -> Size when Entry :: dynamic(), Size :: non_neg_integer().
zip_file_size({zip_file, _Name, Info, _Comment, _Offset, _CompressedSize}) ->
    element(2, Info).

%% @private
-spec zip_file_compressed_size(Entry) -> Size when Entry :: dynamic(), Size :: non_neg_integer().
zip_file_compressed_size({zip_file, _Name, _Info, _Comment, _Offset, CompressedSize}) ->
    CompressedSize.

%% @private
-spec zip_entry_paths(Names, Prefix, Extension) -> Paths when
    Names :: [string()], Prefix :: string(), Extension :: string(), Paths :: [string()].
zip_entry_paths(Names, Prefix, Extension) ->
    [Name || Name <- Names, lists:prefix(Prefix, Name), filename:extension(Name) =:= Extension].

%% @private
-spec hashed_asset_path(OutputDir, Prefix, Extension) -> Path when
    OutputDir :: file:filename(), Prefix :: string(), Extension :: string(), Path :: file:filename().
hashed_asset_path(OutputDir, Prefix, Extension) ->
    Pattern = filename:join([OutputDir, "dist", Prefix ++ "-*" ++ Extension]),
    case filelib:wildcard(Pattern) of
        [Path] ->
            Path;
        Paths ->
            error({expected_one_hashed_asset, Pattern, Paths})
    end.

%% @private
-spec asset_href(Path) -> Href when Path :: file:filename(), Href :: binary().
asset_href(Path) ->
    list_to_binary(filename:join("dist", filename:basename(Path))).

%% @private
-spec fixture_project(Config) -> {Root, OutputDir} when
    Config :: ct_suite:ct_config(), Root :: file:filename(), OutputDir :: file:filename().
fixture_project(Config) ->
    fixture_project(Config, [markdown_doc_fixture]).

%% @private
-spec fixture_project(Config, Modules) -> {Root, OutputDir} when
    Config :: ct_suite:ct_config(),
    Modules :: [module()],
    Root :: file:filename(),
    OutputDir :: file:filename().
fixture_project(Config, Modules) ->
    PrivDir = proplists:get_value(priv_dir, Config),
    Suffix = integer_to_list(erlang:unique_integer([positive])),
    Root = filename:join(PrivDir, "fixture-" ++ Suffix),
    AppDir = fixture_app_dir(Root),
    SrcDir = fixture_source_dir(Root),
    OutputDir = filename:join(PrivDir, "docs-" ++ Suffix),
    ok = filelib:ensure_dir(filename:join(SrcDir, ".keep")),
    ok = file:write_file(filename:join(Root, "README.md"), readme_fixture()),
    ok = file:write_file(filename:join(AppDir, "rebar.config"), rebar_config_fixture()),
    ok = write_module_fixtures(SrcDir, Modules),
    {Root, OutputDir}.

%% @private
-spec write_module_fixtures(SrcDir, Modules) -> ok when SrcDir :: file:filename(), Modules :: [module()].
write_module_fixtures(SrcDir, [Module | Modules]) ->
    ok = write_module_fixture(SrcDir, Module),
    write_module_fixtures(SrcDir, Modules);
write_module_fixtures(_SrcDir, []) ->
    ok.

%% @private
-spec fixture_app_dir(Root) -> AppDir when Root :: file:filename(), AppDir :: file:filename().
fixture_app_dir(Root) ->
    filename:join([Root, "apps", "markdown"]).

%% @private
-spec fixture_source_dir(Root) -> SourceDir when Root :: file:filename(), SourceDir :: file:filename().
fixture_source_dir(Root) ->
    filename:join([fixture_app_dir(Root), "src"]).

%% @private
-spec fixture_module_path(Root, Module) -> Path when
    Root :: file:filename(), Module :: module(), Path :: file:filename().
fixture_module_path(Root, Module) ->
    module_fixture_path(fixture_source_dir(Root), Module).

%% @private
-spec write_module_fixture(SrcDir, Module) -> ok when SrcDir :: file:filename(), Module :: module().
write_module_fixture(SrcDir, Module) ->
    Path = module_fixture_path(SrcDir, Module),
    ok = filelib:ensure_dir(Path),
    ok = file:write_file(Path, module_fixture(Module)).

%% @private
-spec module_fixture_path(SrcDir, Module) -> Path when
    SrcDir :: file:filename(), Module :: module(), Path :: file:filename().
module_fixture_path(SrcDir, markdown_ial) ->
    filename:join([SrcDir, "mdast", "markdown_ial.erl"]);
module_fixture_path(SrcDir, markdown_doc_nested_fixture) ->
    filename:join([SrcDir, "nested", "markdown_doc_nested_fixture.erl"]);
module_fixture_path(SrcDir, Module) ->
    filename:join(SrcDir, atom_to_list(Module) ++ ".erl").

%% @private
-spec readme_fixture() -> binary().
readme_fixture() ->
    <<
        "# Fixture\n\n",
        "These are **self-rendered** docs.\n\n",
        "```erlang\n",
        "fixture_fun() -> ok.\n",
        "```\n\n",
        "```text\n",
        "plain fallback\n",
        "```\n\n",
        "```erlang\n",
        "broken \"unterminated\n",
        "```\n\n",
        "## Reference\n\n",
        "### Reference\n\n",
        "## Manual{: #manual .topic title=\"Guide\"}\n\n",
        "Use `fixture_fun/0` from [Fixture](readme.html).\n\n",
        "Raw <small>inline</small> source marker.\n\n",
        "```html\n",
        "<span>inside fence</span>\n",
        "```\n"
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
-spec module_fixture(Module) -> binary() when Module :: module().
module_fixture(Module) ->
    ModuleName = atom_to_binary(Module),
    <<
        "-module(",
        ModuleName/bytes,
        ").\n",
        "-moduledoc \"\"\"\n",
        "Fixture `module` docs for `",
        ModuleName/bytes,
        "`.\n\n",
        "```erlang\n",
        ModuleName/bytes,
        ":documented(<<\"ok\">>).\n",
        "```\n\n",
        "## Module Reference\n",
        "\"\"\".\n",
        "-export([documented/1, undocumented/0]).\n",
        "-export_type([public_label/0, public_type/0, record_type/0]).\n",
        "-record(markdown_doc_fixture_options, {\n",
        "    label :: public_label(),\n",
        "    kind :: helper_kind()\n",
        "}).\n",
        "-doc \"\"\"\n",
        "Documented function docs for `Input`.\n",
        "\"\"\".\n",
        (documented_spec(Module))/bytes,
        "documented(Input) -> {ok, Input}.\n",
        "-spec undocumented() -> ok.\n",
        "undocumented() -> ok.\n",
        "-doc \"\"\"\n",
        "private_function docs should not render.\n",
        "\"\"\".\n",
        "-spec private_function() -> private.\n",
        "private_function() -> private.\n",
        "-doc \"\"\"\n",
        "Public label docs.\n",
        "\"\"\".\n",
        "-type public_label() :: binary().\n",
        "-doc \"\"\"\n",
        "Public type docs.\n",
        "\"\"\".\n",
        "-type public_type() :: #{label := public_label(), kind := helper_kind()}.\n",
        "-doc \"\"\"\n",
        "Record type docs.\n",
        "\"\"\".\n",
        "-type record_type() :: #markdown_doc_fixture_options{}.\n",
        "-doc \"\"\"\n",
        "Helper kind docs should render when referenced.\n",
        "\"\"\".\n",
        "-type helper_kind() :: alpha | beta.\n",
        "-doc \"\"\"\n",
        "Helper result docs should render when referenced.\n",
        "\"\"\".\n",
        "-type helper_result() :: {ok, helper_kind()}.\n",
        "-doc \"\"\"\n",
        "private_type docs should not render.\n",
        "\"\"\".\n",
        "-type private_type() :: atom().\n"
    >>.

%% @private
-spec documented_spec(Module) -> Source when Module :: module(), Source :: binary().
documented_spec(markdown_doc_fixture) ->
    <<
        "-spec documented(binary()) -> ",
        "{ok, public_type(), helper_result(), markdown_doc_nested_fixture:public_type()}.\n"
    >>;
documented_spec(_Module) ->
    <<"-spec documented(binary()) -> {ok, public_type()}.\n">>.

%% @private
-spec project_root() -> file:filename().
project_root() ->
    {ok, Cwd} = file:get_cwd(),
    find_project_root(Cwd).

%% @private
-spec find_project_root(Dir) -> file:filename() when Dir :: file:filename().
find_project_root(Dir) ->
    case is_project_root(Dir) of
        true ->
            Dir;
        false ->
            Parent = filename:dirname(Dir),
            case Parent =:= Dir of
                true ->
                    error({project_root_not_found, Dir});
                false ->
                    find_project_root(Parent)
            end
    end.

%% @private
-spec is_project_root(Dir) -> boolean() when Dir :: file:filename().
is_project_root(Dir) ->
    filelib:is_file(filename:join(Dir, "rebar.config")) andalso
        filelib:is_file(filename:join([Dir, "apps", "markdown", "rebar.config"])).

%% @private
-spec run_command(Command, Cwd) -> {Status, Output} when
    Command :: string(), Cwd :: file:filename(), Status :: non_neg_integer(), Output :: binary().
run_command(Command, Cwd) ->
    Port = open_port({spawn, Command}, [
        binary,
        exit_status,
        stderr_to_stdout,
        use_stdio,
        {cd, Cwd}
    ]),
    collect_port(Port, []).

%% @private
-spec collect_port(Port, Acc) -> {Status, Output} when
    Port :: port(), Acc :: [binary()], Status :: non_neg_integer(), Output :: binary().
collect_port(Port, Acc) ->
    receive
        {Port, {data, Data}} ->
            collect_port(Port, [Data | Acc]);
        {Port, {exit_status, Status}} ->
            {Status, iolist_to_binary(lists:reverse(Acc))}
    end.

%% @private
-spec shell_quote(Value) -> string() when Value :: string().
shell_quote(Value) ->
    [$' | shell_quote_chars(Value)] ++ [$'].

%% @private
-spec shell_quote_chars(Value) -> string() when Value :: string().
shell_quote_chars([$' | Rest]) ->
    [$', $\\, $', $' | shell_quote_chars(Rest)];
shell_quote_chars([Char | Rest]) ->
    [Char | shell_quote_chars(Rest)];
shell_quote_chars([]) ->
    [].
