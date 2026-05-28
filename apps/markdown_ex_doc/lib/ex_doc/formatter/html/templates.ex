defmodule ExDoc.Formatter.HTML.Templates do
  @moduledoc false

  alias ExDoc.DocAST

  @spec index_template(map(), [ExDoc.ModuleNode.t()]) :: String.t()
  def index_template(config, modules) do
    module_items =
      modules
      |> Enum.map(fn module ->
        ~s(<li><a href="#{h(module.id)}.html">#{h(module.title)}</a></li>)
      end)
      |> Enum.join("\n")

    """
    <!DOCTYPE html>
    <html lang="#{h(config.language)}">
      <head>
        <meta charset="utf-8" />
        <title>#{h(config.project)} v#{h(config.version)}</title>
      </head>
      <body class="ex-doc">
        <main class="content">
          <h1>#{h(config.project)} <small>v#{h(config.version)}</small></h1>
          <p class="project-main">Documentation entry point: <code>#{h(config.main)}</code></p>
          #{source_link(config)}
          <section class="modules">
            <h2>Modules</h2>
            <ol>
    #{module_items}
            </ol>
          </section>
        </main>
      </body>
    </html>
    """
  end

  @spec module_template(map(), ExDoc.ModuleNode.t()) :: String.t()
  def module_template(config, module) do
    groups =
      module.docs_groups
      |> Enum.map(&docs_group_template/1)
      |> Enum.join("\n")

    """
    <!DOCTYPE html>
    <html lang="#{h(config.language)}">
      <head>
        <meta charset="utf-8" />
        <title>#{h(module.title)} - #{h(config.project)} v#{h(config.version)}</title>
      </head>
      <body class="ex-doc module-page">
        <main class="content">
          <nav class="breadcrumbs"><a href="index.html">#{h(config.project)}</a></nav>
          <h1>#{h(module.title)}</h1>
          #{module_source_link(module)}
          #{doc_block(module.doc)}
    #{groups}
        </main>
      </body>
    </html>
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

  defp doc_block(nil), do: ~s(<p class="doc-empty">No documentation available.</p>)

  defp doc_block(doc) do
    ~s(<div class="doc">#{DocAST.to_html(doc)}</div>)
  end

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
