defmodule Markdown.ExDoc.Formatter.HTML.ModulePageTest do
  use ExUnit.Case, async: true

  alias Markdown.ExDoc.{DocGroupNode, DocNode, ModuleNode}
  alias Markdown.ExDoc.Formatter.HTML

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_module_page_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  describe "DocAST helpers" do
    test "map_tags/2 maps nested tags after children" do
      ast = [{:p, [], [{:a, [href: "/docs"], ["Docs"], %{}}], %{}}]

      assert Markdown.ExDoc.DocAST.map_tags(ast, fn
               {:a, attrs, inner, meta} -> {:a, Keyword.put(attrs, :rel, "help"), inner, meta}
               node -> node
             end) == [{:p, [], [{:a, [rel: "help", href: "/docs"], ["Docs"], %{}}], %{}}]
    end

    test "synopsis/1 renders the first paragraph without ids or trailing colon" do
      ast = [
        {:comment, [], "skip", %{}},
        {:p, [], [{:a, [id: "intro", href: "#intro"], ["Intro"], %{}}, " text:"], %{}},
        {:p, [], ["Ignored."], %{}}
      ]

      assert Markdown.ExDoc.DocAST.synopsis(ast) == ~s(<p><a href="#intro">Intro</a> text</p>)
    end
  end

  test "removes files listed by the previous build manifest before rendering", %{tmp: tmp} do
    output = Path.join(tmp, "doc")
    File.mkdir_p!(Path.join(output, "dist"))
    File.write!(Path.join(output, "old_module.html"), "stale")
    File.write!(Path.join(output, "dist/stale.js"), "stale")
    File.write!(Path.join(output, "unlisted.html"), "keep")
    File.write!(Path.join(output, "keep.txt"), "keep")
    File.write!(Path.join(output, ".build"), "dist/stale.js\nold_module.html\n")

    entrypoint =
      Markdown.ExDoc.Formatter.run(
        HTML,
        %{
          project: "demo",
          version: "1.0.0",
          output: output,
          source_url: nil
        },
        [],
        []
      )

    assert entrypoint == Path.relative_to_cwd(Path.join(output, "index.html"))
    refute File.exists?(Path.join(output, "old_module.html"))
    refute File.exists?(Path.join(output, "dist/stale.js"))
    assert File.read!(Path.join(output, "unlisted.html")) == "keep"
    assert File.read!(Path.join(output, "keep.txt")) == "keep"
    assert File.exists?(Path.join(output, "index.html"))
    refute File.exists?(Path.join(output, "docs_config.js"))

    build = output |> Path.join(".build") |> File.read!() |> String.split("\n", trim: true)
    assert build == Enum.sort(build)
    assert "index.html" in build and "404.html" in build
    refute "old_module.html" in build or "unlisted.html" in build
    assert Enum.all?(build, &File.regular?(Path.join(output, &1)))
  end

  test "renders upstream-shaped module details and API reference rows", %{tmp: tmp} do
    output = Path.join(tmp, "doc")

    module = %ModuleNode{
      id: "demo.module",
      title: "demo.module",
      type: :module,
      language: Markdown.ExDoc.Language.Erlang,
      source_format: "text/markdown",
      source_path: "src/demo.module.erl",
      source_url: "https://example.test/src/demo.module.erl#L1",
      doc: [
        {:p, [], ["Module docs with ", {:a, [href: "https://example.com"], ["external"], %{}}],
         %{}},
        {:h2, [id: "usage"], ["Usage"], %{}}
      ],
      docs_groups: [
        %DocGroupNode{
          title: "Types",
          docs: [
            %DocNode{
              id: "t:status/0",
              name: :status,
              arity: 0,
              doc: [{:p, [], ["Status docs."], %{}}],
              type: :type,
              signature: "status()",
              specs: ["status() :: ok | <<_:8>>."]
            }
          ]
        },
        %DocGroupNode{
          title: "Functions",
          docs: [
            %DocNode{
              id: "hello/2",
              name: :hello,
              arity: 2,
              defaults: [hello: 1],
              deprecated: "use hi/2",
              doc: [{:p, [], ["Says hello:"], %{}}],
              type: :function,
              signature: "hello(Name, Opts)",
              specs: ["hello(binary(), map()) -> {ok, binary()}."],
              source_url: "https://example.test/src/demo.module.erl#L12"
            }
          ]
        }
      ]
    }

    HTML.run(
      %{
        project: "demo",
        version: "1.0.0",
        output: output,
        formatters: ["html", "markdown"],
        source_url: "https://example.test/repo"
      },
      [module],
      []
    )

    page = File.read!(Path.join(output, "demo.module.html"))
    index = File.read!(Path.join(output, "index.html"))
    api_reference = File.read!(Path.join(output, "api-reference.html"))

    assert page =~ ~s(<div id="top-content">)
    assert page =~ ~s(class="heading-with-actions top-heading")
    assert page =~ ~s(<span translate="no">demo.<wbr />module</span>)
    assert page =~ ~s(href="demo.module.md")
    assert page =~ ~s(<section id="summary" class="details-list">)
    assert page =~ ~s(<div class="summary-row">)
    assert page =~ ~s(<div class="summary-synopsis"><p>Says hello</p></div>)
    assert page =~ ~s(<section class="detail" id="hello/2">)
    assert page =~ ~s(<span id="hello/1"></span>)
    assert page =~ ~s(<section class="docstring">)

    assert page =~
             "<span class=\"attribute\">-type</span> status() :: ok | <<_:8>>."

    assert page =~
             "<span class=\"attribute\">-spec</span> hello(binary(), map()) -> {ok, binary()}."

    assert page =~ "This function is deprecated. use hi/2."
    assert page =~ "https://example.test/src/demo.module.erl#L12"
    assert page =~ ~s(href="#usage")
    assert page =~ ~s(class="hover-link")
    assert page =~ "https://example.com"
    assert page =~ ~s(rel="nofollow")

    assert index =~ ~s(<meta http-equiv="refresh" content="0; url=api-reference.html">)
    assert api_reference =~ "API Reference"
    assert api_reference =~ ~s(<div class="summary-row">)
    assert api_reference =~ ~s(href="demo.module.html")

    assert api_reference =~
             ~s(<div class="summary-synopsis"><p>Module docs with <a href="https://example.com">external</a></p></div>)
  end
end
