defmodule ExDoc.Formatter.HTML.SearchData do
  @moduledoc false

  alias ExDoc.{DocAST, DocNode, ExtraNode, ModuleNode, URLNode}

  @spec create([ModuleNode.t()], [ExtraNode.t() | URLNode.t()], atom()) :: iodata()
  def create(modules, extras, proglang) do
    items = Enum.flat_map(modules, &module/1) ++ Enum.flat_map(extras, &extra/1)

    data = %{
      items: items,
      content_type: "text/markdown",
      proglang: proglang,
      producer: %{
        name: "ex_doc",
        version: ExDoc.version()
      }
    }

    ["searchData=" | ExDoc.Utils.to_json(data)]
  end

  defp extra(%URLNode{}), do: []

  defp extra(%ExtraNode{} = extra) do
    page = URI.encode(extra.id) <> ".html"
    [encode(page, extra.title, :extras, doc_text(extra))]
  end

  defp module(%ModuleNode{} = node) do
    page = URI.encode(node.id) <> ".html"
    module = encode(page, node.title, node.type, doc_text(node))

    docs =
      node.docs_groups
      |> Enum.flat_map(& &1.docs)
      |> Enum.map(&node_child(&1, node, page))

    [module | docs]
  end

  defp node_child(%DocNode{} = node, module_node, page) do
    ref = "#{page}##{URI.encode(node.id)}"
    encode(ref, doc_title(module_node, node), node.type, doc_text(node))
  end

  defp encode(ref, title, type, doc) do
    %{ref: ref, title: title, type: type, doc: doc}
  end

  defp doc_title(module_node, node) do
    name = node.name || "nil"
    "#{module_node.id}.#{name}/#{node.arity}"
  end

  defp doc_text(%{doc: nil}), do: ""
  defp doc_text(%{doc: doc}), do: DocAST.text(doc, " ")
end
