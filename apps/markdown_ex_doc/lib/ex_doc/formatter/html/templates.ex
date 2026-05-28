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

  @spec index_template(map(), [ExDoc.ModuleNode.t()], [ExDoc.ExtraNode.t() | ExDoc.URLNode.t()]) ::
          String.t()
  def index_template(config, modules, extras \\ []) do
    """
    #{head_template(config, "API Reference", false)}
    #{page_open("api-reference", "extras")}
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
    #{page_open("module", "modules")}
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
    #{page_open("extra extra-type-#{h(extra.type)}", "extras")}
          <nav class="breadcrumbs"><a href="index.html">#{h(config.project)}</a></nav>
          <h1>#{extra_title(extra)}</h1>
          #{extra_source_link(extra)}
          #{doc_block(extra.doc)}
    #{footer_template(config, extra.source_path)}
    """
  end

  defp favicon_path(%{favicon: favicon}), do: "assets/favicon#{Path.extname(favicon)}"

  defp page_open(class, type) do
    """
    <div class="body-wrapper">
      <main class="content page-#{class}" id="main" data-type="#{type}">
        <div id="content" class="content-inner">
    """
  end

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
