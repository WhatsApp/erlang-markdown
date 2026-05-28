defmodule ExDoc.Formatter.HTML.Templates do
  @moduledoc false
  require EEx

  alias ExDoc.DocAST
  alias ExDoc.Formatter.HTML.Assets

  @template_dir Path.expand("templates", __DIR__)

  EEx.function_from_file(
    :def,
    :head_template,
    Path.join(@template_dir, "head_template.eex"),
    [:config, :title, :noindex],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :footer_template,
    Path.join(@template_dir, "footer_template.eex"),
    [:config, :source_path],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :sidebar_template,
    Path.join(@template_dir, "sidebar_template.eex"),
    [:config, :type],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :search_template,
    Path.join(@template_dir, "search_template.eex"),
    [:config],
    trim: true
  )

  @spec index_template(map(), [ExDoc.ModuleNode.t()], [ExDoc.ExtraNode.t() | ExDoc.URLNode.t()]) ::
          String.t()
  def index_template(config, modules, extras \\ []) do
    """
    #{head_template(config, "API Reference", false)}
    #{sidebar_template(config, :extra)}
          <h1>#{h(config.project)} <small>v#{h(config.version)}</small></h1>
          <p class="project-main">Documentation entry point: <code>#{h(config.main)}</code></p>
          #{source_link(config)}
          #{extras_section(extras)}
          #{modules_section(modules)}
    #{footer_template(config, nil)}
    """
  end

  @spec module_template(map(), ExDoc.ModuleNode.t(), [
          ExDoc.ExtraNode.t() | ExDoc.URLNode.t()
        ]) :: String.t()
  def module_template(config, module, extras \\ []) do
    groups =
      module.docs_groups
      |> Enum.map(&docs_group_template/1)
      |> Enum.join("\n")

    """
    #{head_template(config, module.title, false)}
    #{sidebar_template(config, module.type)}
          <nav class="breadcrumbs">#{breadcrumb_links(config, extras)}</nav>
          <h1>#{h(module.title)}</h1>
          #{module_source_link(module)}
          #{doc_block(module.doc)}
    #{groups}
    #{footer_template(config, module.source_path)}
    """
  end

  @spec extra_template(map(), ExDoc.ExtraNode.t()) :: String.t()
  def extra_template(config, extra) do
    """
    #{head_template(config, extra.title, false)}
    #{sidebar_template(config, extra.type)}
          <nav class="breadcrumbs"><a href="index.html">#{h(config.project)}</a></nav>
          <h1>#{extra_title(extra)}</h1>
          #{extra_source_link(extra)}
          #{doc_block(extra.doc)}
    #{footer_template(config, extra.source_path)}
    """
  end

  @doc """
  Builds the `sidebarNodes=` JS payload consumed by the HTML bundle.

  Mirrors upstream `ExDoc.Formatter.HTML.Templates.create_sidebar_items/4`:
  modules/tasks become navigation node groups, extras (and external URL nodes)
  become the "extras" list, prefixed by the synthetic API Reference entry.
  """
  @spec create_sidebar_items(map(), [ExDoc.ModuleNode.t()], [ExDoc.ModuleNode.t()], [
          ExDoc.ExtraNode.t() | ExDoc.URLNode.t()
        ]) :: iodata()
  def create_sidebar_items(config, modules, tasks, extras) do
    nodes =
      [modules: modules, tasks: tasks]
      |> Enum.map(&sidebar_module/1)
      |> Map.new()
      |> Map.put(:extras, api_reference(config, modules, tasks) ++ sidebar_extras(extras))

    ["sidebarNodes=" | ExDoc.Utils.to_json(nodes)]
  end

  defp api_reference(%{api_reference: false}, _modules, _tasks), do: []

  defp api_reference(_config, modules, tasks) do
    headers =
      if(modules != [], do: [%{id: "Modules", anchor: "modules"}], else: []) ++
        if(tasks != [], do: [%{id: "Mix Tasks", anchor: "tasks"}], else: [])

    [%{id: "api-reference", title: "API Reference", group: "", headers: headers}]
  end

  defp sidebar_extras(extras) do
    for extra <- extras do
      %{id: id, title: title, group: group} = extra
      item = %{id: to_string(id), title: to_string(title), group: to_string(group)}

      case extra do
        %ExDoc.URLNode{url: url} when is_binary(url) ->
          Map.put(item, :url, url)

        _ ->
          Map.put(item, :headers, headers(extra.doc))
      end
    end
  end

  defp sidebar_module({id, modules}) do
    modules =
      for module <- modules do
        groups =
          case module.docs_groups do
            [] -> []
            entries -> [nodeGroups: Enum.map(entries, &sidebar_entries/1)]
          end

        pairs =
          for key <- [:id, :title, :nested_title, :nested_context],
              value = Map.get(module, key),
              do: {key, value}

        others = [
          deprecated: not is_nil(module.deprecated),
          sections: headers(module.doc || []),
          group: to_string(module.group)
        ]

        Map.new(groups ++ pairs ++ others)
      end

    {id, modules}
  end

  defp sidebar_entries(group) do
    nodes =
      for node <- group.docs do
        id =
          if "struct" in node.annotations do
            node.signature
          else
            if node.name == nil do
              "nil/#{node.arity}"
            else
              "#{node.name}/#{node.arity}"
            end
          end

        deprecated? = not is_nil(node.deprecated)

        %{id: id, title: node.signature, anchor: URI.encode(node.id), deprecated: deprecated?}
      end

    %{key: ExDoc.Utils.text_to_id(group.title), name: group.title, nodes: nodes}
  end

  defp headers(doc) do
    doc
    |> DocAST.extract_headers_with_ids([:h2])
    |> Enum.map(fn {:h2, text, anchor} -> %{id: text, anchor: anchor} end)
  end

  defp favicon_path(%{favicon: favicon}), do: "assets/favicon#{Path.extname(favicon)}"

  defp logo_path(%{logo: logo}), do: "assets/logo#{Path.extname(logo)}"

  defp sidebar_type(:exception), do: "modules"
  defp sidebar_type(:module), do: "modules"
  defp sidebar_type(:behaviour), do: "modules"
  defp sidebar_type(:protocol), do: "modules"
  defp sidebar_type(:task), do: "tasks"
  defp sidebar_type(:search), do: "search"
  defp sidebar_type(:cheatmd), do: "extras"
  defp sidebar_type(:livemd), do: "extras"
  defp sidebar_type(:extra), do: "extras"

  defp breadcrumb_links(config, extras) do
    case Enum.find(extras, &match?(%ExDoc.ExtraNode{id: id} when is_binary(id), &1)) do
      nil ->
        ~s(<a href="index.html">#{h(config.project)}</a>)

      _ ->
        ~s(<a href="index.html">#{h(config.project)}</a>)
    end
  end

  defp extras_section([]), do: ""

  defp extras_section(extras) do
    rendered =
      extras
      |> Enum.map(&extra_link/1)
      |> Enum.join("\n")

    """
    <section class="extras">
      <h2>Pages</h2>
      <ol>
    #{rendered}
      </ol>
    </section>
    """
  end

  defp extra_link(%ExDoc.ExtraNode{} = extra) do
    ~s(<li><a href="#{h(extra.id)}.html">#{h(extra.title)}</a></li>)
  end

  defp extra_link(%ExDoc.URLNode{} = url) do
    ~s(<li><a href="#{h(url.url)}" rel="external">#{h(url.title)}</a></li>)
  end

  defp modules_section([]), do: ""

  defp modules_section(modules) do
    items =
      modules
      |> Enum.map(fn module ->
        ~s(<li><a href="#{h(module.id)}.html">#{h(module.title)}</a></li>)
      end)
      |> Enum.join("\n")

    """
    <section class="modules">
      <h2>Modules</h2>
      <ol>
    #{items}
      </ol>
    </section>
    """
  end

  defp docs_group_template(group) do
    docs =
      group.docs
      |> Enum.map(&doc_template/1)
      |> Enum.join("\n")

    """
          <section class="details-list" id="#{h(group.title)}">
            <h2>#{h(group.title)}</h2>
    #{docs}
          </section>
    """
  end

  defp doc_template(doc) do
    """
            <article class="detail" id="#{h(doc.id)}">
              <header class="detail-header">
                <h3><code>#{h(doc.id)}</code></h3>
                #{doc_source_link(doc)}
              </header>
              <pre class="signature"><code>#{h(doc.signature || doc.id)}</code></pre>
              #{doc_block(doc.doc)}
            </article>
    """
  end

  defp source_link(%{source_url: nil}), do: ""
  defp source_link(%{source_url: ""}), do: ""

  defp source_link(config) do
    ~s(<p class="project-source">Source: <a href="#{h(config.source_url)}">#{h(config.source_url)}</a></p>)
  end

  defp module_source_link(%{source_url: nil}), do: ""

  defp module_source_link(module) do
    ~s(<p class="source-link"><a href="#{h(module.source_url)}">View source</a></p>)
  end

  defp doc_source_link(%{source_url: nil}), do: ""

  defp doc_source_link(doc) do
    ~s(<a class="source-link" href="#{h(doc.source_url)}">Source</a>)
  end

  defp extra_source_link(%{source_url: nil}), do: ""
  defp extra_source_link(%{source_url: ""}), do: ""

  defp extra_source_link(extra) do
    ~s(<p class="source-link"><a href="#{h(extra.source_url)}">View source</a></p>)
  end

  defp doc_block(nil), do: ~s(<p class="doc-empty">No documentation available.</p>)

  defp doc_block(doc) do
    ~s(<div class="doc">#{DocAST.to_html(doc)}</div>)
  end

  defp extra_title(%ExDoc.ExtraNode{title_doc: title_doc})
       when not is_nil(title_doc) and
              not is_binary(title_doc) do
    DocAST.to_html(title_doc)
  end

  defp extra_title(%ExDoc.ExtraNode{title: title}), do: h(title)

  defp h(nil), do: ""

  defp h(value) do
    value
    |> to_string()
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
