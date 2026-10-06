defmodule Markdown.ExDoc.Formatter.HTML.SearchTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Markdown.ExDoc.{DocGroupNode, DocNode, ExtraNode, ModuleNode, URLNode}
  alias Markdown.ExDoc.Formatter.HTML.SearchData

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_search_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  describe "create/3" do
    test "emits module, doc entry, and extra records without URL nodes" do
      modules = [
        %ModuleNode{
          id: "demo_module",
          title: "demo_module",
          type: :module,
          doc: [{:p, [], ["Module docs."], %{}}],
          docs_groups: [
            %DocGroupNode{
              title: "Functions",
              docs: [
                %DocNode{
                  id: "hello/1",
                  name: :hello,
                  arity: 1,
                  type: :function,
                  doc: [{:p, [], ["Says hello."], %{}}]
                }
              ]
            }
          ]
        }
      ]

      extras = [
        %ExtraNode{
          id: "readme",
          title: "README",
          source_doc: "Extra docs.",
          doc: [{:p, [], ["Extra docs."], %{}}]
        },
        %URLNode{id: "external", title: "External", url: "https://example.test"}
      ]

      data = SearchData.create(modules, extras, :erlang) |> decode_search_data()
      items = Map.new(data["items"], &{&1["ref"], &1})

      assert data["content_type"] == "text/markdown"
      assert data["proglang"] == "erlang"

      assert data["producer"] == %{"name" => "ex_doc", "version" => "0.40.4"}

      assert items["demo_module.html"] == %{
               "doc" => "Module docs.",
               "ref" => "demo_module.html",
               "title" => "demo_module",
               "type" => "module"
             }

      assert items["demo_module.html#hello/1"] == %{
               "doc" => "Says hello.",
               "ref" => "demo_module.html#hello/1",
               "title" => "demo_module.hello/1",
               "type" => "function"
             }

      assert items["readme.html"] == %{
               "doc" => "Extra docs.",
               "ref" => "readme.html",
               "title" => "README",
               "type" => "extras"
             }

      refute Map.has_key?(items, "external.html")
    end

    test "preserves opaque type labels" do
      modules = [
        %ModuleNode{
          id: "demo_module",
          title: "demo_module",
          type: :module,
          doc: nil,
          docs_groups: [
            %DocGroupNode{
              title: "Types",
              docs: [
                %DocNode{
                  id: "t:payload/0",
                  name: :payload,
                  arity: 0,
                  type: :opaque,
                  doc: [{:p, [], ["Opaque payload."], %{}}]
                }
              ]
            }
          ]
        }
      ]

      items = SearchData.create(modules, [], :erlang) |> decode_items()

      assert items["demo_module.html#t:payload/0"] == %{
               "doc" => "Opaque payload.",
               "ref" => "demo_module.html#t:payload/0",
               "title" => "demo_module.payload/0",
               "type" => "opaque"
             }
    end
  end

  describe "section splitting" do
    test "splits extra markdown into an intro plus per-section records" do
      extras = [
        %ExtraNode{
          id: "readme",
          title: "README",
          source_doc: "Intro text.\n\n## Usage\n\nUse it well.\n\n## Config\n\nSet it up.\n"
        }
      ]

      items = SearchData.create([], extras, :erlang) |> decode_items()

      assert items["readme.html"] == %{
               "doc" => "Intro text.",
               "ref" => "readme.html",
               "title" => "README",
               "type" => "extras"
             }

      assert items["readme.html#usage"] == %{
               "doc" => "Use it well.",
               "ref" => "readme.html#usage",
               "title" => "Usage - README",
               "type" => "extras"
             }

      assert items["readme.html#config"] == %{
               "doc" => "Set it up.",
               "ref" => "readme.html#config",
               "title" => "Config - README",
               "type" => "extras"
             }
    end

    test "honors ExtraNode.search_data over markdown splitting" do
      extras = [
        %ExtraNode{
          id: "guide",
          title: "Guide",
          source_doc: "ignored\n\n## Ignored\n\nignored\n",
          search_data: [
            %{anchor: "", body: "Top body", title: "Top", type: "guide"},
            %{anchor: "deep", body: "Deep body", title: "Deep", type: "guide"}
          ]
        }
      ]

      items = SearchData.create([], extras, :erlang) |> decode_items()

      refute Map.has_key?(items, "guide.html#ignored")

      assert items["guide.html"] == %{
               "doc" => "Top body",
               "ref" => "guide.html",
               "title" => "Top - guide",
               "type" => "guide"
             }

      assert items["guide.html#deep"] == %{
               "doc" => "Deep body",
               "ref" => "guide.html#deep",
               "title" => "Deep - guide",
               "type" => "guide"
             }
    end

    test "splits text/markdown module and doc-entry sections" do
      modules = [
        %ModuleNode{
          id: "demo",
          title: "demo",
          type: :module,
          source_format: "text/markdown",
          source_doc: %{"en" => "Module intro.\n\n## Setup\n\nDo setup.\n"},
          doc: [{:p, [], ["Module intro."], %{}}],
          docs_groups: [
            %DocGroupNode{
              title: "Functions",
              docs: [
                %DocNode{
                  id: "go/0",
                  name: :go,
                  arity: 0,
                  type: :function,
                  source_doc: %{"en" => "Fun intro.\n\n## Notes\n\nNote body.\n"},
                  doc: [{:p, [], ["Fun intro."], %{}}]
                }
              ]
            }
          ]
        }
      ]

      items = SearchData.create(modules, [], :erlang) |> decode_items()

      assert items["demo.html"]["doc"] == "Module intro."
      assert items["demo.html#module-setup"]["title"] == "Setup - demo"
      assert items["demo.html#module-setup"]["doc"] == "Do setup."

      assert items["demo.html#go/0"]["doc"] == "Fun intro."
      assert items["demo.html#go/0"]["title"] == "demo.go/0"
      assert items["demo.html#go/0-notes"]["title"] == "Notes - demo.go/0"
      assert items["demo.html#go/0-notes"]["doc"] == "Note body."
    end

    test "uses the AST text fallback for application/erlang+html modules" do
      modules = [
        %ModuleNode{
          id: "erl_mod",
          title: "erl_mod",
          type: :module,
          source_format: "application/erlang+html",
          source_doc: %{"en" => [{:h2, [], ["Heading"], %{}}, {:p, [], ["Body."], %{}}]},
          doc: [
            {:h2, [id: "module-heading"], ["Heading"], %{}},
            {:p, [], ["Body."], %{}}
          ],
          docs_groups: []
        }
      ]

      items = SearchData.create(modules, [], :erlang) |> decode_items()

      # No markdown source => no section records, only the flattened text intro.
      assert Map.keys(items) == ["erl_mod.html"]
      assert items["erl_mod.html"]["doc"] == "Heading Body."
    end
  end

  describe "end-to-end search page + data" do
    test "writes search.html and a parseable search_data payload", %{tmp: tmp} do
      File.write!(Path.join(tmp, "README.md"), "# Project README\n\n## Usage\n\nUsage details.\n")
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

      search_html = File.read!(Path.join(output, "search.html"))
      assert search_html =~ "<title>Search — demo v1.0.0</title>"
      assert search_html =~ ~s(id="search")
      assert search_html =~ ~s(data-type="search")
      assert search_html =~ ~s(<script src="dist/search_data-)

      [search_file] = Path.wildcard(Path.join(output, "dist/search_data-*.js"))
      data = search_file |> File.read!() |> decode_search_data()
      items = Map.new(data["items"], &{&1["ref"], &1})

      assert items["demo_module.html"]["title"] == "demo_module"
      assert items["demo_module.html#hello/1"]["doc"] == "Says hello."
      assert items["readme.html"]["title"] == "Project README"
      assert items["readme.html#usage"]["title"] == "Usage - Project README"
      assert items["readme.html#usage"]["doc"] == "Usage details."
    end

    test "replaces the search_data payload recorded by the previous run", %{tmp: tmp} do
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
      [first] = Path.wildcard(Path.join(output, "dist/search_data-*.js"))
      assert File.read!(Path.join(output, ".build")) =~ Path.relative_to(first, output)

      # A new module changes the payload digest; .build removes the old file.
      write_chunk(tmp, :other_module)
      render.()

      [second] = Path.wildcard(Path.join(output, "dist/search_data-*.js"))
      assert second != first
      refute File.exists?(first)

      data = second |> File.read!() |> decode_search_data()
      assert Enum.any?(data["items"], &(&1["ref"] == "demo_module.html"))
      assert Enum.any?(data["items"], &(&1["ref"] == "other_module.html"))
    end
  end

  defp decode_search_data(iodata) do
    "searchData=" <> json = IO.iodata_to_binary(iodata)
    JSON.decode!(json)
  end

  defp decode_items(iodata) do
    iodata
    |> decode_search_data()
    |> Map.fetch!("items")
    |> Map.new(&{&1["ref"], &1})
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
