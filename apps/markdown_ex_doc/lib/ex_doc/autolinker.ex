defmodule ExDoc.Autolinker do
  @moduledoc false

  # Formatter-agnostic autolinking pass. Mirrors the autolink helpers of
  # upstream `ExDoc.Formatter` (`autolink/5`, `autolink_node/3`,
  # `autolink_doc/4`, `autolink_extra/4`, `id/2`, `extra_paths/1`). Upstream
  # also highlights here via `ExDoc.DocAST.highlight/3`; highlighting (Makeup)
  # is not ported yet, so the pass only resolves references through
  # `language.autolink_doc/2`.

  alias ExDoc.{Autolink, Refs}

  @doc """
  Resolves doc references in every module/extra node.

  Returns `{modules, extras}` with each `:doc` AST autolinked. Only the Erlang
  language is supported today; other `proglang` values pass through unchanged.
  """
  @spec run([ExDoc.ModuleNode.t()], [ExDoc.ExtraNode.t() | ExDoc.URLNode.t()], map()) ::
          {[ExDoc.ModuleNode.t()], [ExDoc.ExtraNode.t() | ExDoc.URLNode.t()]}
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

        modules = Enum.map(modules, &autolink_node(&1, base_config))
        extras = Enum.map(extras, &autolink_extra(&1, base_config))
        {modules, extras}
    end
  end

  defp language_module(config) do
    case Map.get(config, :proglang, :erlang) do
      :erlang -> ExDoc.Language.Erlang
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

  defp autolink_node(node, base_config) do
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

            autolink_doc(child_node, child_config)
          end

        %{autolink_doc(group, autolink_config) | docs: docs}
      end

    module_config = %{
      autolink_config
      | id: node.id,
        file: node.moduledoc_file || "nofile",
        line: node.moduledoc_line
    }

    %{autolink_doc(node, module_config) | docs_groups: docs_groups}
  end

  defp autolink_doc(%{doc: nil} = node, _config), do: node

  defp autolink_doc(%{doc: doc} = node, config) do
    %{node | doc: config.language.autolink_doc(doc, config)}
  end

  defp autolink_extra(%ExDoc.URLNode{} = extra, _config), do: extra

  defp autolink_extra(%ExDoc.ExtraNode{doc: nil} = extra, _config), do: extra

  defp autolink_extra(
         %ExDoc.ExtraNode{doc: doc, source_path: source_path, id: id} = extra,
         base_config
       ) do
    extra_config = %{
      base_config
      | file: source_path || "nofile",
        id: id,
        language: base_config.language
    }

    %{extra | doc: base_config.language.autolink_doc(doc, extra_config)}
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
      %ExDoc.URLNode{}, acc ->
        acc

      %ExDoc.ExtraNode{source_path: source_path, id: id}, acc when is_binary(source_path) ->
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
