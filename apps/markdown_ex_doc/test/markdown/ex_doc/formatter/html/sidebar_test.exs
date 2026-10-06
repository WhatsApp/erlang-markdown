defmodule Markdown.ExDoc.Formatter.HTML.SidebarTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Markdown.ExDoc.{DocGroupNode, DocNode, ExtraNode, ModuleNode, URLNode}
  alias Markdown.ExDoc.Formatter.HTML.Templates

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_sidebar_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  describe "Markdown.ExDoc.Utils.to_json/1" do
    test "encodes scalars, lists, and atom-keyed maps" do
      assert json(nil) == "null"
      assert json(true) == "true"
      assert json(false) == "false"
      assert json(42) == "42"
      assert json("a/b") == ~s("a/b")
      assert json(:extra) == ~s("extra")
      assert json([1, "two", nil]) == ~s([1,"two",null])
      assert json(%{a: 1}) == ~s({"a":1})

      # Keys outside upstream's payload vocabulary keep `Map.to_list/1` order,
      # which depends on atom creation order, so accept either ordering.
      assert json(%{b: 1, a: 2}) in [~s({"a":2,"b":1}), ~s({"b":1,"a":2})]
    end

    test "emits payload keys in the reference escript's order" do
      module = %{nodeGroups: [], sections: [], title: "m", group: "", deprecated: false, id: "m"}

      assert json(module) ==
               ~s({"id":"m","deprecated":false,"group":"","title":"m","sections":[],"nodeGroups":[]})

      assert json(%{key: "k", nodes: [], name: "Functions"}) ==
               ~s({"name":"Functions","nodes":[],"key":"k"})

      assert json(%{anchor: "a", title: "t", deprecated: true, id: "f/1"}) ==
               ~s({"id":"f/1","deprecated":true,"title":"t","anchor":"a"})

      assert json(%{tasks: [], extras: [], modules: []}) ==
               ~s({"modules":[],"extras":[],"tasks":[]})

      search = %{
        producer: %{version: "0.40.4", name: "ex_doc"},
        content_type: "text/markdown",
        proglang: :erlang,
        items: [%{ref: "r", doc: "d", title: "t", type: :module}]
      }

      assert json(search) ==
               ~s({"items":[{"type":"module","title":"t","doc":"d","ref":"r"}],) <>
                 ~s("proglang":"erlang","content_type":"text/markdown",) <>
                 ~s("producer":{"name":"ex_doc","version":"0.40.4"}})

      assert json(%{zz_unlisted: 1, id: 2}) == ~s({"id":2,"zz_unlisted":1})
    end

    test "escapes control characters and quotes in strings" do
      assert json("tab\tnewline\nquote\"slash\\") == ~S("tab\tnewline\nquote\"slash\\")
    end

    defp json(term), do: IO.iodata_to_binary(Markdown.ExDoc.Utils.to_json(term))
  end

  describe "Markdown.ExDoc.DocAST.extract_headers_with_ids/2" do
    test "returns only headers of the requested tag that carry a non-empty id" do
      ast = [
        {:h1, [id: "title"], ["Title"], %{}},
        {:h2, [id: "intro"], ["Intro"], %{}},
        {:h2, [], ["No id"], %{}},
        {:section, [], [{:h2, [id: "nested"], ["Nested"], %{}}], %{}},
        {:h3, [id: "sub"], ["Sub"], %{}}
      ]

      assert Markdown.ExDoc.DocAST.extract_headers_with_ids(ast, [:h2]) == [
               {:h2, "Intro", "intro"},
               {:h2, "Nested", "nested"}
             ]
    end
  end

  describe "create_sidebar_items/4" do
    test "emits API Reference, modules with node groups, extras, and url nodes" do
      modules = [
        %ModuleNode{
          id: "demo_module",
          title: "demo_module",
          type: :module,
          doc: nil,
          docs_groups: [
            %DocGroupNode{
              title: "Functions",
              docs: [
                %DocNode{id: "hello/1", name: :hello, arity: 1, signature: "hello(Name)"}
              ]
            }
          ]
        }
      ]

      extras = [
        %ExtraNode{
          id: "readme",
          title: "README",
          doc: [{:h2, [id: "usage"], ["Usage"], %{}}]
        },
        %URLNode{id: "elixir", title: "Elixir", url: "https://elixir-lang.org"}
      ]

      content =
        IO.iodata_to_binary(
          Templates.create_sidebar_items(%{api_reference: true}, modules, [], extras)
        )

      assert String.starts_with?(content, "sidebarNodes=")

      # API Reference synthetic entry plus a Modules anchor.
      assert content =~ ~s("id":"api-reference")
      assert content =~ ~s("title":"API Reference")
      assert content =~ ~s("anchor":"modules")

      # Module entry with a Functions node group pointing at the function anchor.
      assert content =~ ~s("id":"demo_module")
      assert content =~ ~s("nodeGroups":[)
      assert content =~ ~s("key":"functions")
      assert content =~ ~s("name":"Functions")
      assert content =~ ~s("anchor":"hello/1")

      # Extra page with its H2 section, and an external URL node.
      assert content =~ ~s("id":"readme")
      assert content =~ ~s("anchor":"usage")
      assert content =~ ~s("url":"https://elixir-lang.org")

      # Tasks remain present but empty for this corpus.
      assert content =~ ~s("tasks":[])
    end

    test "omits the API Reference entry when api_reference is disabled" do
      content =
        IO.iodata_to_binary(Templates.create_sidebar_items(%{api_reference: false}, [], [], []))

      refute content =~ "api-reference"
      assert content =~ ~s("extras":[])
    end

    test "populates module sections from anchored moduledoc headers" do
      modules = [
        %ModuleNode{
          id: "demo_module",
          title: "demo_module",
          type: :module,
          doc: [
            {:p, [], ["Intro."], %{}},
            {:h2, [id: "module-usage"], ["Usage"], %{}},
            {:h2, [id: "module-config"], ["Config"], %{}}
          ],
          docs_groups: []
        }
      ]

      data =
        %{api_reference: false}
        |> Templates.create_sidebar_items(modules, [], [])
        |> decode_sidebar()

      assert [module] = data["modules"]
      assert module["id"] == "demo_module"

      assert module["sections"] == [
               %{"anchor" => "module-usage", "id" => "Usage"},
               %{"anchor" => "module-config", "id" => "Config"}
             ]
    end
  end

  describe "end-to-end sidebar shell + data" do
    test "writes real sidebar data and the markdown_ex_doc navigation shell", %{tmp: tmp} do
      File.write!(Path.join(tmp, "README.md"), "# Project README\n\n## Usage\n\nDetails.\n")

      config = Path.join(tmp, "docs.config")

      File.write!(config, ~S({main, <<"readme">>}.
{extras, [<<"README.md">>]}.
))

      ebin = write_chunk(tmp, :demo_module)
      output = Path.join(tmp, "doc")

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

      [sidebar_file] = Path.wildcard(Path.join(output, "dist/sidebar_items-*.js"))
      sidebar = File.read!(sidebar_file)

      # No longer the empty stub.
      refute sidebar =~ "sidebarNodes={extras:[],modules:[],tasks:[]};"
      assert sidebar =~ ~s("id":"readme")
      assert sidebar =~ ~s("id":"demo_module")
      assert sidebar =~ ~s("id":"api-reference")

      module_page = File.read!(Path.join(output, "demo_module.html"))
      readme_page = File.read!(Path.join(output, "readme.html"))

      for page <- [module_page, readme_page] do
        # Sidebar shell tokens.
        assert page =~ ~s(id="sidebar")
        assert page =~ ~s(id="sidebar-list-nav")
        assert page =~ ~s(class="top-search")
        # Head + footer survive the shell swap.
        assert page =~ ~s(<meta charset="utf-8">)
        assert page =~ "Built using"
        assert page =~ ~s(<script defer src="dist/sidebar_items-)
      end

      # Page-specific content still renders inside the shell.
      assert module_page =~ ~s(<span translate="no">demo_module</span>)
      assert module_page =~ ~s(<section id="summary" class="details-list">)
      assert module_page =~ ~s(<section class="detail" id="hello/1">)
      assert readme_page =~ "Details."
    end

    test "replaces the sidebar payload recorded by the previous run", %{tmp: tmp} do
      ebin = write_chunk(tmp, :demo_module)
      output = Path.join(tmp, "doc")

      render = fn ->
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
      end

      render.()
      [first] = Path.wildcard(Path.join(output, "dist/sidebar_items-*.js"))
      assert File.read!(Path.join(output, ".build")) =~ Path.relative_to(first, output)

      # A new module changes the payload digest; .build removes the old file.
      write_chunk(tmp, :other_module)
      render.()

      [second] = Path.wildcard(Path.join(output, "dist/sidebar_items-*.js"))
      assert second != first
      refute File.exists?(first)
      assert File.read!(second) =~ ~s("id":"other_module")
    end
  end

  defp decode_sidebar(iodata) do
    "sidebarNodes=" <> json = IO.iodata_to_binary(iodata)
    JSON.decode!(json)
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
