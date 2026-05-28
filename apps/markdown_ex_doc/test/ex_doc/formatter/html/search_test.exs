defmodule ExDoc.Formatter.HTML.SearchTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias ExDoc.{DocGroupNode, DocNode, ExtraNode, ModuleNode, URLNode}
  alias ExDoc.Formatter.HTML.SearchData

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
        %ExtraNode{id: "readme", title: "README", doc: [{:p, [], ["Extra docs."], %{}}]},
        %URLNode{id: "external", title: "External", url: "https://example.test"}
      ]

      data = SearchData.create(modules, extras, :erlang) |> decode_search_data()
      items = Map.new(data["items"], &{&1["ref"], &1})

      assert data["content_type"] == "text/markdown"
      assert data["proglang"] == "erlang"
      assert data["producer"] == %{"name" => "ex_doc", "version" => ExDoc.version()}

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
  end

  describe "end-to-end search page + data" do
    test "writes search.html and a parseable search_data payload", %{tmp: tmp} do
      File.write!(Path.join(tmp, "README.md"), "# Project README\n\nUsage details.\n")
      config = Path.join(tmp, "docs.config")

      File.write!(config, ~S({main, <<"readme">>}.
{extras, [<<"README.md">>]}.
))

      ebin = write_chunk(tmp, :demo_module)
      output = Path.join(tmp, "doc")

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
    end

    test "replaces stale search_data payloads from a previous run", %{tmp: tmp} do
      ebin = write_chunk(tmp, :demo_module)
      output = Path.join(tmp, "doc")
      File.mkdir_p!(Path.join(output, "dist"))
      stale = Path.join(output, "dist/search_data-DEADBEEF.js")
      File.write!(stale, "searchData={\"items\":[]};")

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

      remaining = Path.wildcard(Path.join(output, "dist/search_data-*.js"))
      assert length(remaining) == 1
      refute File.exists?(stale)

      data = remaining |> hd() |> File.read!() |> decode_search_data()
      assert Enum.any?(data["items"], &(&1["ref"] == "demo_module.html"))
    end
  end

  defp decode_search_data(iodata) do
    "searchData=" <> json = IO.iodata_to_binary(iodata)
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
