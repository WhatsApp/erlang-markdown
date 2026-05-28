defmodule ExDoc.Retriever do
  @moduledoc false

  alias ExDoc.{DocAST, DocGroupNode, DocNode, ModuleNode}

  @type options :: [
          app_dir: Path.t(),
          source_url_pattern: String.t() | nil,
          markdown_processor: {module(), keyword()} | module()
        ]

  @doc """
  Extract docs from the edoc chunk directory produced by the local rebar3 provider.
  """
  @spec docs_from_chunks(Path.t(), options()) :: [ModuleNode.t()]
  def docs_from_chunks(chunks_dir, opts \\ []) do
    chunks_dir
    |> Path.join("*.chunk")
    |> Path.wildcard()
    |> Enum.sort()
    |> Enum.map(&module_from_chunk(&1, opts))
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Upstream-shaped entry point. Returns `{modules, filtered}`.
  """
  @spec docs_from_dir(Path.t(), options()) :: {[ModuleNode.t()], [ModuleNode.t()]}
  def docs_from_dir(ebin_dir, opts \\ []) do
    modules =
      ebin_dir
      |> chunks_dir_from_ebin()
      |> docs_from_chunks(opts)

    {modules, []}
  end

  defp module_from_chunk(path, opts) do
    module = path |> Path.basename(".chunk") |> String.to_atom()

    with {:ok, binary} <- File.read(path),
         {:docs_v1, anno, language, format, moduledoc, metadata, entries} <-
           :erlang.binary_to_term(binary) do
      {source_file, source_path} = source_paths(anno, opts)
      line = anno_line(anno)
      doc = moduledoc |> parse_doc(format, opts) |> normalize_doc_ast("module-")

      docs =
        entries
        |> Enum.filter(&public_entry?(&1, module))
        |> Enum.flat_map(&doc_node(&1, format, opts))
        |> Enum.sort_by(&{group_order(&1.group), to_string(&1.name), &1.arity})

      %ModuleNode{
        id: Atom.to_string(module),
        title: Atom.to_string(module),
        module: module,
        doc: doc,
        source_doc: normalize_source_doc(moduledoc),
        source_format: format,
        moduledoc_line: line,
        moduledoc_file: source_file,
        source_path: source_path,
        source_url: source_url(source_path, line, opts),
        docs_groups: docs_groups(docs),
        type: module_type(docs),
        language: language,
        metadata: metadata || %{}
      }
    else
      _ -> nil
    end
  end

  defp chunks_dir_from_ebin(ebin_dir) do
    ebin_dir
    |> Path.dirname()
    |> Path.join("doc/chunks")
  end

  defp public_entry?({{:function, name, arity}, _anno, _signature, _doc, _metadata}, module) do
    case Code.ensure_loaded(module) do
      {:module, _} -> function_exported?(module, name, arity)
      _ -> true
    end
  end

  defp public_entry?(_entry, _module), do: true

  defp doc_node({{kind, name, arity}, anno, signature, source_doc, metadata}, format, opts) do
    case source_doc do
      :hidden ->
        []

      _ ->
        source_file = anno_file(anno)
        source_path = source_path(source_file, opts)
        line = anno_line(anno)
        type = doc_type(kind, metadata)
        group = doc_group(type)
        id = id_for(type, name, arity)

        [
          %DocNode{
            id: id,
            name: name,
            arity: arity,
            deprecated: metadata[:deprecated],
            doc: source_doc |> parse_doc(format, opts) |> normalize_doc_ast(id <> "-"),
            source_doc: normalize_source_doc(source_doc),
            type: type,
            signature: format_signature(signature),
            source_specs: Map.get(metadata, :signature, []),
            group: group,
            doc_line: line,
            doc_file: source_file,
            source_url: source_url(source_path, line, opts)
          }
        ]
    end
  end

  defp docs_groups(docs) do
    docs
    |> Enum.group_by(& &1.group)
    |> Enum.sort_by(fn {group, _docs} -> group_order(group) end)
    |> Enum.map(fn {group, group_docs} ->
      %DocGroupNode{title: group, docs: group_docs}
    end)
  end

  defp module_type(docs) do
    if Enum.any?(docs, &(&1.type == :callback)), do: :behaviour, else: :module
  end

  defp doc_type(:type, %{signature: [{:attribute, _anno, :opaque, _spec} | _]}), do: :opaque
  defp doc_type(:type, %{signature: [{:attribute, _anno, :nominal, _spec} | _]}), do: :nominal
  defp doc_type(kind, _metadata), do: kind

  defp doc_group(type) when type in [:type, :opaque, :nominal], do: "Types"
  defp doc_group(:callback), do: "Callbacks"
  defp doc_group(:function), do: "Functions"
  defp doc_group(other), do: other |> to_string() |> String.capitalize()

  defp group_order("Types"), do: 0
  defp group_order("Callbacks"), do: 1
  defp group_order("Functions"), do: 2
  defp group_order(_), do: 3

  defp id_for(type, name, arity) when type in [:type, :opaque, :nominal],
    do: "t:#{name}/#{arity}"

  defp id_for(:callback, name, arity), do: "c:#{name}/#{arity}"
  defp id_for(_type, name, arity), do: "#{name}/#{arity}"

  # Mirrors upstream `ExDoc.Retriever.normalize_doc_ast/2`: anchor moduledoc and
  # doc-entry H2/H3 headers so the sidebar `sections` and search section split can
  # reference them. `prefix` is `"module-"` for moduledocs and `id <> "-"` for
  # individual doc entries.
  defp normalize_doc_ast(nil, _prefix), do: nil
  defp normalize_doc_ast(ast, prefix), do: DocAST.add_ids_to_headers(ast, [:h2, :h3], prefix)

  defp parse_doc(:none, _format, _opts), do: nil
  defp parse_doc(map, _format, _opts) when map == %{}, do: nil
  defp parse_doc(%{"en" => source}, format, opts), do: DocAST.parse!(source, format, opts)
  defp parse_doc(%{en: source}, format, opts), do: DocAST.parse!(source, format, opts)
  defp parse_doc(source, format, opts), do: DocAST.parse!(source, format, opts)

  defp normalize_source_doc(:none), do: nil
  defp normalize_source_doc(map) when map == %{}, do: nil
  defp normalize_source_doc(source_doc), do: source_doc

  defp format_signature(signature) when is_list(signature), do: Enum.join(signature, " ")
  defp format_signature(signature), do: to_string(signature)

  defp source_paths(anno, opts) do
    file = anno_file(anno)
    {file, source_path(file, opts)}
  end

  defp source_path(nil, _opts), do: nil

  defp source_path(file, opts) do
    app_dir = Keyword.get(opts, :app_dir)

    candidates =
      case app_dir do
        nil -> []
        _ -> ["src", "include"] |> Enum.map(&Path.join([app_dir, &1, file]))
      end

    case Enum.find(candidates, &File.exists?/1) do
      nil -> file
      path -> path |> Path.relative_to(app_dir)
    end
  end

  defp source_url(nil, _line, _opts), do: nil

  defp source_url(path, line, opts) do
    case Keyword.get(opts, :source_url_pattern) do
      nil ->
        nil

      pattern ->
        pattern
        |> to_string()
        |> String.replace("%{path}", path)
        |> String.replace("%{line}", Integer.to_string(line))
    end
  end

  defp anno_line(line) when is_integer(line), do: abs(line)
  defp anno_line(anno) when is_list(anno), do: abs(Keyword.get(anno, :location, 1))

  defp anno_line(anno) do
    anno
    |> :erl_anno.line()
    |> abs()
  end

  defp anno_file(anno) when is_list(anno) do
    anno
    |> Keyword.get(:file)
    |> file_to_string()
  end

  defp anno_file(anno) do
    anno
    |> :erl_anno.file()
    |> file_to_string()
  end

  defp file_to_string(:undefined), do: nil
  defp file_to_string(nil), do: nil
  defp file_to_string(file) when is_binary(file), do: file
  defp file_to_string(file), do: to_string(file)
end
