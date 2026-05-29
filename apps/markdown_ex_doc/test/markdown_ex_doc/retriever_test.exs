defmodule ExDoc.RetrieverTest do
  use ExUnit.Case, async: true

  alias ExDoc.{DocNode, ModuleNode, Retriever}

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "markdown_ex_doc_retriever_test_#{System.unique_integer([:positive])}"
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)
    %{tmp: tmp}
  end

  test "loads module and doc nodes from edoc chunks", %{tmp: tmp} do
    chunks = Path.join(tmp, "chunks")
    File.mkdir_p!(chunks)
    write_chunk(chunks, :demo_module)

    assert [
             %ModuleNode{
               id: "demo_module",
               title: "demo_module",
               module: :demo_module,
               docs_groups: groups
             } = module
           ] = Retriever.docs_from_chunks(chunks)

    assert ExDoc.DocAST.to_html(module.doc) == "<p>Module docs.</p>"

    assert [%{title: "Types"}, %{title: "Functions"}] = groups

    assert %DocNode{
             id: "t:status/0",
             type: :type,
             signature: "status/0"
           } = hd(Enum.at(groups, 0).docs)

    assert %DocNode{
             id: "hello/1",
             type: :function,
             signature: "hello(Name)"
           } = hd(Enum.at(groups, 1).docs)
  end

  test "anchors markdown moduledoc and doc-entry headers with prefixed ids", %{tmp: tmp} do
    chunks = Path.join(tmp, "chunks")
    File.mkdir_p!(chunks)

    chunk =
      {:docs_v1, [file: ~c"md_module.erl", location: 1], :erlang, "text/markdown",
       %{"en" => "# Title\n\n## Usage\n\nUse it.\n\n### Sub\n\nMore.\n"}, %{},
       [
         {{:function, :hello, 1}, [file: ~c"md_module.erl", location: 12], ["hello(Name)"],
          %{"en" => "Intro.\n\n## Notes\n\nNote body.\n"}, %{signature: []}}
       ]}

    File.write!(Path.join(chunks, "md_module.chunk"), :erlang.term_to_binary(chunk))

    assert [%ModuleNode{} = module] = Retriever.docs_from_chunks(chunks)

    assert ExDoc.DocAST.extract_headers_with_ids(module.doc, [:h2, :h3]) == [
             {:h2, "Usage", "module-usage"},
             {:h3, "Sub", "module-sub"}
           ]

    [%DocNode{id: "hello/1"} = entry] = Enum.flat_map(module.docs_groups, & &1.docs)

    assert ExDoc.DocAST.extract_headers_with_ids(entry.doc, [:h2]) == [
             {:h2, "Notes", "hello/1-notes"}
           ]
  end

  test "parses EEP-59 binary markdown docs from compiler Docs chunks", %{tmp: tmp} do
    chunks = Path.join(tmp, "chunks")
    File.mkdir_p!(chunks)

    chunk =
      {:docs_v1, 1, :erlang, <<"text/markdown">>, :none, %{},
       [
         {{:function, :to_html, 1}, {10, 1}, [<<"to_html(MarkdownInput)">>],
          %{
            <<"en">> =>
              <<"Turn markdown into HTML.\n\nCompiles markdown to HTML according to `CommonMark`.">>
          }, %{signature: []}}
       ]}

    File.write!(Path.join(chunks, "markdown.chunk"), :erlang.term_to_binary(chunk))

    assert [%ModuleNode{} = module] = Retriever.docs_from_chunks(chunks)
    [%DocNode{id: "to_html/1"} = entry] = Enum.flat_map(module.docs_groups, & &1.docs)

    html = ExDoc.DocAST.to_html(entry.doc)
    assert html =~ "Turn markdown into HTML."
    assert html =~ ~s(<code class="inline">CommonMark</code>)
  end

  test "derives docs chunk directory from an ebin directory", %{tmp: tmp} do
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)
    write_chunk(chunks, :demo_module)

    assert {[%ModuleNode{id: "demo_module"}], []} = Retriever.docs_from_dir(ebin)
  end

  defp write_chunk(chunks, module) do
    chunk =
      {:docs_v1, [file: ~c"demo_module.erl", location: 1], :erlang, "application/erlang+html",
       %{"en" => [{:p, [], ["Module docs."]}]}, %{},
       [
         {{:type, :status, 0}, [file: ~c"demo_module.erl", location: 7], ["status/0"], %{},
          %{signature: []}},
         {{:function, :hello, 1}, [file: ~c"demo_module.erl", location: 12], ["hello(Name)"],
          %{"en" => [{:p, [], ["Says hello."]}]}, %{signature: []}}
       ]}

    File.write!(Path.join(chunks, "#{module}.chunk"), :erlang.term_to_binary(chunk))
  end
end
