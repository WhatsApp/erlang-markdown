defmodule MarkdownExDoc.CLITest do
  use ExUnit.Case, async: true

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

  test "writes a real html index with project metadata", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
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
    assert File.exists?(index)
    contents = File.read!(index)
    assert contents =~ "<title>demo v1.2.3</title>"
    assert contents =~ "Documentation entry point"
    refute contents =~ "markdown-ex-doc-stub"
    refute File.exists?(Path.join(output, "stub.epub"))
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

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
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

    contents = File.read!(Path.join(output, "index.html"))
    assert contents =~ "https://example.test/repo"
    assert contents =~ "<code>readme</code>"
  end

  test "renders module pages from edoc chunks", %{tmp: tmp} do
    ebin = write_chunk(tmp, :demo_module)
    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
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
    module_page = File.read!(Path.join(output, "demo_module.html"))

    assert index =~ ~s(<a href="demo_module.html">demo_module</a>)
    assert module_page =~ "<h1>demo_module</h1>"
    assert module_page =~ "hello(Name)"
    assert module_page =~ "Says hello."
  end

  test "renders extras and points the main page at the configured extra", %{tmp: tmp} do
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

    cwd = File.cwd!()
    File.cd!(tmp)

    try do
      capture_io(fn ->
        MarkdownExDoc.CLI.main([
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
    after
      File.cd!(cwd)
    end

    readme = File.read!(Path.join(output, "readme.html"))
    license = File.read!(Path.join(output, "license.html"))
    index = File.read!(Path.join(output, "index.html"))

    assert readme =~ "<title>Project README - demo v1.0.0</title>"
    assert readme =~ "Welcome to the project."
    assert license =~ "<title>License - demo v1.0.0</title>"
    assert license =~ "All rights reserved."

    assert index =~ "<title>Project README - demo v1.0.0</title>"
    assert index =~ "Welcome to the project."
  end

  test "falls back to module index when main extra is missing", %{tmp: tmp} do
    File.write!(Path.join(tmp, "README.md"), "# README\n")
    config = Path.join(tmp, "docs.config")

    File.write!(config, ~S({main, <<"missing">>}.
{extras, [<<"README.md">>]}.
))

    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)
    cwd = File.cwd!()
    File.cd!(tmp)

    try do
      capture_io(fn ->
        MarkdownExDoc.CLI.main([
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
    after
      File.cd!(cwd)
    end

    index = File.read!(Path.join(output, "index.html"))
    assert index =~ "Documentation entry point"
    assert index =~ ~s(<a href="readme.html">README</a>)
  end

  test "renders all requested formatters", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    ebin = Path.join(tmp, "ebin")
    File.mkdir_p!(ebin)

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "demo",
        "0.0.1",
        ebin,
        "--quiet",
        "--output",
        output,
        "-f",
        "html",
        "-f",
        "epub"
      ])
    end)

    assert File.exists?(Path.join(output, "index.html"))
    assert File.exists?(Path.join(output, "stub.epub"))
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
