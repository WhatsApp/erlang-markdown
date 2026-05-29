defmodule Markdown.ExDoc.ExtrasTest do
  use ExUnit.Case, async: true

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_extras_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  test "builds an ExtraNode for a markdown file with a leading h1", %{tmp: tmp} do
    file = Path.join(tmp, "Welcome.md")
    File.write!(file, "# Welcome\n\nHello there.\n")

    [extra] = Markdown.ExDoc.Extras.build([file], [])

    assert %Markdown.ExDoc.ExtraNode{} = extra
    assert extra.id == "welcome"
    assert extra.title == "Welcome"
    assert extra.type == :extra
    assert extra.source_path == file
    refute Enum.any?(extra.doc, &match?({:h1, _, _, _}, &1))
  end

  test "derives id and title from filename when there is no leading h1", %{tmp: tmp} do
    file = Path.join(tmp, "release-notes.md")
    File.write!(file, "Plain body without a title.\n")

    [extra] = Markdown.ExDoc.Extras.build([file], [])

    assert extra.id == "release-notes"
    assert extra.title == "release-notes"
  end

  test "resolves relative extras against :app_dir", %{tmp: tmp} do
    app_dir = Path.join(tmp, "apps/markdown")
    File.mkdir_p!(app_dir)
    File.write!(Path.join(app_dir, "../../README.md") |> Path.expand(), "# README\n")

    [extra] = Markdown.ExDoc.Extras.build(["../../README.md"], app_dir: app_dir)

    assert extra.id == "readme"
    assert extra.title == "README"
  end

  test "adds id attributes to h2 / h3 headers", %{tmp: tmp} do
    file = Path.join(tmp, "guide.md")

    File.write!(file, """
    # Guide

    ## First

    ### Sub

    ## Second
    """)

    [extra] = Markdown.ExDoc.Extras.build([file], [])

    ids =
      Enum.flat_map(extra.doc, fn
        {tag, attrs, _, _} when tag in [:h2, :h3] -> [{tag, Keyword.fetch!(attrs, :id)}]
        _ -> []
      end)

    assert {:h2, "first"} in ids
    assert {:h3, "sub"} in ids
    assert {:h2, "second"} in ids
  end

  test "raises on reserved filenames", %{tmp: tmp} do
    file = Path.join(tmp, "search.md")
    File.write!(file, "# Search\n")

    assert_raise ArgumentError, ~r/built-in/i, fn ->
      Markdown.ExDoc.Extras.build([{file, %{filename: "search"}}], [])
    end
  end

  test "builds URL extras for {path, %{url: ...}}", %{tmp: _tmp} do
    [extra] =
      Markdown.ExDoc.Extras.build([{"docs", %{url: "https://example.test", title: "Docs"}}], [])

    assert %Markdown.ExDoc.URLNode{} = extra
    assert extra.url == "https://example.test"
    assert extra.title == "Docs"
    assert extra.id == "docs"
  end

  test "honours :title and :filename overrides", %{tmp: tmp} do
    file = Path.join(tmp, "raw.md")
    File.write!(file, "Body.\n")

    [extra] =
      Markdown.ExDoc.Extras.build(
        [{file, %{title: "Custom Title", filename: "custom"}}],
        []
      )

    assert extra.title == "Custom Title"
    assert extra.id == "custom"
  end

  test "applies a string source_url_pattern", %{tmp: tmp} do
    file = Path.join(tmp, "page.md")
    File.write!(file, "# Page\n")

    [extra] =
      Markdown.ExDoc.Extras.build(
        [file],
        source_url_pattern: "https://example.test/%{path}#L%{line}"
      )

    assert extra.source_url == "https://example.test/#{file}#L1"
  end

  test "raises on unsupported file extensions", %{tmp: tmp} do
    file = Path.join(tmp, "unsupported.pdf")
    File.write!(file, "binary noise")

    assert_raise ArgumentError, ~r/extension not recognized/i, fn ->
      Markdown.ExDoc.Extras.build([file], [])
    end
  end
end
