defmodule Markdown.ExDoc.Autolinker do
  @moduledoc false

  # Formatter-agnostic autolinking pass. Mirrors the autolink helpers of
  # upstream `ExDoc.Formatter` (`autolink/5`, `autolink_node/3`,
  # `autolink_doc/4`, `autolink_extra/4`, `id/2`, `extra_paths/1`). Upstream
  # also highlights here via `Markdown.ExDoc.DocAST.highlight/3`, so this pass resolves
  # references and then applies syntax highlighting in the same order.

  alias Markdown.ExDoc.{Autolink, Refs}

  @doc """
  Resolves doc references in every module/extra node.

  Returns `{modules, extras}` with each `:doc` AST autolinked. Only the Erlang
  language is supported today; other `proglang` values pass through unchanged.
  """
  @spec run(
          [Markdown.ExDoc.ModuleNode.t()],
          [Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()],
          map()
        ) ::
          {[Markdown.ExDoc.ModuleNode.t()],
           [Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()]}
  def run(modules, extras, config) do
    case language_module(config) do
      nil ->
        {modules, extras}

      language ->
        ensure_refs_started()
        Refs.clear()

        base_config = %Autolink{
          apps: apps(modules),
          deps: Map.get(config, :deps, []),
          ext: Map.get(config, :ext, ".html"),
          extras: extra_paths(extras),
          language: language,
          warnings: Map.get(config, :warnings, :emit)
        }

        highlight_opts = Map.get(config, :highlight_opts, [])
        modules = Enum.map(modules, &autolink_node(&1, base_config, highlight_opts))
        extras = Enum.map(extras, &autolink_extra(&1, base_config, highlight_opts))
        {modules, extras}
    end
  end

  defp language_module(config) do
    case Map.get(config, :proglang, :erlang) do
      :erlang -> Markdown.ExDoc.Language.Erlang
      # Elixir autolinking is not ported in this fork.
      _ -> nil
    end
  end

  defp apps(modules) do
    modules
    |> Enum.map(& &1.module)
    |> Enum.map(&Autolink.app/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp autolink_node(node, base_config, highlight_opts) do
    autolink_config = %{
      base_config
      | current_module: node.module,
        module_id: node.id,
        language: base_config.language
    }

    docs_groups =
      for group <- node.docs_groups do
        docs =
          for child_node <- group.docs do
            child_config = %{
              autolink_config
              | id: id(node, child_node),
                line: child_node.doc_line,
                file: child_node.doc_file || "nofile",
                current_kfa: {child_node.type, child_node.name, child_node.arity}
            }

            specs =
              case child_node.source_specs do
                [] ->
                  child_node.specs

                source_specs ->
                  Enum.map(source_specs, &base_config.language.autolink_spec(&1, child_config))
              end

            child_node = %{child_node | specs: specs}
            autolink_doc(child_node, child_config, highlight_opts)
          end

        %{autolink_doc(group, autolink_config, highlight_opts) | docs: docs}
      end

    module_config = %{
      autolink_config
      | id: node.id,
        file: node.moduledoc_file || "nofile",
        line: node.moduledoc_line
    }

    %{autolink_doc(node, module_config, highlight_opts) | docs_groups: docs_groups}
  end

  defp autolink_doc(%{doc: nil} = node, _config, _highlight_opts), do: node

  defp autolink_doc(%{doc: doc} = node, config, highlight_opts) do
    doc =
      doc
      |> config.language.autolink_doc(config)
      |> Markdown.ExDoc.DocAST.highlight(config.language, highlight_opts)

    %{node | doc: doc}
  end

  defp autolink_extra(%Markdown.ExDoc.URLNode{} = extra, _config, _highlight_opts), do: extra

  defp autolink_extra(%Markdown.ExDoc.ExtraNode{doc: nil} = extra, _config, _highlight_opts),
    do: extra

  defp autolink_extra(
         %Markdown.ExDoc.ExtraNode{doc: doc, source_path: source_path, id: id} = extra,
         base_config,
         highlight_opts
       ) do
    extra_config = %{
      base_config
      | file: source_path || "nofile",
        id: id,
        language: base_config.language
    }

    doc =
      doc
      |> base_config.language.autolink_doc(extra_config)
      |> Markdown.ExDoc.DocAST.highlight(base_config.language, highlight_opts)

    %{extra | doc: doc}
  end

  defp id(%{id: mod_id}, %{id: "c:" <> id}) do
    "c:" <> mod_id <> "." <> id
  end

  defp id(%{id: mod_id}, %{id: "t:" <> id}) do
    "t:" <> mod_id <> "." <> id
  end

  defp id(%{id: mod_id}, %{id: id}) do
    mod_id <> "." <> id
  end

  defp extra_paths(extras) do
    Enum.reduce(extras, %{}, fn
      %Markdown.ExDoc.URLNode{}, acc ->
        acc

      %Markdown.ExDoc.ExtraNode{source_path: source_path, id: id}, acc
      when is_binary(source_path) ->
        base = Path.basename(source_path)
        Map.put(acc, base, id)

      _other, acc ->
        acc
    end)
  end

  defp ensure_refs_started do
    case Refs.start_link([]) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end
  end
end
