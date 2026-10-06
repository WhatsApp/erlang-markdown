defmodule Markdown.ExDoc.Retriever.Chunks do
  @moduledoc false

  alias Markdown.ExDoc.{DocAST, DocGroupNode, DocNode, ModuleNode}

  @type options :: [
          app_dir: Path.t(),
          ebin_dir: Path.t(),
          source_url_pattern: String.t() | nil,
          markdown_processor: {module(), keyword()} | module()
        ]

  @doc """
  Extract docs from the edoc chunk directory produced by the local rebar3 provider.
  """
  @spec docs_from_chunks(Path.t(), options()) :: [ModuleNode.t()]
  def docs_from_chunks(chunks_dir, opts \\ []) do
    opts = Keyword.put_new(opts, :ebin_dir, ebin_dir_from_chunks(chunks_dir))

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
    opts = Keyword.put(opts, :ebin_dir, ebin_dir)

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
      metadata = metadata || %{}
      {source_file, source_path} = source_paths(anno, metadata, opts)
      line = anno_line(anno)
      source_line = source_line(metadata, anno)
      doc = moduledoc |> parse_doc(format, opts) |> normalize_doc_ast("module-")
      declarations = declarations(module, opts)
      module_source = {source_file, source_path}

      docs =
        entries
        |> Enum.filter(&public_entry?(&1, module))
        |> Enum.flat_map(&doc_node(&1, format, opts, module_source, declarations))
        |> Markdown.ExDoc.Utils.natural_sort_by(&"#{&1.name}/#{&1.arity}")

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
        source_url: source_url(source_path, source_line, opts),
        docs_groups: docs_groups(docs),
        type: module_type(docs),
        language: language_module(language),
        metadata: metadata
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

  defp ebin_dir_from_chunks(chunks_dir) do
    chunks_dir
    |> Path.dirname()
    |> Path.dirname()
    |> Path.join("ebin")
  end

  defp public_entry?({{:function, name, arity}, _anno, _signature, _doc, _metadata}, module) do
    case Code.ensure_loaded(module) do
      {:module, _} -> function_exported?(module, name, arity)
      _ -> true
    end
  end

  defp public_entry?(_entry, _module), do: true

  defp doc_node(
         {{kind, name, arity}, anno, signature, source_doc, metadata},
         format,
         opts,
         module_source,
         declarations
       ) do
    case source_doc do
      :hidden ->
        []

      _ ->
        {source_file, source_path} = source_paths(anno, metadata, opts, module_source)
        line = anno_line(anno)
        source_line = source_line(metadata, anno)
        type_definition = Map.get(declarations, {:type, name, arity})
        type = doc_type(kind, metadata, type_definition)
        group = doc_group(type)
        id = id_for(type, name, arity)
        spec_definition = spec_definition(type, name, arity, declarations, type_definition)

        specs = specs_for(spec_definition)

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
            source_specs: specs,
            specs: Enum.map(specs, &Markdown.ExDoc.Language.Erlang.format_spec/1),
            annotations: annotations(type, name, arity, declarations),
            group: group,
            doc_line: line,
            doc_file: source_file,
            source_url: source_url(source_path, source_line, opts)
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

  defp doc_type(:type, _metadata, %{kind: :opaque}), do: :opaque
  defp doc_type(:type, _metadata, %{kind: :nominal}), do: :nominal

  defp doc_type(:type, %{signature: [{:attribute, _anno, :opaque, _spec} | _]}, _type_definition),
    do: :opaque

  defp doc_type(
         :type,
         %{signature: [{:attribute, _anno, :nominal, _spec} | _]},
         _type_definition
       ),
       do: :nominal

  defp doc_type(kind, _metadata, _type_definition), do: kind

  defp annotations(:callback, name, arity, declarations) do
    if Map.has_key?(declarations, {:optional_callback, name, arity}), do: ["optional"], else: []
  end

  defp annotations(_type, _name, _arity, _declarations), do: []

  defp language_module(:erlang), do: Markdown.ExDoc.Language.Erlang
  defp language_module("erlang"), do: Markdown.ExDoc.Language.Erlang
  defp language_module(_language), do: Markdown.ExDoc.Language.Erlang

  defp declarations(module, opts) do
    with beam_path when is_binary(beam_path) <- beam_path(module, opts),
         {:ok, {^module, [{:abstract_code, abstract_code}]}} <-
           :beam_lib.chunks(String.to_charlist(beam_path), [:abstract_code]),
         forms when is_list(forms) <- abstract_forms(abstract_code) do
      forms
      |> expand_records_in_types()
      |> Enum.flat_map(&declaration/1)
      |> Enum.reduce(%{}, fn {key, declaration}, declarations ->
        Map.update(declarations, key, declaration, &merge_declarations(&1, declaration))
      end)
    else
      _ -> %{}
    end
  end

  defp beam_path(module, opts) do
    beam_name = Atom.to_string(module) <> ".beam"

    candidates =
      [
        Keyword.get(opts, :ebin_dir) && Path.join(Keyword.fetch!(opts, :ebin_dir), beam_name),
        code_path(module)
      ]
      |> Enum.reject(&is_nil/1)

    Enum.find(candidates, &File.regular?/1)
  end

  defp code_path(module) do
    case :code.which(module) do
      path when is_list(path) -> List.to_string(path)
      path when is_binary(path) -> path
      _other -> nil
    end
  end

  defp abstract_forms({:raw_abstract_v1, forms}), do: forms
  defp abstract_forms({:abstract_v1, forms}), do: forms
  defp abstract_forms(_abstract_code), do: nil

  defp expand_records_in_types(forms) do
    records =
      forms
      |> Enum.flat_map(&record_declaration/1)
      |> Map.new()

    Enum.map(forms, fn
      {:attribute, anno, kind, {mfa, specs}} when kind in [:spec, :callback, :macrocallback] ->
        specs = Enum.map(specs, &expand_records(&1, records))
        {:attribute, anno, kind, {mfa, specs}}

      {:attribute, anno, kind, {name, definition, args}}
      when kind in [:type, :opaque, :nominal] ->
        {:attribute, anno, kind, {name, expand_records(definition, records), args}}

      form ->
        form
    end)
  end

  defp record_declaration({:attribute, anno, :record, {name, fields}}) do
    fields =
      Enum.flat_map(fields, fn
        {:typed_record_field, record_field, type} ->
          [{:type, anno, :field_type, [record_field_name(record_field), type]}]

        {:record_field, _, _} = record_field ->
          [
            {:type, anno, :field_type,
             [record_field_name(record_field), {:type, anno, :term, []}]}
          ]

        {:record_field, _, _, _} = record_field ->
          [
            {:type, anno, :field_type,
             [record_field_name(record_field), {:type, anno, :term, []}]}
          ]

        _field ->
          []
      end)

    [{name, fields}]
  end

  defp record_declaration(_form), do: []

  defp record_field_name(record_field), do: elem(record_field, 2)

  defp expand_records(types, records) when is_list(types) do
    Enum.map(types, &expand_records(&1, records))
  end

  defp expand_records({:ann_type, anno, [name, type]}, records) do
    {:ann_type, anno, [name, expand_records(type, records)]}
  end

  defp expand_records({:type, anno, :record, [{:atom, _, record} = name | args]}, records) do
    args =
      (args ++ Map.get(records, record, []))
      |> Enum.uniq_by(fn {:type, _, :field_type, [{:atom, _, name} | _]} -> name end)

    records = Map.delete(records, record)
    {:type, anno, :record, expand_records([name | args], records)}
  end

  defp expand_records({kind, anno, name, args}, records) when kind in [:type, :user_type] do
    {kind, anno, name, expand_records(args, records)}
  end

  defp expand_records({:remote_type, anno, [module, type, args]}, records) do
    {:remote_type, anno, [module, type, expand_records(args, records)]}
  end

  defp expand_records(other, _records), do: other

  defp declaration({:attribute, _anno, kind, {name, _definition, args}} = form)
       when kind in [:type, :opaque, :nominal] do
    [{{:type, name, length(args)}, %{kind: kind, specs: [form]}}]
  end

  defp declaration({:attribute, _anno, kind, {{name, arity}, _specs}} = form)
       when kind in [:spec, :callback, :macrocallback] do
    [{{kind, name, arity}, %{kind: kind, specs: [form]}}]
  end

  defp declaration({:attribute, _anno, :optional_callbacks, callbacks}) do
    for {name, arity} <- callbacks do
      {{:optional_callback, name, arity}, %{kind: :optional_callback, specs: []}}
    end
  end

  defp declaration(_form), do: []

  defp merge_declarations(%{specs: specs} = declaration, %{specs: more_specs}) do
    %{declaration | specs: specs ++ more_specs}
  end

  defp spec_definition(type, _name, _arity, _declarations, type_definition)
       when type in [:type, :opaque, :nominal],
       do: type_definition

  defp spec_definition(:callback, name, arity, declarations, _type_definition),
    do: Map.get(declarations, {:callback, name, arity})

  defp spec_definition(:macrocallback, name, arity, declarations, _type_definition),
    do: Map.get(declarations, {:macrocallback, name, arity})

  defp spec_definition(:function, name, arity, declarations, _type_definition),
    do: Map.get(declarations, {:spec, name, arity})

  defp spec_definition(_type, _name, _arity, _declarations, _type_definition), do: nil

  defp specs_for(%{specs: specs}), do: specs
  defp specs_for(_spec_definition), do: []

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

  defp parse_doc(:hidden, _format, _opts), do: nil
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

  defp source_paths(anno, metadata, opts) do
    file = source_file(metadata) || anno_file(anno)
    {file, source_path(file, opts)}
  end

  defp source_paths(anno, metadata, opts, {module_file, module_path}) do
    file = source_file(metadata) || anno_file(anno) || module_file
    path = if file == module_file, do: module_path, else: source_path(file, opts)
    {file, path}
  end

  defp source_path(nil, _opts), do: nil

  defp source_path(file, opts) do
    app_dir = Keyword.get(opts, :app_dir)
    file = file_to_string(file)
    app_dir = if app_dir, do: Path.expand(app_dir)

    cond do
      app_dir && Path.type(file) == :absolute ->
        file
        |> Path.expand()
        |> Path.relative_to(app_dir)

      app_dir && File.exists?(Path.join(app_dir, file)) ->
        app_dir
        |> Path.join(file)
        |> Path.relative_to(app_dir)

      true ->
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

  defp source_file(%{source_path: path}), do: file_to_string(path)
  defp source_file(_metadata), do: nil

  defp source_line(%{source_anno: source_anno}, _fallback_anno), do: anno_line(source_anno)
  defp source_line(_metadata, fallback_anno), do: anno_line(fallback_anno)

  defp anno_line(line) when is_integer(line), do: abs(line)
  defp anno_line({line, _column}) when is_integer(line), do: abs(line)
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
