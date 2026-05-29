defmodule Markdown.ExDoc.Formatter.HTML do
  @moduledoc false

  alias Markdown.ExDoc.Formatter.HTML.Assets
  alias Markdown.ExDoc.Formatter.HTML.SearchData
  alias Markdown.ExDoc.Formatter.HTML.Templates

  @spec run(map(), [Markdown.ExDoc.ModuleNode.t()], [
          Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()
        ]) ::
          %{entrypoint: Path.t(), build: [Path.t()]}
  def run(config, modules, extras \\ []) do
    config = normalize_config(config)
    {modules, extras} = Markdown.ExDoc.Autolinker.run(modules, extras, config)
    clean_output!(config.output)
    File.mkdir_p!(config.output)

    asset_files = Assets.copy_dist!(config.output)
    sidebar_items = write_sidebar_items!(config, modules, extras)
    search_data = write_search_data!(config, modules, extras)
    search = write!(config, "search.html", Templates.search_template(config))
    docs_config = write_docs_config!(config)
    api_reference = write_api_reference!(config, modules)

    extra_files =
      extras
      |> Enum.filter(&match?(%Markdown.ExDoc.ExtraNode{}, &1))
      |> Enum.map(fn extra ->
        write!(config, "#{extra.id}.html", Templates.extra_template(config, extra))
      end)

    main_id = main_extra_id(config.main, extras)

    main_extra =
      main_id && Enum.find(extras, &match?(%Markdown.ExDoc.ExtraNode{id: ^main_id}, &1))

    index_content =
      cond do
        main_extra ->
          Templates.extra_template(config, main_extra)

        true ->
          Templates.index_template(config, modules, extras)
      end

    index = write!(config, "index.html", index_content)

    module_files =
      Enum.map(modules, fn module ->
        filename = "#{module.id}.html"
        write!(config, filename, Templates.module_template(config, module, extras))
      end)

    %{
      entrypoint: index,
      build:
        (asset_files ++
           [
             sidebar_items,
             search_data,
             docs_config,
             search,
             api_reference,
             index | extra_files ++ module_files
           ])
        |> Enum.reject(&is_nil/1)
    }
  end

  def before_closing_tag(_format), do: ""

  defp main_extra_id(nil, _extras), do: nil
  defp main_extra_id("", _extras), do: nil

  defp main_extra_id(main, extras) when is_binary(main) do
    target = String.downcase(main)

    case Enum.find(extras, &match?(%Markdown.ExDoc.ExtraNode{id: ^target}, &1)) do
      %Markdown.ExDoc.ExtraNode{} -> target
      _ -> nil
    end
  end

  defp normalize_config(config) do
    defaults = %{
      api_reference: true,
      authors: nil,
      before_closing_body_tag: &__MODULE__.before_closing_tag/1,
      before_closing_footer_tag: &__MODULE__.before_closing_tag/1,
      before_closing_head_tag: &__MODULE__.before_closing_tag/1,
      canonical: nil,
      extra_section: "Pages",
      favicon: nil,
      footer: true,
      formatters: ["html"],
      homepage_url: nil,
      language: "en",
      logo: nil,
      main: "api-reference",
      package: nil,
      proglang: :erlang,
      search: [%{name: "Default", help: "In-browser search", url: "search.html?q="}]
    }

    defaults
    |> Map.merge(config)
    |> Map.update!(:formatters, fn formatters ->
      formatters
      |> List.wrap()
      |> Enum.map(&to_string/1)
    end)
    |> Map.update!(:proglang, &normalize_proglang/1)
    |> Map.update!(:before_closing_head_tag, &normalize_callback/1)
    |> Map.update!(:before_closing_body_tag, &normalize_callback/1)
    |> Map.update!(:before_closing_footer_tag, &normalize_callback/1)
  end

  # Mirrors upstream `ExDoc.Formatter.Config.normalize_callback/1`. The
  # before_closing_*_tag hooks (how users inject KaTeX/Mermaid/etc. runtime
  # assets) may arrive as a `{module, function, args}` tuple, a
  # `%{format => html}` map, or an arity-1 function. The templates always call
  # them as `config.before_closing_*_tag.(:html)`, so each form is normalized
  # to an arity-1 function. `nil` (option absent) falls back to the empty
  # default.
  defp normalize_callback({m, f, a}) when is_atom(m) and is_atom(f) and is_list(a) do
    fn format -> apply(m, f, [format | a]) end
  end

  defp normalize_callback(callback) when is_map(callback) do
    fn format -> Map.get(callback, format, "") end
  end

  defp normalize_callback(callback) when is_function(callback, 1) do
    callback
  end

  defp normalize_callback(nil) do
    &__MODULE__.before_closing_tag/1
  end

  defp normalize_proglang(proglang) when proglang in [:elixir, :erlang], do: proglang
  defp normalize_proglang("elixir"), do: :elixir
  defp normalize_proglang("erlang"), do: :erlang
  defp normalize_proglang(_other), do: :erlang

  defp write_sidebar_items!(config, modules, extras) do
    {modules, tasks} = Enum.split_with(modules, &(&1.type != :task))
    content = Templates.create_sidebar_items(config, modules, tasks, extras)
    write_revved!(config, "dist/sidebar_items-*.js", "dist/sidebar_items", content)
  end

  defp write_search_data!(config, modules, extras) do
    content = SearchData.create(modules, extras, config.proglang)
    write_revved!(config, "dist/search_data-*.js", "dist/search_data", content)
  end

  defp write_api_reference!(%{api_reference: false}, _modules), do: nil

  defp write_api_reference!(config, modules) do
    {modules, tasks} = Enum.split_with(modules, &(&1.type != :task))
    write!(config, "api-reference.html", Templates.api_reference_template(config, modules, tasks))
  end

  defp write_revved!(config, stale_pattern, basename, content) do
    # The templates resolve revved payloads by glob and take the first match,
    # so drop stale digest-named files before writing the current one.
    config.output
    |> Path.join(stale_pattern)
    |> Path.wildcard()
    |> Enum.each(&File.rm!/1)

    write!(config, "#{basename}-#{digest(content)}.js", content)
  end

  defp clean_output!(output) do
    File.rm_rf!(Path.join(output, "dist"))

    output
    |> Path.join("*.html")
    |> Path.wildcard()
    |> Enum.each(&File.rm!/1)

    rm_if_exists!(Path.join(output, "docs_config.js"))
  end

  defp rm_if_exists!(path) do
    case File.rm(path) do
      :ok -> :ok
      {:error, :enoent} -> :ok
      {:error, reason} -> raise File.Error, reason: reason, action: "remove", path: path
    end
  end

  defp write_docs_config!(config) do
    content =
      "window.docsConfig={project:#{js_string(config.project)},version:#{js_string(config.version)}};\n"

    write!(config, "docs_config.js", content)
  end

  defp digest(content) do
    content
    |> :erlang.md5()
    |> Base.encode16(case: :upper)
    |> binary_part(0, 8)
  end

  defp js_string(value) do
    escaped =
      value
      |> to_string()
      |> String.replace("\\", "\\\\")
      |> String.replace("\"", "\\\"")

    "\"#{escaped}\""
  end

  defp write!(config, filename, content) do
    path = Path.join(config.output, filename)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
    path
  end
end
