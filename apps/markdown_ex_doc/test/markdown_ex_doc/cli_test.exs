defmodule MarkdownExDoc.CLITest.Hooks do
  @moduledoc false
  # Used by the before_closing_footer_tag MFA test below.
  def render(:html, label), do: ~s(<div class="mfa-hook">#{label}</div>)
  def render(_other, _label), do: ""
end

defmodule MarkdownExDoc.CLITest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_cli_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  test "writes the API reference and an upstream index redirect", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.2.3",
        ebin,
        "--quiet",
        "--output",
        output,
        "-f",
        "html"
      ])
    end)

    index = Path.join(output, "index.html")
    assert File.read!(index) == ~s(<!DOCTYPE html>
<html>
  <head>
    <meta charset="utf-8">
    <title>demo v1.2.3 — Documentation</title>
    <meta http-equiv="refresh" content="0; url=api-reference.html">
    <meta name="generator" content="ExDoc v0.40.4">
  </head>
  <body></body>
</html>
)

    contents = File.read!(Path.join(output, "api-reference.html"))
    assert contents =~ "<title>API Reference — demo v1.2.3</title>"
    assert contents =~ ~s(<meta name="generator" content="ExDoc v0.40.4">)
    assert contents =~ ~s(<meta charset="utf-8">)
    assert contents =~ ~s(<meta name="viewport" content="width=device-width, initial-scale=1.0">)
    assert contents =~ ~s(<link rel="stylesheet" href="dist/html-erlang-)
    assert contents =~ ~s(<script defer src="dist/sidebar_items-)
    assert contents =~ ~s(<script defer src="docs_config.js"></script>)
    assert contents =~ ~s(<div id="top-content">)
    assert contents =~ "API Reference"
    assert contents =~ ~s(class="heading-with-actions top-heading")
    refute contents =~ "markdown-ex-doc-stub"
    refute contents =~ ~s(<meta name="robots" content="noindex">)
    refute File.exists?(Path.join(output, "stub.epub"))
  end

  test "api_reference_noindex applies only to the API index", %{tmp: tmp} do
    ebin = write_chunk(tmp, :demo_module)
    output = Path.join(tmp, "doc")
    config = Path.join(tmp, "docs.config")
    File.write!(config, "{api_reference_noindex, true}.\n")

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.2.3",
        ebin,
        "--quiet",
        "--output",
        output,
        "--config",
        config
      ])
    end)

    assert File.read!(Path.join(output, "api-reference.html")) =~
             ~s(<meta name="robots" content="noindex">)

    refute File.read!(Path.join(output, "demo_module.html")) =~
             ~s(<meta name="robots" content="noindex">)
  end

  test "copies the selected built html asset output", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.2.3",
        ebin,
        "--quiet",
        "--output",
        output,
        "-f",
        "html"
      ])
    end)

    copied_files =
      output
      |> Path.join("dist")
      |> File.ls!()

    copied_asset_files =
      copied_files
      |> Enum.reject(&String.starts_with?(&1, "sidebar_items-"))
      |> Enum.reject(&String.starts_with?(&1, "search_data-"))
      |> Enum.sort()

    assert Enum.any?(copied_asset_files, &String.match?(&1, ~r/^html-[A-Z0-9]+\.js$/))
    assert Enum.any?(copied_asset_files, &String.match?(&1, ~r/^html-erlang-[A-Z0-9]+\.css$/))

    assert Enum.any?(
             copied_asset_files,
             &String.match?(&1, ~r/^lato-latin-400-normal-.*\.woff2$/)
           )

    assert Enum.any?(
             copied_asset_files,
             &String.match?(&1, ~r/^lato-latin-ext-400-normal-.*\.woff2$/)
           )

    assert Enum.any?(copied_asset_files, &String.match?(&1, ~r/^remixicon-.*\.woff2$/))
    refute Enum.any?(copied_asset_files, &String.starts_with?(&1, "html-elixir-"))
    refute Enum.any?(copied_asset_files, &String.starts_with?(&1, "inline_html-"))
    refute Enum.any?(copied_asset_files, &String.starts_with?(&1, "lato-all-"))
    assert Enum.any?(copied_files, &String.match?(&1, ~r/^sidebar_items-[A-F0-9]+\.js$/))
    assert Enum.any?(copied_files, &String.match?(&1, ~r/^search_data-[A-F0-9]+\.js$/))
    # Upstream leaves docs_config.js to the documentation host.
    refute File.exists?(Path.join(output, "docs_config.js"))
    assert File.exists?(Path.join(output, "404.html"))

    # As upstream, .build lists every generated file once, sorted and relative.
    expected =
      ["404.html", "api-reference.html", "index.html", "search.html"] ++
        Enum.map(copied_files, &"dist/#{&1}")

    assert File.read!(Path.join(output, ".build")) ==
             Enum.map_join(Enum.sort(expected), &"#{&1}\n")
  end

  test "merges docs.config file options", %{tmp: tmp} do
    config = Path.join(tmp, "docs.config")
    File.write!(config, ~S({source_url, <<"https://example.test/repo">>}.
{main, <<"readme">>}.
{proglang, erlang}.
))

    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    stderr =
      capture_io(:stderr, fn ->
        MarkdownExDoc.CLIFixture.generate([
          "demo",
          "0.0.1",
          ebin,
          "--quiet",
          "--output",
          output,
          "--config",
          config,
          "-f",
          "html"
        ])
      end)

    # As upstream, index.html only redirects to the configured main page and
    # warns because this project has no readme extra.
    assert stderr =~ "index.html redirects to readme.html, which does not exist"

    assert File.read!(Path.join(output, "index.html")) =~
             ~s(<meta http-equiv="refresh" content="0; url=readme.html">)

    contents = File.read!(Path.join(output, "api-reference.html"))
    assert contents =~ "https://example.test/repo"
    assert contents =~ ~s(href="readme.html" class="sidebar-projectName")
  end

  test "renders module pages from edoc chunks", %{tmp: tmp} do
    ebin = write_chunk(tmp, :demo_module)
    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "0.0.1",
        ebin,
        "--quiet",
        "--output",
        output,
        "-f",
        "html"
      ])
    end)

    index = File.read!(Path.join(output, "index.html"))
    api_reference = File.read!(Path.join(output, "api-reference.html"))
    module_page = File.read!(Path.join(output, "demo_module.html"))

    assert index =~ ~s(<meta http-equiv="refresh" content="0; url=api-reference.html">)
    assert api_reference =~ "API Reference"
    assert api_reference =~ ~s(<div class="summary-row">)
    assert api_reference =~ ~s(href="demo_module.html")
    assert api_reference =~ "demo_module"
    assert module_page =~ ~s(<div id="top-content">)
    assert module_page =~ ~s(<span translate="no">demo_module</span>)
    assert module_page =~ ~s(<section id="summary" class="details-list">)
    assert module_page =~ ~s(<div class="summary-row">)
    assert module_page =~ ~s(<section class="detail" id="hello/1">)
    assert module_page =~ ~s(<section class="docstring">)
    assert module_page =~ "hello(Name)"
    assert module_page =~ "Says hello."
  end

  test "applies configured module groups to the sidebar", %{tmp: tmp} do
    ebin = write_chunk(tmp, :demo_module)
    write_chunk(tmp, :demo_parser)
    config = Path.join(tmp, "docs.config")

    File.write!(config, ~S"""
    {groups_for_modules, [
        {<<"PUBLIC API">>, [demo_module]},
        {<<"PARSER">>, [demo_parser]}
    ]}.
    """)

    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "0.0.1",
        ebin,
        "--quiet",
        "--output",
        output,
        "--config",
        config,
        "-f",
        "html"
      ])
    end)

    [sidebar_file] = Path.wildcard(Path.join(output, "dist/sidebar_items-*.js"))
    sidebar = File.read!(sidebar_file)

    assert sidebar =~ ~s("id":"demo_module")
    assert sidebar =~ ~s("group":"PUBLIC API")
    assert sidebar =~ ~s("id":"demo_parser")
    assert sidebar =~ ~s("group":"PARSER")
  end

  test "renders extras and redirects the main page to the configured extra", %{tmp: tmp} do
    File.write!(Path.join(tmp, "README.md"), "# Project README\n\nWelcome to the project.\n")
    File.write!(Path.join(tmp, "LICENSE.md"), "# License\n\nAll rights reserved.\n")

    config = Path.join(tmp, "docs.config")

    File.write!(config, ~S({main, <<"readme">>}.
{extras, [<<"README.md">>, <<"LICENSE.md">>]}.
{source_url_pattern, <<"https://example.test/repo/blob/v1/%{path}#L%{line}">>}.
))

    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.0.0",
        ebin,
        "--quiet",
        "--output",
        output,
        "--config",
        config,
        "-f",
        "html"
      ])
    end)

    readme = File.read!(Path.join(output, "readme.html"))
    license = File.read!(Path.join(output, "license.html"))
    index = File.read!(Path.join(output, "index.html"))

    assert readme =~ "<title>Project README — demo v1.0.0</title>"
    assert readme =~ "Welcome to the project."
    assert license =~ "<title>License — demo v1.0.0</title>"
    assert license =~ "All rights reserved."

    assert index =~ ~s(<meta http-equiv="refresh" content="0; url=readme.html">)
    assert index =~ ~s(<body></body>)
    refute index =~ "Welcome to the project."
  end

  test "renders cheatmd extras with cheatsheet sections", %{tmp: tmp} do
    File.write!(Path.join(tmp, "guide.cheatmd"), """
    # Guide

    ## Getting started

    ### Hello world

    ```erlang
    hello() -> ok.
    ```

    ## Types
    """)

    config = Path.join(tmp, "docs.config")
    File.write!(config, ~S({extras, [<<"guide.cheatmd">>]}.
))

    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.0.0",
        ebin,
        "--quiet",
        "--output",
        output,
        "--config",
        config,
        "-f",
        "html"
      ])
    end)

    page = File.read!(Path.join(output, "guide.html"))

    assert page =~ ~s(<main class="content page-cheatmd" id="main" data-type="extras">)
    assert page =~ ~s(class="heading-with-actions top-heading")
    assert page =~ ~s(title="Print Cheatsheet")
    assert page =~ ~s(<section class="h2"><h2 id="getting-started" class="section-heading">)
    assert page =~ ~s(<section class="h3"><h3 id="hello-world" class="section-heading">)
    assert page =~ ~s(<section class="h2"><h2 id="types" class="section-heading">)
    assert page =~ ~s(class="makeup erlang")
  end

  test "redirects index to a missing main page with upstream's warning", %{tmp: tmp} do
    File.write!(Path.join(tmp, "README.md"), "# README\n")
    config = Path.join(tmp, "docs.config")

    File.write!(config, ~S({main, <<"missing">>}.
{extras, [<<"README.md">>]}.
))

    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    stderr =
      capture_io(:stderr, fn ->
        MarkdownExDoc.CLIFixture.generate([
          "demo",
          "1.0.0",
          ebin,
          "--quiet",
          "--output",
          output,
          "--config",
          config,
          "-f",
          "html"
        ])
      end)

    assert stderr =~ "index.html redirects to missing.html, which does not exist"
    index = File.read!(Path.join(output, "index.html"))
    assert index =~ ~s(<meta http-equiv="refresh" content="0; url=missing.html">)
    refute index =~ "Documentation entry point"
    assert File.exists?(Path.join(output, "readme.html"))
    assert File.exists?(Path.join(output, "api-reference.html"))
  end

  test "renders all requested formatters", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    ebin = write_chunk(tmp, :demo_module)
    File.mkdir_p!(output)
    File.write!(Path.join(output, "stub.epub"), "stale")
    File.write!(Path.join(tmp, "README.md"), "# README\n\nWelcome.\n\n```erlang\nok.\n```\n")

    config = Path.join(tmp, "docs.config")
    File.write!(config, ~S({main, <<"readme">>}.
{extras, [<<"README.md">>]}.
))

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "0.0.1",
        ebin,
        "--quiet",
        "--output",
        output,
        "--config",
        config,
        "-f",
        "html",
        "-f",
        "epub"
      ])
    end)

    assert File.exists?(Path.join(output, "index.html"))
    assert File.exists?(Path.join(output, "demo.epub"))
    refute File.exists?(Path.join(output, "stub.epub"))

    assert File.read!(Path.join(output, "readme.html")) =~ ~s(href="demo.epub")

    entries = epub_entries(Path.join(output, "demo.epub"))

    assert entries["mimetype"] == "application/epub+zip"
    assert entries["META-INF/container.xml"] =~ "OEBPS/content.opf"
    assert entries["OEBPS/content.opf"] =~ ~s(href="readme.xhtml")
    assert entries["OEBPS/content.opf"] =~ ~s(href="demo_module.xhtml")
    assert entries["OEBPS/nav.xhtml"] =~ "Table of contents"
    assert entries["OEBPS/readme.xhtml"] =~ "Welcome."
    assert entries["OEBPS/readme.xhtml"] =~ ~s(<samp class="ss">ok</samp>)
    refute entries["OEBPS/readme.xhtml"] =~ ~s(<span class="ss">ok</span>)
    assert File.read!(Path.join(output, "readme.html")) =~ ~s(<span class="ss">ok</span>)
    assert entries["OEBPS/demo_module.xhtml"] =~ "Says hello."
    assert Enum.any?(Map.keys(entries), &String.match?(&1, ~r|^OEBPS/dist/epub-erlang-.*\.css$|))
    assert Enum.any?(Map.keys(entries), &String.match?(&1, ~r|^OEBPS/dist/epub-.*\.js$|))
  end

  test "injects before_closing_*_tag runtime hooks from docs.config", %{tmp: tmp} do
    config = Path.join(tmp, "docs.config")

    # head/body use the map form (how KaTeX/Mermaid are wired in practice);
    # footer uses the {module, function, args} form. ~S avoids both Elixir
    # interpolation (the `#{` in Erlang maps) and escape processing, so the
    # `\"` survive verbatim into the consulted charlist values.
    File.write!(config, ~S"""
    {before_closing_head_tag, #{html => "<link rel=\"stylesheet\" href=\"https://example.test/katex.css\">"}}.
    {before_closing_body_tag, #{html => "<script src=\"https://example.test/mermaid.min.js\"></script>"}}.
    {before_closing_footer_tag, {'Elixir.MarkdownExDoc.CLITest.Hooks', render, [<<"FOOTER-HOOK">>]}}.
    """)

    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.0.0",
        ebin,
        "--quiet",
        "--output",
        output,
        "--config",
        config,
        "-f",
        "html"
      ])
    end)

    contents = File.read!(Path.join(output, "api-reference.html"))

    head_tag = ~s(<link rel="stylesheet" href="https://example.test/katex.css">)
    body_tag = ~s(<script src="https://example.test/mermaid.min.js"></script>)
    footer_tag = ~s(<div class="mfa-hook">FOOTER-HOOK</div>)

    assert contents =~ head_tag
    assert contents =~ body_tag
    assert contents =~ footer_tag

    # Each hook lands inside its own template region, in document order.
    head_pos = index_of(contents, head_tag)
    footer_pos = index_of(contents, footer_tag)
    body_pos = index_of(contents, body_tag)

    assert head_pos < index_of(contents, "</head>")
    assert footer_pos < index_of(contents, "</footer>")
    assert body_pos < index_of(contents, "</body>")
    assert footer_pos < body_pos
  end

  test "EPUB package metadata is reproducible with SOURCE_DATE_EPOCH", %{tmp: tmp} do
    restore_source_date_epoch_on_exit()
    System.put_env("SOURCE_DATE_EPOCH", "946684800")
    ebin = write_chunk(tmp, :demo_module)
    output = Path.join(tmp, "doc")

    render = fn version ->
      capture_io(fn ->
        MarkdownExDoc.CLIFixture.generate([
          "demo",
          version,
          ebin,
          "--quiet",
          "--output",
          output,
          "-f",
          "epub"
        ])
      end)

      epub_entries(Path.join(output, "demo.epub"))["OEBPS/content.opf"]
    end

    first = render.("1.2.3")
    second = render.("1.2.3")
    next_version = render.("1.2.4")

    assert first == second
    assert first =~ ~s(<meta property="dcterms:modified">2000-01-01T00:00:00Z</meta>)
    assert [identifier] = Regex.run(~r/urn:uuid:[0-9a-f-]+/, first)
    refute next_version =~ identifier
  end

  test "EPUB falls back to the current time for missing or invalid SOURCE_DATE_EPOCH", %{tmp: tmp} do
    restore_source_date_epoch_on_exit()
    ebin = write_chunk(tmp, :demo_module)
    output = Path.join(tmp, "doc")

    for epoch <- [nil, "invalid", "946684800 trailing"] do
      if epoch,
        do: System.put_env("SOURCE_DATE_EPOCH", epoch),
        else: System.delete_env("SOURCE_DATE_EPOCH")

      before = System.os_time(:second)

      capture_io(fn ->
        MarkdownExDoc.CLIFixture.generate([
          "demo",
          "1.2.3",
          ebin,
          "--quiet",
          "--output",
          output,
          "-f",
          "epub"
        ])
      end)

      content = epub_entries(Path.join(output, "demo.epub"))["OEBPS/content.opf"]

      assert [_, timestamp] =
               Regex.run(~r/<meta property="dcterms:modified">([^<]+)<\/meta>/, content)

      assert {:ok, datetime, 0} = DateTime.from_iso8601(timestamp)
      assert DateTime.to_unix(datetime) >= before
      assert DateTime.to_unix(datetime) <= System.os_time(:second)
    end
  end

  defp restore_source_date_epoch_on_exit do
    original = System.get_env("SOURCE_DATE_EPOCH")

    on_exit(fn ->
      if original do
        System.put_env("SOURCE_DATE_EPOCH", original)
      else
        System.delete_env("SOURCE_DATE_EPOCH")
      end
    end)
  end

  test "absent before_closing hooks leave the page free of injected markup", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "1.0.0",
        ebin,
        "--quiet",
        "--output",
        output,
        "-f",
        "html"
      ])
    end)

    contents = File.read!(Path.join(output, "index.html"))
    assert contents =~ "</head>"
    assert contents =~ "</body>"
    refute contents =~ "mfa-hook"
  end

  test "preserves math source notation and mermaid class while highlighting code", %{tmp: tmp} do
    ebin = write_markdown_chunk(tmp, :math_module)
    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLIFixture.generate([
        "demo",
        "0.0.1",
        ebin,
        "--quiet",
        "--output",
        output,
        "-f",
        "html"
      ])
    end)

    page = File.read!(Path.join(output, "math_module.html"))

    # Math is left as source notation for a user-supplied KaTeX runtime.
    assert page =~ "$x^2$"
    assert page =~ "$$"
    assert page =~ "\\sum_{i}^{N} x_i"
    # Mermaid fences keep `code.mermaid` so the upstream `pre code.mermaid`
    # runtime selector matches; unknown languages are not highlighted.
    assert page =~ ~s(<code class="mermaid">)
    assert page =~ "graph TD"
    refute page =~ ~s(class="makeup mermaid")
    # Erlang fences still highlight (regression guard for the Makeup pass).
    assert page =~ ~s(class="makeup erlang")
  end

  defp index_of(haystack, needle) do
    [prefix, _] = String.split(haystack, needle, parts: 2)
    byte_size(prefix)
  end

  defp epub_entries(path) do
    {:ok, entries} = :zip.extract(String.to_charlist(path), [:memory])

    Map.new(entries, fn {name, content} ->
      {List.to_string(name), IO.iodata_to_binary(content)}
    end)
  end

  defp write_markdown_chunk(tmp, module) do
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)

    moduledoc = ~S"""
    Inline math like $x^2$ and a display block:

    $$
    \sum_{i}^{N} x_i
    $$

    ```mermaid
    graph TD; A --> B;
    ```

    ```erlang
    ok.
    ```
    """

    chunk =
      {:docs_v1, [file: ~c"math_module.erl", location: 1], :erlang, "text/markdown",
       %{"en" => moduledoc}, %{}, []}

    File.write!(Path.join(chunks, "#{module}.chunk"), :erlang.term_to_binary(chunk))
    ebin
  end

  defp write_chunk(tmp, module) do
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)

    chunk =
      {:docs_v1, [file: ~c"demo_module.erl", location: 1], :erlang, "application/erlang+html",
       %{"en" => [{:p, [], ["Module docs."]}]}, %{},
       [
         {{:function, :hello, 1}, [file: ~c"demo_module.erl", location: 12], ["hello(Name)"],
          %{"en" => [{:p, [], ["Says hello."]}]}, %{signature: []}}
       ]}

    File.write!(Path.join(chunks, "#{module}.chunk"), :erlang.term_to_binary(chunk))
    ebin
  end
end
