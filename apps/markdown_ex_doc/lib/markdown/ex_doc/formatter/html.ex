defmodule Markdown.ExDoc.Formatter.HTML do
  @moduledoc false

  alias Markdown.ExDoc.Formatter
  alias Markdown.ExDoc.Formatter.HTML.Assets
  alias Markdown.ExDoc.Formatter.HTML.SearchData
  alias Markdown.ExDoc.Formatter.HTML.Templates

  @assets_dir "assets"

  def autolink_options, do: [extension: ".html"]

  # Mirrors upstream `ExDoc.Formatter.HTML.run/3`, including the file list it
  # returns for the `.build` manifest. Direct callers using the legacy map
  # configuration still receive an autolink pass here.
  @spec run(map(), [Markdown.ExDoc.ModuleNode.t()], [
          Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()
        ]) ::
          %{entrypoint: Path.t(), build: [Path.t()]}
  def run(config, project_nodes, extras \\ []) do
    config = normalize_config(config)

    if config.main == "index" do
      raise ArgumentError,
            ~S("main" cannot be set to "index", otherwise it will recursively link to itself)
    end

    {project_nodes, extras} =
      if match?(%Formatter.Config{}, config) do
        {project_nodes, extras}
      else
        Markdown.ExDoc.Autolinker.run(project_nodes, extras, config)
      end

    main_id = main_extra_id(config.main, extras)
    config = if main_id, do: %{config | main: main_id}, else: config

    File.mkdir_p!(config.output)

    static_files =
      Formatter.copy_assets(config.assets, config.output) ++
        Formatter.copy_assets(additional_assets(config), config.output)

    search_data = generate_search_data(config, project_nodes, extras)

    {modules, tasks} = Enum.split_with(project_nodes, &(&1.type != :task))

    all_files =
      search_data ++
        static_files ++
        generate_sidebar_items(config, modules, tasks, extras) ++
        generate_api_reference(config, modules, tasks) ++
        generate_extras(config, extras) ++
        Formatter.copy_favicon(config, Path.join(@assets_dir, "favicon")) ++
        Formatter.copy_logo(config, Path.join(@assets_dir, "logo")) ++
        generate_search(config) ++
        generate_not_found(config) ++
        generate_list(config, modules) ++
        generate_list(config, tasks) ++
        generate_redirects(config, ".html")

    entrypoint = config.output |> Path.join("index.html") |> Path.relative_to_cwd()
    %{entrypoint: entrypoint, build: all_files}
  end

  defp generate_not_found(config) do
    filename = "404.html"
    config = set_canonical_url(config, filename)
    write!(config, filename, Templates.not_found_template(config))
    [filename]
  end

  defp generate_search(config) do
    filename = "search.html"
    config = set_canonical_url(config, filename)
    write!(config, filename, Templates.search_template(config))
    [filename]
  end

  defp generate_sidebar_items(config, modules, tasks, extras) do
    content = Templates.create_sidebar_items(config, modules, tasks, extras)
    path = "dist/sidebar_items-#{digest(content)}.js"
    write!(config, path, content)
    [path]
  end

  defp generate_search_data(config, linked, extras) do
    content = SearchData.create(linked, extras, config.proglang)
    path = "dist/search_data-#{digest(content)}.js"
    write!(config, path, content)
    [path]
  end

  defp digest(content) do
    content
    |> :erlang.md5()
    |> Base.encode16(case: :upper)
    |> binary_part(0, 8)
  end

  defp generate_extras(config, extras) do
    generated_extras =
      extras
      |> Enum.filter(&match?(%Markdown.ExDoc.ExtraNode{}, &1))
      |> Enum.map(fn node ->
        filename = "#{node.id}.html"
        output = Path.join(config.output, filename)
        config = set_canonical_url(config, filename)
        html = Templates.extra_template(config, node, extras)

        if File.regular?(output) do
          Markdown.ExDoc.warn("file #{Path.relative_to_cwd(output)} already exists", [])
        end

        File.write!(output, html)
        filename
      end)

    generated_extras ++ copy_extras(config, extras)
  end

  # As upstream, copied Livebook sources are recorded by their full output path.
  defp copy_extras(config, extras) do
    for %Markdown.ExDoc.ExtraNode{source_path: source_path, id: id} when source_path != nil <-
          extras,
        ext = source_path |> Path.extname() |> String.downcase(),
        ext == ".livemd" do
      output = Path.join(config.output, "#{id}#{ext}")
      File.copy!(source_path, output)
      output
    end
  end

  defp additional_assets(config) do
    [
      {Assets.dist(config.proglang), "dist"},
      {Assets.fonts(), "dist"}
    ]
  end

  defp generate_api_reference(%{api_reference: false}, _modules, _tasks), do: []

  defp generate_api_reference(config, modules, tasks) do
    filename = "api-reference.html"
    output = Path.join(config.output, filename)
    config = set_canonical_url(config, filename)
    html = Templates.api_reference_template(config, modules, tasks)

    if File.regular?(output) do
      Markdown.ExDoc.warn("file #{Path.relative_to_cwd(output)} already exists", [])
    end

    File.write!(output, html)
    [filename]
  end

  defp generate_redirects(config, ext) do
    config.redirects
    |> Map.new()
    |> Map.put_new("index", config.main)
    |> Enum.map(fn {from, to} ->
      unless is_binary(from),
        do: raise("expected a string for the source of a redirect, got: #{inspect(from)}")

      unless is_binary(to),
        do: raise("expected a string for the destination of a redirect, got: #{inspect(to)}")

      source = from <> ext

      destination =
        case String.split(to, "#", parts: 2) do
          [to, anchor] -> to <> ext <> "#" <> anchor
          _ -> to <> ext
        end

      generate_redirect(config, source, destination)

      source
    end)
  end

  defp generate_redirect(config, filename, redirect_to) do
    without_anchor = redirect_to |> String.split("#") |> hd()

    unless config.output |> Path.join(without_anchor) |> case_sensitive_file_regular?() do
      Markdown.ExDoc.warn("#{filename} redirects to #{redirect_to}, which does not exist", [])
    end

    write!(config, filename, Templates.redirect_template(config, redirect_to))
  end

  defp case_sensitive_file_regular?(path) do
    if File.regular?(path) do
      files = path |> Path.dirname() |> File.ls!()
      Path.basename(path) in files
    else
      false
    end
  end

  defp generate_list(config, nodes) do
    nodes
    |> Task.async_stream(&generate_module_page(config, &1), timeout: :infinity)
    |> Enum.map(&elem(&1, 1))
  end

  defp generate_module_page(config, module_node) do
    filename = "#{module_node.id}.html"
    config = set_canonical_url(config, filename)
    write!(config, filename, Templates.module_template(config, module_node))
    filename
  end

  defp set_canonical_url(config, filename) do
    if config.canonical do
      canonical_url =
        config.canonical
        |> String.trim_trailing("/")
        |> Kernel.<>("/" <> filename)

      Map.put(config, :canonical, canonical_url)
    else
      config
    end
  end

  def before_closing_tag(_format), do: ""

  defp main_extra_id(nil, _extras), do: nil
  defp main_extra_id("", _extras), do: nil

  defp main_extra_id(main, extras) when is_atom(main),
    do: main_extra_id(Atom.to_string(main), extras)

  defp main_extra_id(main, extras) when is_binary(main) do
    candidates =
      [
        main,
        String.downcase(main),
        main |> Path.basename() |> Path.rootname() |> Markdown.ExDoc.Utils.text_to_id()
      ]
      |> Enum.uniq()

    case Enum.find(extras, &main_extra?(&1, main, candidates)) do
      %Markdown.ExDoc.ExtraNode{id: id} -> id
      _ -> nil
    end
  end

  defp main_extra?(%Markdown.ExDoc.ExtraNode{id: id, source_path: source_path}, main, candidates) do
    id in candidates or
      (is_binary(source_path) and
         (source_path == main or Path.basename(source_path) == Path.basename(main)))
  end

  defp main_extra?(_extra, _main, _candidates), do: false

  defp normalize_config(config) do
    defaults = %{
      api_reference: true,
      api_reference_noindex: false,
      assets: %{},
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
      redirects: %{},
      source_url: nil,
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

  defp write!(config, filename, content) do
    path = Path.join(config.output, filename)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
    path
  end
end
