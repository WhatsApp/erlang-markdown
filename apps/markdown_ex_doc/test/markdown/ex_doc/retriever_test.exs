defmodule Markdown.ExDoc.RetrieverTest do
  use ExUnit.Case, async: true

  alias Markdown.ExDoc.{DocNode, ModuleNode, Retriever}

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

    assert Markdown.ExDoc.DocAST.to_html(module.doc) == "<p>Module docs.</p>"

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

    assert Markdown.ExDoc.DocAST.extract_headers_with_ids(module.doc, [:h2, :h3]) == [
             {:h2, "Usage", "module-usage"},
             {:h3, "Sub", "module-sub"}
           ]

    [%DocNode{id: "hello/1"} = entry] = Enum.flat_map(module.docs_groups, & &1.docs)

    assert Markdown.ExDoc.DocAST.extract_headers_with_ids(entry.doc, [:h2]) == [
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

    html = Markdown.ExDoc.DocAST.to_html(entry.doc)
    assert html =~ "Turn markdown into HTML."
    assert html =~ ~s(<code class="inline">CommonMark</code>)
  end

  test "treats hidden moduledocs as absent", %{tmp: tmp} do
    chunks = Path.join(tmp, "chunks")
    File.mkdir_p!(chunks)

    chunk =
      {:docs_v1, [file: ~c"hidden_module.erl", location: 1], :erlang, "text/markdown", :hidden,
       %{},
       [
         {{:function, :visible, 0}, [file: ~c"hidden_module.erl", location: 3], ["visible()"],
          %{"en" => "Visible docs."}, %{signature: []}}
       ]}

    File.write!(Path.join(chunks, "hidden_module.chunk"), :erlang.term_to_binary(chunk))

    assert [%ModuleNode{doc: nil} = module] = Retriever.docs_from_chunks(chunks)
    [%DocNode{id: "visible/0"}] = Enum.flat_map(module.docs_groups, & &1.docs)
  end

  test "derives docs chunk directory from an ebin directory", %{tmp: tmp} do
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)
    write_chunk(chunks, :demo_module)

    assert {[%ModuleNode{id: "demo_module"}], []} = Retriever.docs_from_dir(ebin)
  end

  test "hydrates exported type declarations from compiled abstract code", %{tmp: tmp} do
    module = :"retriever_type_module_#{System.unique_integer([:positive])}"
    module_string = Atom.to_string(module)
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    source = Path.join(tmp, "#{module_string}.erl")
    source_basename = Path.basename(source)
    beam = Path.join(ebin, "#{module_string}.beam")

    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)

    File.write!(source, """
    -module(#{module_string}).
    -moduledoc "Module docs.".
    -export_type([status/0, payload/0]).
    -doc "Status docs.".
    -type status() :: ok | {error, binary()}.
    -doc "Payload docs.".
    -opaque payload() :: <<_:8>>.
    """)

    assert {:ok, ^module} =
             :compile.file(String.to_charlist(source), [
               :debug_info,
               {:outdir, String.to_charlist(ebin)}
             ])

    assert {:ok, {^module, [{~c"Docs", docs_bin}]}} =
             :beam_lib.chunks(String.to_charlist(beam), [~c"Docs"])

    File.write!(Path.join(chunks, "#{module_string}.chunk"), docs_bin)

    assert {[%ModuleNode{} = module_node], []} =
             Retriever.docs_from_dir(ebin,
               app_dir: tmp,
               source_url_pattern: "https://example.test/%{path}#L%{line}"
             )

    assert module_node.source_path == source_basename
    assert module_node.source_url == "https://example.test/#{source_basename}#L1"

    docs = Enum.flat_map(module_node.docs_groups, & &1.docs)
    status_source_url = "https://example.test/#{source_basename}#L5"
    payload_source_url = "https://example.test/#{source_basename}#L7"

    assert %DocNode{
             id: "t:status/0",
             type: :type,
             specs: ["status() :: ok | {error, binary()}."],
             source_url: ^status_source_url
           } = Enum.find(docs, &(&1.name == :status))

    assert %DocNode{
             id: "t:payload/0",
             type: :opaque,
             specs: ["payload()"],
             source_url: ^payload_source_url
           } = Enum.find(docs, &(&1.name == :payload))
  end

  test "orders numbered entries naturally in documentation and navigation", %{tmp: tmp} do
    chunks = Path.join(tmp, "chunks")
    File.mkdir_p!(chunks)

    entries =
      for name <- [:u64, :u16, :u8, :u32] do
        {{:type, name, 0}, 1, ["#{name}()"], :none, %{}}
      end

    chunk = {:docs_v1, 1, :erlang, "text/markdown", :none, %{}, entries}
    File.write!(Path.join(chunks, "numbered_types.chunk"), :erlang.term_to_binary(chunk))

    assert [%ModuleNode{docs_groups: [%{docs: docs}]}] = Retriever.docs_from_chunks(chunks)
    assert Enum.map(docs, & &1.name) == [:u8, :u16, :u32, :u64]
  end

  test "preserves optional callback annotations from compiled declarations", %{tmp: tmp} do
    module = :"retriever_callback_module_#{System.unique_integer([:positive])}"
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    source = Path.join(tmp, "#{module}.erl")
    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)

    File.write!(source, """
    -module(#{module}).
    -moduledoc "A behaviour.".
    -callback required() -> ok.
    -callback optional() -> ok.
    -optional_callbacks([optional/0]).
    """)

    assert {:ok, ^module} =
             :compile.file(String.to_charlist(source), [
               :debug_info,
               {:outdir, String.to_charlist(ebin)}
             ])

    assert {:ok, {^module, [{~c"Docs", docs}]}} =
             :beam_lib.chunks(String.to_charlist(Path.join(ebin, "#{module}.beam")), [~c"Docs"])

    File.write!(Path.join(chunks, "#{module}.chunk"), docs)
    assert {[%ModuleNode{type: :behaviour} = node], []} = Retriever.docs_from_dir(ebin)
    entries = Enum.flat_map(node.docs_groups, & &1.docs)
    assert Enum.find(entries, &(&1.name == :optional)).annotations == ["optional"]
    assert Enum.find(entries, &(&1.name == :required)).annotations == []
  end

  test "expands record fields in type declarations", %{tmp: tmp} do
    module = :"retriever_record_module_#{System.unique_integer([:positive])}"
    module_string = Atom.to_string(module)
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    source = Path.join(tmp, "#{module_string}.erl")
    beam = Path.join(ebin, "#{module_string}.beam")

    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)

    File.write!(source, """
    -module(#{module_string}).
    -moduledoc "Module docs.".
    -record(recorded, {
        id :: integer(),
        label = <<"x">> :: binary(),
        misc
    }).
    -export_type([t/0]).
    -doc "Record docs.".
    -type t() :: #recorded{}.
    """)

    assert {:ok, ^module} =
             :compile.file(String.to_charlist(source), [
               :debug_info,
               {:outdir, String.to_charlist(ebin)}
             ])

    assert {:ok, {^module, [{~c"Docs", docs_bin}]}} =
             :beam_lib.chunks(String.to_charlist(beam), [~c"Docs"])

    File.write!(Path.join(chunks, "#{module_string}.chunk"), docs_bin)

    assert {[%ModuleNode{} = module_node], []} = Retriever.docs_from_dir(ebin, app_dir: tmp)

    docs = Enum.flat_map(module_node.docs_groups, & &1.docs)

    assert %DocNode{
             id: "t:t/0",
             type: :type,
             specs: [
               "t() :: #recorded{id :: integer(), label :: binary(), misc :: term()}."
             ]
           } = Enum.find(docs, &(&1.id == "t:t/0"))
  end

  test "hydrates function specs from compiled abstract code", %{tmp: tmp} do
    module = :"retriever_spec_module_#{System.unique_integer([:positive])}"
    module_string = Atom.to_string(module)
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join([tmp, "doc", "chunks"])
    source = Path.join(tmp, "#{module_string}.erl")
    beam = Path.join(ebin, "#{module_string}.beam")

    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)

    File.write!(source, """
    -module(#{module_string}).
    -moduledoc "Module docs.".
    -export([status/0, before_frontmatter/1]).
    -export_type([status/0]).
    -doc "Type docs.".
    -type status() :: ok.
    -doc "Function docs.".
    -spec status() -> {ok, ok}.
    status() -> {ok, ok}.
    -doc "When docs.".
    -spec before_frontmatter(Tokenizer) -> {Tokenizer, State}
        when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
    before_frontmatter(Tokenizer) -> {Tokenizer, ok}.
    """)

    assert {:ok, ^module} =
             :compile.file(String.to_charlist(source), [
               :debug_info,
               {:outdir, String.to_charlist(ebin)}
             ])

    assert {:ok, {^module, [{~c"Docs", docs_bin}]}} =
             :beam_lib.chunks(String.to_charlist(beam), [~c"Docs"])

    File.write!(Path.join(chunks, "#{module_string}.chunk"), docs_bin)

    assert {[%ModuleNode{} = module_node], []} = Retriever.docs_from_dir(ebin, app_dir: tmp)

    docs = Enum.flat_map(module_node.docs_groups, & &1.docs)

    assert %DocNode{
             id: "t:status/0",
             type: :type,
             specs: ["status() :: ok."]
           } = Enum.find(docs, &(&1.id == "t:status/0"))

    assert %DocNode{
             id: "status/0",
             type: :function,
             specs: ["status() -> {ok, ok}."]
           } = Enum.find(docs, &(&1.id == "status/0"))

    assert %DocNode{
             id: "before_frontmatter/1",
             type: :function,
             specs: [before_frontmatter_spec]
           } = Enum.find(docs, &(&1.id == "before_frontmatter/1"))

    assert before_frontmatter_spec ==
             "before_frontmatter(Tokenizer) -> {Tokenizer, State}\n" <>
               "                            when Tokenizer :: markdown_tokenizer:t(), " <>
               "State :: markdown_state:t()."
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
