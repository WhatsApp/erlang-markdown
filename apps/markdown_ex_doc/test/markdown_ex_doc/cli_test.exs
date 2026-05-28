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

  test "writes a stub html page with project metadata", %{tmp: tmp} do
    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "demo",
        "1.2.3",
        Path.join(tmp, "ebin"),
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
    assert contents =~ "markdown-ex-doc-stub"
    refute File.exists?(Path.join(output, "stub.epub"))
  end

  test "merges docs.config file options", %{tmp: tmp} do
    config = Path.join(tmp, "docs.config")
    File.write!(config, ~S({source_url, <<"https://example.test/repo">>}.
{main, <<"readme">>}.
{proglang, erlang}.
))

    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "demo",
        "0.0.1",
        Path.join(tmp, "ebin"),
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

  test "renders all requested formatters", %{tmp: tmp} do
    output = Path.join(tmp, "doc")

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "demo",
        "0.0.1",
        Path.join(tmp, "ebin"),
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
end
