defmodule ExDoc.Formatter.HTML do
  @moduledoc false

  alias ExDoc.Formatter.HTML.Assets
  alias ExDoc.Formatter.HTML.Templates

  @spec run(map(), [ExDoc.ModuleNode.t()], [ExDoc.ExtraNode.t() | ExDoc.URLNode.t()]) ::
          %{entrypoint: Path.t(), build: [Path.t()]}
  def run(config, modules, extras \\ []) do
    config = normalize_config(config)
    File.mkdir_p!(config.output)

    asset_files = Assets.copy_dist!(config.output)
    sidebar_items = write_sidebar_items!(config, modules, extras)
    docs_config = write_docs_config!(config)

    extra_files =
      extras
      |> Enum.filter(&match?(%ExDoc.ExtraNode{}, &1))
      |> Enum.map(fn extra ->
        write!(config, "#{extra.id}.html", Templates.extra_template(config, extra))
      end)

    main_id = main_extra_id(config.main, extras)
    main_extra = main_id && Enum.find(extras, &match?(%ExDoc.ExtraNode{id: ^main_id}, &1))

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
      build: asset_files ++ [sidebar_items, docs_config, index | extra_files ++ module_files]
    }
  end

  def before_closing_tag(_format), do: ""

  defp main_extra_id(nil, _extras), do: nil
  defp main_extra_id("", _extras), do: nil

  defp main_extra_id(main, extras) when is_binary(main) do
    target = String.downcase(main)

    case Enum.find(extras, &match?(%ExDoc.ExtraNode{id: ^target}, &1)) do
      %ExDoc.ExtraNode{} -> target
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
  end

  defp normalize_proglang(proglang) when proglang in [:elixir, :erlang], do: proglang
  defp normalize_proglang("elixir"), do: :elixir
  defp normalize_proglang("erlang"), do: :erlang
  defp normalize_proglang(_other), do: :erlang

  defp write_sidebar_items!(config, modules, extras) do
    {modules, tasks} = Enum.split_with(modules, &(&1.type != :task))
    content = Templates.create_sidebar_items(config, modules, tasks, extras)

    # The head template resolves the sidebar payload by glob and takes the
    # first match, so drop any stale digest-named file from a previous run
    # before writing the current one.
    config.output
    |> Path.join("dist/sidebar_items-*.js")
    |> Path.wildcard()
    |> Enum.each(&File.rm!/1)

    write!(config, "dist/sidebar_items-#{digest(content)}.js", content)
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
