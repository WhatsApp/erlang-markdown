defmodule Markdown.ExDoc.Formatter.HTML.Templates do
  @moduledoc false
  require EEx

  alias Markdown.ExDoc.DocAST
  alias Markdown.ExDoc.Formatter.HTML.Assets

  import Markdown.ExDoc.Utils, only: [h: 1, text_to_id: 1]

  @template_dir Path.expand("templates", __DIR__)
  @section_header_class_name "section-heading"
  @official_domains ~w(hex.pm hexdocs.pm elixir-lang.org erlang.org)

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

  EEx.function_from_file(
    :def,
    :module_template,
    Path.join(@template_dir, "module_template.eex"),
    [:config, :module],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :summary_template,
    Path.join(@template_dir, "summary_template.eex"),
    [:name, :nodes],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :detail_template,
    Path.join(@template_dir, "detail_template.eex"),
    [:node, :module],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :api_reference_entry_template,
    Path.join(@template_dir, "api_reference_entry_template.eex"),
    [:module_node],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :api_reference_template,
    Path.join(@template_dir, "api_reference_template.eex"),
    [:config, :modules, :tasks],
    trim: true
  )

  @spec index_template(map(), [Markdown.ExDoc.ModuleNode.t()], [
          Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()
        ]) ::
          String.t()
  def index_template(config, modules, _extras \\ []) do
    {modules, tasks} = Enum.split_with(modules, &(&1.type != :task))
    api_reference_template(config, modules, tasks)
  end

  @spec redirect_template(map(), String.t()) :: String.t()
  def redirect_template(config, target) do
    """
    <!DOCTYPE html>
    <html>
      <head>
        <meta charset="utf-8">
        <title>#{h(config.project)} v#{h(config.version)} — Documentation</title>
        <meta http-equiv="refresh" content="0; url=#{h(target)}">
        <meta name="generator" content="markdown_ex_doc v#{Markdown.ExDoc.version()}">
      </head>
      <body></body>
    </html>
    """
  end

  @spec module_template(map(), Markdown.ExDoc.ModuleNode.t(), [
          Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()
        ]) :: String.t()
  def module_template(config, module, _extras), do: module_template(config, module)

  @spec extra_template(map(), Markdown.ExDoc.ExtraNode.t(), [
          Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()
        ]) :: String.t()
  def extra_template(config, extra, extras \\ []) do
    """
    #{head_template(config, extra.title, false)}
    #{sidebar_template(config, extra.type)}
    <div id="top-content">
      <div class="heading-with-actions top-heading">
        <h1>#{extra_title(extra)}</h1>
        #{cheatsheet_print_link(extra)}
          #{extra_source_link(extra)}
      </div>

    #{doc_block(extra)}
    </div>

    #{bottom_actions(extra, extras)}
    #{footer_template(config, extra.source_path)}
    """
  end

  @spec not_found_template(map()) :: String.t()
  def not_found_template(config) do
    """
    #{head_template(config, "404", true)}
    #{sidebar_template(config, :extra)}
    <h1>
      <span>Page not found</span>
    </h1>

    <p>Sorry, but the page you were trying to get to, does not exist. You
    may want to try searching this site using the sidebar
    #{api_reference_not_found_link(config)}
    to find what you were looking for.</p>
    #{footer_template(config, nil)}
    """
  end

  @doc """
  Builds the `sidebarNodes=` JS payload consumed by the HTML bundle.

  Mirrors upstream `ExDoc.Formatter.HTML.Templates.create_sidebar_items/4`:
  modules/tasks become navigation node groups, extras (and external URL nodes)
  become the "extras" list, prefixed by the synthetic API Reference entry.
  """
  @spec create_sidebar_items(
          map(),
          [Markdown.ExDoc.ModuleNode.t()],
          [Markdown.ExDoc.ModuleNode.t()],
          [
            Markdown.ExDoc.ExtraNode.t() | Markdown.ExDoc.URLNode.t()
          ]
        ) :: iodata()
  def create_sidebar_items(config, modules, tasks, extras) do
    nodes =
      [modules: modules, tasks: tasks]
      |> Enum.map(&sidebar_module/1)
      |> Map.new()
      |> Map.put(:extras, api_reference(config, modules, tasks) ++ sidebar_extras(extras))

    ["sidebarNodes=" | Markdown.ExDoc.Utils.to_json(nodes)]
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
        %{search_data: search_data} when is_list(search_data) ->
          search_data =
            Enum.map(search_data, fn search_item ->
              %{
                anchor: search_item.anchor,
                id: search_item.title,
                labels: [search_item.type]
              }
            end)

          item
          |> Map.put(:headers, headers(extra.doc))
          |> Map.put(:searchData, search_data)

        %Markdown.ExDoc.URLNode{url: url} when is_binary(url) ->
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

    %{key: Markdown.ExDoc.Utils.text_to_id(group.title), name: group.title, nodes: nodes}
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

  defp extra_source_link(%{source_url: nil}), do: ""
  defp extra_source_link(%{source_url: ""}), do: ""

  defp extra_source_link(extra) do
    """
    <a href="#{h(extra.source_url)}" title="View Source" class="icon-action" rel="help nofollow">
      <i class="ri-code-s-slash-line" aria-hidden="true"></i>
      <span class="sr-only">View Source</span>
    </a>
    """
  end

  defp cheatsheet_print_link(%Markdown.ExDoc.ExtraNode{type: :cheatmd}) do
    """
    <a onclick="window.print()" title="Print Cheatsheet" class="icon-action" rel="print">
      <i class="ri-printer-line" aria-hidden="true"></i>
      <span class="sr-only">Print Cheatsheet</span>
    </a>
    """
  end

  defp cheatsheet_print_link(_extra), do: ""

  defp doc_block(%Markdown.ExDoc.ExtraNode{doc: nil}),
    do: ~s(<p class="doc-empty">No documentation available.</p>)

  defp doc_block(%Markdown.ExDoc.ExtraNode{type: :cheatmd, doc: doc}) do
    doc =
      doc
      |> DocAST.sectionize([:h2, :h3])
      |> render_doc()

    doc
  end

  defp doc_block(%Markdown.ExDoc.ExtraNode{doc: doc}) do
    render_doc(doc)
  end

  defp doc_block(nil), do: ~s(<p class="doc-empty">No documentation available.</p>)

  defp doc_block(doc) do
    render_doc(doc)
  end

  defp bottom_actions(extra, extras) do
    pages = Enum.filter(extras, &match?(%Markdown.ExDoc.ExtraNode{}, &1))
    index = Enum.find_index(pages, &(&1.id == extra.id))

    if is_nil(index) do
      ""
    else
      previous = if index > 0, do: Enum.at(pages, index - 1)
      next = if index < length(pages) - 1, do: Enum.at(pages, index + 1)

      """
      <div class="bottom-actions" id="bottom-actions">
        <div class="bottom-actions-item">
      #{bottom_action(previous, :prev)}
        </div>
        <div class="bottom-actions-item">
      #{bottom_action(next, :next)}
        </div>
      </div>
      """
    end
  end

  defp bottom_action(nil, _direction), do: ""

  defp bottom_action(extra, :prev) do
    """
        <a href="#{enc(extra.id)}.html" class="bottom-actions-button" rel="prev">
          <span class="subheader">
            ← Previous Page
          </span>
          <span class="title">
    #{bottom_action_title(extra)}
          </span>
        </a>
    """
  end

  defp bottom_action(extra, :next) do
    """
        <a href="#{enc(extra.id)}.html" class="bottom-actions-button" rel="next">
          <span class="subheader">
            Next Page →
          </span>
          <span class="title">
    #{bottom_action_title(extra)}
          </span>
        </a>
    """
  end

  defp bottom_action_title(%Markdown.ExDoc.ExtraNode{title_doc: title_doc})
       when not is_nil(title_doc) and not is_binary(title_doc) do
    title_doc |> DocAST.text() |> h()
  end

  defp bottom_action_title(%Markdown.ExDoc.ExtraNode{title: title}), do: h(title)

  defp api_reference_not_found_link(%{api_reference: false}), do: ""

  defp api_reference_not_found_link(_config) do
    ~s(\n  or using our <a href="api-reference.html">API Reference</a> page\n)
  end

  defp extra_title(%Markdown.ExDoc.ExtraNode{title_doc: title_doc})
       when not is_nil(title_doc) and
              not is_binary(title_doc) do
    DocAST.to_html(title_doc)
  end

  defp extra_title(%Markdown.ExDoc.ExtraNode{title: title}), do: h(title)

  defp enc(binary), do: Markdown.ExDoc.Utils.h(URI.encode(binary))

  @doc """
  Get the pretty name of a function node.
  """
  def pretty_type(%{type: type}) do
    Atom.to_string(type)
  end

  @doc """
  Returns the title with `<wbr />` after each full stop.
  """
  def breakable_module_title(title) when is_binary(title) do
    String.replace(title, ".", ".<wbr />")
  end

  @doc """
  Returns the HTML formatted title for the module page.
  """
  def module_type(%{type: :task}), do: ""
  def module_type(%{type: :module}), do: ""
  def module_type(%{type: type}), do: "<small>#{type}</small>"

  @doc """
  Renders a "Copy Markdown" link if the markdown formatter is enabled.
  """
  def copy_markdown_link(config, path) do
    if "markdown" in config.formatters do
      """
      <a href="#{enc(path)}" title="Copy Markdown (hold Ctrl/Cmd and click it to open as Markdown)" class="copy-markdown icon-action" rel="help">
        <i class="ri-markdown-line" aria-hidden="true"></i>
        <span class="sr-only">Copy Markdown</span>
      </a>
      """
    else
      ""
    end
  end

  @doc """
  Renders the document in the page.
  """
  def render_doc(nil), do: ""

  def render_doc(ast) do
    ast
    |> add_fancy_anchors()
    |> add_nofollow()
    |> DocAST.to_html()
  end

  defp add_nofollow(ast) do
    DocAST.map_tags(ast, fn
      {:a, attrs, inner, meta} ->
        href = Keyword.get(attrs, :href, "")

        if nofollow?(href) do
          {:a, Keyword.put(attrs, :rel, "nofollow"), inner, meta}
        else
          {:a, attrs, inner, meta}
        end

      other ->
        other
    end)
  end

  defp nofollow?(href) do
    uri = URI.parse(href)
    uri.scheme in ["http", "https"] and not official_host?(uri.host)
  end

  defp official_host?(nil), do: false

  defp official_host?(host) do
    Enum.any?(@official_domains, fn domain ->
      host == domain or String.ends_with?(host, "." <> domain)
    end)
  end

  defp add_fancy_anchors(ast) do
    DocAST.map_tags(ast, fn
      {tag, attrs, inner, meta} = ast
      when tag in [:h2, :h3] and not is_map_key(meta, :verbatim) ->
        if id = Keyword.get(attrs, :id) do
          attrs =
            Keyword.update(
              attrs,
              :class,
              @section_header_class_name,
              &(&1 <> " " <> @section_header_class_name)
            )

          {tag, attrs,
           [
             {:a, [href: "##{id}", class: "hover-link"],
              [
                {:i, [class: "ri-link-m", "aria-hidden": "true"], [], %{}}
              ], %{}},
             {:span, [class: "text"], inner, %{}}
           ], meta}
        else
          ast
        end

      ast ->
        ast
    end)
  end
end
