defmodule Markdown.ExDoc.Formatter.HTML.ExtraPageTest do
  use ExUnit.Case, async: false

  alias Markdown.ExDoc.{ExtraNode, URLNode}
  alias Markdown.ExDoc.Formatter.HTML

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_extra_page_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  test "renders upstream-shaped extra page chrome and bottom actions", %{tmp: tmp} do
    output = Path.join(tmp, "doc")

    extras = [
      %ExtraNode{
        id: "readme",
        title: "README",
        type: :extra,
        doc: [{:p, [], ["Readme body."], %{}}],
        source_doc: "Readme body.",
        source_path: "README.md",
        source_url: "https://example.test/README.md#L1"
      },
      %URLNode{id: "external", title: "External", url: "https://example.test/external"},
      %ExtraNode{
        id: "guide",
        title: "Guide",
        type: :extra,
        doc: [{:p, [], ["Guide body."], %{}}],
        source_doc: "Guide body.",
        source_path: "GUIDE.md"
      }
    ]

    HTML.run(
      %{project: "demo", version: "1.0.0", output: output, source_url: nil},
      [],
      extras
    )

    readme = File.read!(Path.join(output, "readme.html"))
    guide = File.read!(Path.join(output, "guide.html"))

    assert readme =~ ~s(<div id="top-content">)
    assert readme =~ ~s(class="heading-with-actions top-heading")
    assert readme =~ ~s(<h1>README</h1>)
    assert readme =~ ~s(title="View Source" class="icon-action" rel="help nofollow")
    assert readme =~ ~s(<p>Readme body.</p>)
    assert readme =~ ~s(<div class="bottom-actions" id="bottom-actions">)
    assert readme =~ ~s(href="guide.html" class="bottom-actions-button" rel="next")
    assert readme =~ "Next Page"
    refute readme =~ ~s(<nav class="breadcrumbs">)
    refute readme =~ ~s(class="source-link")
    refute readme =~ ~s(<div class="doc">)
    refute readme =~ "external.html"

    assert guide =~ ~s(href="readme.html" class="bottom-actions-button" rel="prev")
    assert guide =~ "Previous Page"
  end

  test "writes configured main extra to its page and makes index a redirect", %{tmp: tmp} do
    output = Path.join(tmp, "doc")

    extras = [
      %ExtraNode{
        id: "readme",
        title: "README",
        type: :extra,
        doc: [{:p, [], ["Main body."], %{}}],
        source_doc: "Main body.",
        source_path: "README.md"
      }
    ]

    HTML.run(
      %{project: "demo", version: "1.0.0", output: output, main: "README.md", source_url: nil},
      [],
      extras
    )

    index = File.read!(Path.join(output, "index.html"))
    readme = File.read!(Path.join(output, "readme.html"))

    assert index =~ ~s(<title>demo v1.0.0 — Documentation</title>)
    assert index =~ ~s(<meta http-equiv="refresh" content="0; url=readme.html">)
    assert index =~ ~s(<body></body>)
    refute index =~ ~s(<div id="top-content">)

    assert readme =~ "Main body."
    assert readme =~ ~s(href="readme.html" class="sidebar-projectName")
  end

  test "Livebook extras include the badge and downloadable source", %{tmp: tmp} do
    source = "# Notebook\n\n```elixir\nIO.puts(:hello)\n```\n"
    path = Path.join(tmp, "notebook.livemd")
    File.write!(path, source)
    extras = Markdown.ExDoc.Extras.build([path], app_dir: tmp)
    output = Path.join(tmp, "doc")

    result = HTML.run(%{project: "demo", version: "1.0.0", output: output}, [], extras)
    html = File.read!(Path.join(output, "notebook.html"))

    assert html =~ ~s(class="livebook-badge-container")
    assert html =~ ~s(src="https://livebook.dev/badge/v1/blue.svg" alt="Run in Livebook")
    assert File.read!(Path.join(output, "notebook.livemd")) == source
    assert Path.join(output, "notebook.livemd") in result.build
  end

  test "generates 404 page with noindex and API reference link", %{tmp: tmp} do
    output = Path.join(tmp, "doc")

    result =
      HTML.run(
        %{project: "demo", version: "1.0.0", output: output, source_url: nil},
        [],
        []
      )

    assert Enum.any?(result.build, &(Path.basename(&1) == "404.html"))

    not_found = File.read!(Path.join(output, "404.html"))

    assert not_found =~ "<title>404 — demo v1.0.0</title>"
    assert not_found =~ ~s(<meta name="robots" content="noindex">)
    assert not_found =~ "Page not found"
    assert not_found =~ ~s(href="api-reference.html">API Reference</a>)
  end
end
