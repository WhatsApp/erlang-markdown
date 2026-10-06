defmodule Markdown.ExDoc.Formatter.EPUB do
  @moduledoc false

  @mimetype "application/epub+zip"
  @assets_dir "OEBPS/assets"

  alias __MODULE__.{Assets, Templates}
  alias Markdown.ExDoc.Formatter

  def autolink_options, do: [extension: ".xhtml", highlight_tag: "samp"]

  @spec run(
          map(),
          [Markdown.ExDoc.ModuleNode.t()],
          [Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()]
        ) :: %{entrypoint: Path.t(), build: [Path.t()]}
  def run(config, modules, extras) when is_map(config) do
    config = normalize_config(config)

    {modules, extras} =
      if match?(%Formatter.Config{}, config) do
        {modules, extras}
      else
        Markdown.ExDoc.Autolinker.run(modules, extras, config)
      end

    page_extras = Enum.filter(extras, &match?(%Markdown.ExDoc.ExtraNode{}, &1))

    File.rm_rf!(config.output)
    File.mkdir_p!(Path.join(config.output, "OEBPS"))

    static_files =
      Formatter.copy_assets(config.assets, Path.join(config.output, "OEBPS")) ++
        Formatter.copy_assets(additional_assets(config), config.output)

    Formatter.copy_logo(config, Path.join(@assets_dir, "logo"))
    Formatter.copy_cover(config, Path.join(@assets_dir, "cover"))

    {modules, tasks} = Enum.split_with(modules, &(&1.type != :task))
    generate_content(config, modules, tasks, page_extras, static_files)
    generate_nav(config, modules, tasks, page_extras)
    generate_title(config)
    generate_extras(config, page_extras)
    generate_modules(config, modules)
    generate_modules(config, tasks)

    {:ok, epub} = generate_epub(config.output)
    File.rm_rf!(config.output)
    entrypoint = Path.relative_to_cwd(epub)
    %{entrypoint: entrypoint, build: [entrypoint]}
  end

  defp normalize_config(config) do
    defaults = %{
      assets: [],
      authors: nil,
      before_closing_body_tag: &__MODULE__.before_closing_tag/1,
      before_closing_head_tag: &__MODULE__.before_closing_tag/1,
      cover: nil,
      ext: ".xhtml",
      highlight_opts: [highlight_tag: "samp"],
      language: "en",
      logo: nil,
      proglang: :erlang
    }

    config =
      defaults
      |> Map.merge(config)
      |> Map.update!(:assets, &normalize_assets/1)
      |> Map.update!(:proglang, &normalize_proglang/1)
      |> Map.update!(:before_closing_head_tag, &normalize_callback/1)
      |> Map.update!(:before_closing_body_tag, &normalize_callback/1)

    %{config | output: Path.join(config.output, config.project)}
  end

  def before_closing_tag(_format), do: ""

  defp normalize_assets(nil), do: []
  defp normalize_assets(assets) when is_map(assets), do: Map.to_list(assets)
  defp normalize_assets(assets) when is_list(assets), do: assets

  defp normalize_proglang(proglang) when proglang in [:elixir, :erlang], do: proglang
  defp normalize_proglang("elixir"), do: :elixir
  defp normalize_proglang("erlang"), do: :erlang
  defp normalize_proglang(_other), do: :erlang

  defp normalize_callback({m, f, a}) when is_atom(m) and is_atom(f) and is_list(a) do
    fn format -> apply(m, f, [format | a]) end
  end

  defp normalize_callback(callback) when is_map(callback) do
    fn format -> Map.get(callback, format, "") end
  end

  defp normalize_callback(callback) when is_function(callback, 1), do: callback
  defp normalize_callback(nil), do: &__MODULE__.before_closing_tag/1

  defp generate_extras(config, extras) do
    for %Markdown.ExDoc.ExtraNode{} = node <- extras do
      output = Path.join([config.output, "OEBPS", "#{node.id}.xhtml"])
      File.write!(output, Templates.extra_template(config, node))
    end
  end

  defp generate_content(config, modules, tasks, extras, static_files) do
    uuid = "urn:uuid:#{uuid(config)}"
    datetime = format_datetime()

    static_files =
      for name <- static_files,
          String.contains?(name, "OEBPS"),
          media_type = Templates.media_type(Path.extname(name)),
          do: {Path.relative_to(name, "OEBPS"), media_type}

    content =
      Templates.content_template(config, modules, tasks, extras, uuid, datetime, static_files)

    File.write!(Path.join([config.output, "OEBPS", "content.opf"]), content)
  end

  defp generate_nav(config, modules, tasks, extras) do
    content =
      Templates.nav_template(
        config,
        group_by_group(modules),
        group_by_group(tasks),
        group_by_group(extras)
      )

    File.write!(Path.join([config.output, "OEBPS", "nav.xhtml"]), content)
  end

  defp group_by_group([]), do: []

  defp group_by_group(nodes) do
    nodes
    |> Enum.chunk_by(& &1.group)
    |> Enum.map(&{hd(&1).group, &1})
  end

  defp generate_title(config) do
    File.write!(
      Path.join([config.output, "OEBPS", "title.xhtml"]),
      Templates.title_template(config)
    )
  end

  defp generate_modules(config, nodes) do
    nodes
    |> Task.async_stream(
      fn module_node ->
        content = Templates.module_template(config, module_node)
        File.write!(Path.join([config.output, "OEBPS", "#{module_node.id}.xhtml"]), content)
      end,
      timeout: :infinity
    )
    |> Enum.map(fn {:ok, result} -> result end)
  end

  defp generate_epub(output) do
    :zip.create(
      String.to_charlist("#{output}.epub"),
      [{~c"mimetype", @mimetype} | files_to_add(output)],
      compress: ~w[.css .xhtml .html .ncx .js .opf .jpg .png .xml]c
    )
  end

  defp additional_assets(config) do
    [
      {Assets.dist(config.proglang), "OEBPS/dist"},
      {Assets.metainfo(), "META-INF"}
    ]
  end

  defp files_to_add(path) do
    Enum.reduce(Path.wildcard(Path.join(path, "**/*")), [], fn file, acc ->
      case File.read(file) do
        {:ok, bin} ->
          [{file |> Path.relative_to(path) |> String.to_charlist(), bin} | acc]

        {:error, _} ->
          acc
      end
    end)
  end

  defp format_datetime do
    # Honor SOURCE_DATE_EPOCH for reproducible package metadata, as upstream does.
    {{year, month, day}, {hour, min, sec}} =
      with epoch when is_binary(epoch) <- System.get_env("SOURCE_DATE_EPOCH"),
           {seconds, ""} <- Integer.parse(epoch) do
        :calendar.system_time_to_universal_time(seconds, :second)
      else
        _ -> :calendar.universal_time()
      end

    list = [year, month, day, hour, min, sec]

    "~4..0B-~2..0B-~2..0BT~2..0B:~2..0B:~2..0BZ"
    |> :io_lib.format(list)
    |> IO.iodata_to_binary()
  end

  # Match upstream's stable identifier for a given project and version.
  defp uuid(config) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2),
      e::binary-size(6)>> = :erlang.md5("#{config.project} #{config.version}")

    Enum.map_join([a, b, c, d, e], <<45>>, &Base.encode16(&1, case: :lower))
  end
end
