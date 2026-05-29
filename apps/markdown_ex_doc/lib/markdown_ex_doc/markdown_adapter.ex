defmodule MarkdownExDoc.MarkdownAdapter do
  @moduledoc false

  @type ast :: term()
  @type message :: {atom(), non_neg_integer(), String.t()}

  @admonition_classes ~w(warning error info tip neutral)

  @spec available?() :: boolean()
  def available? do
    Code.ensure_loaded?(:markdown)
  end

  @spec to_ast(String.t(), keyword()) :: ast()
  def to_ast(text, opts \\ []) when is_binary(text) and is_list(opts) do
    case as_ast(text, opts) do
      {:ok, ast, messages} ->
        print_messages(messages, opts)
        ast

      {:error, ast, messages} ->
        print_messages(messages, opts)
        ast
    end
  end

  @spec as_ast(String.t(), keyword()) :: {:ok | :error, ast(), [message()]}
  def as_ast(text, opts \\ []) when is_binary(text) and is_list(opts) do
    case apply(:markdown, :to_mdast, [text, parse_options(opts)]) do
      {:ok, mdast} ->
        {:ok, mdast_to_ast(mdast), []}

      {:error, message} ->
        {:error, [], [format_message(message)]}
    end
  end

  defp parse_options(opts) do
    extend = if Keyword.get(opts, :gfm, true), do: :gfm, else: :default

    construct_overrides =
      if Keyword.get(opts, :math, true) do
        [{:math_text, true}, {:math_flow, true}]
      else
        []
      end

    constructs =
      apply(:markdown_construct_options, :new, [construct_overrides, %{extend: extend}])

    apply(:markdown_parse_options, :new, [
      [{:constructs, constructs}],
      %{extend: extend}
    ])
  end

  defp print_messages(messages, opts) do
    for {_severity, line, message} <- messages do
      IO.warn(message, file: Keyword.get(opts, :file, "nofile"), line: line)
    end
  end

  defp format_message(message) do
    {:error, 1, inspect(message)}
  end

  defp mdast_to_ast({:markdown_mdast_node, inner, _annotations}) do
    definitions = collect_definitions(inner, %{})

    inner
    |> mdast_to_ast(%{definitions: definitions})
    |> fixup()
  end

  defp mdast_to_ast({:markdown_mdast_node, inner, _annotations}, ctx) do
    mdast_to_ast(inner, ctx)
  end

  defp mdast_to_ast({:markdown_mdast_root, children, _position}, ctx) do
    children_to_ast(children, ctx)
  end

  defp mdast_to_ast({:markdown_mdast_paragraph, children, _position}, ctx) do
    {:p, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_delete, children, _position}, ctx) do
    {:del, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_heading, children, _position, depth}, ctx) do
    {String.to_atom("h#{depth}"), [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_text, value, _position}, _ctx) do
    value
  end

  defp mdast_to_ast({:markdown_mdast_emphasis, children, _position}, ctx) do
    {:em, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_strong, children, _position}, ctx) do
    {:strong, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_inline_code, value, _position}, _ctx) do
    # Match EarmarkParser, which tags inline code spans with class="inline"
    # (ExDoc's HTML stylesheet targets `code.inline`). Block/fenced code goes
    # through the separate :markdown_mdast_code clause below.
    {:code, [class: "inline"], [value], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_code, value, _position, lang, _meta}, _ctx) do
    attrs =
      case option_value(lang) do
        nil -> []
        language -> [class: language]
      end

    {:pre, [], [{:code, attrs, [value], %{}}], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_blockquote, children, _position}, ctx) do
    {:blockquote, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_list, children, _position, ordered?, start, _spread}, ctx) do
    tag = if ordered?, do: :ol, else: :ul

    attrs =
      if ordered? and option_value(start) not in [nil, 1],
        do: [start: option_value(start)],
        else: []

    {tag, attrs, children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(
         {:markdown_mdast_list_item, children, _position, _spread, checked},
         ctx
       ) do
    attrs =
      case option_value(checked) do
        nil -> []
        true -> [class: "checked"]
        false -> [class: "unchecked"]
      end

    {:li, attrs, children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_link, children, _position, url, title}, ctx) do
    attrs = optional_attr([href: url], :title, option_value(title))
    {:a, attrs, children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_image, _position, alt, url, title}, _ctx) do
    attrs = optional_attr([src: url, alt: alt], :title, option_value(title))
    {:img, attrs, [], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_thematic_break, _position}, _ctx) do
    {:hr, [], [], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_break, _position}, _ctx) do
    {:br, [], [], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_html, value, _position}, _ctx) do
    case Regex.run(~r/\A<!--(.*)-->\z/s, value) do
      [_, content] -> {:comment, [], [content], %{comment: true}}
      _ -> value
    end
  end

  defp mdast_to_ast({:markdown_mdast_inline_math, value, _position}, _ctx) do
    "$#{value}$"
  end

  defp mdast_to_ast({:markdown_mdast_math, value, _position, _meta}, _ctx) do
    "$$\n#{value}\n$$"
  end

  defp mdast_to_ast({:markdown_mdast_table, children, _position, align}, ctx) do
    [header_row | body_rows] = vec_to_list(children)
    aligns = vec_to_list(align)

    {:table, [],
     [
       {:thead, [], [render_table_row(header_row, aligns, :th, ctx)], %{}},
       {:tbody, [], Enum.map(body_rows, &render_table_row(&1, aligns, :td, ctx)), %{}}
     ], %{}}
  end

  defp mdast_to_ast(
         {:markdown_mdast_footnote_reference, _position, identifier, _label},
         _ctx
       ) do
    href = "#fn:" <> identifier
    backref = "fnref:" <> identifier

    {:a, [href: href, id: backref, class: "footnote", title: "see footnote"], [identifier], %{}}
  end

  defp mdast_to_ast(
         {:markdown_mdast_footnote_definition, children, _position, identifier, _label},
         ctx
       ) do
    {:section, [class: "footnote-definition", id: "fn:" <> identifier],
     children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(
         {:markdown_mdast_definition, _position, _url, _title, _identifier, _label},
         _ctx
       ) do
    []
  end

  defp mdast_to_ast(
         {:markdown_mdast_link_reference, children, _position, _kind, identifier, _label},
         ctx
       ) do
    case Map.get(ctx.definitions, String.downcase(identifier)) do
      {url, title} ->
        attrs = optional_attr([href: url], :title, title)
        {:a, attrs, children_to_ast(children, ctx), %{}}

      nil ->
        ["[", children_to_ast(children, ctx), "][", identifier, "]"] |> List.flatten()
    end
  end

  defp mdast_to_ast(
         {:markdown_mdast_image_reference, _position, alt, _kind, identifier, _label},
         ctx
       ) do
    case Map.get(ctx.definitions, String.downcase(identifier)) do
      {url, title} ->
        attrs = optional_attr([src: url, alt: alt], :title, title)
        {:img, attrs, [], %{}}

      nil ->
        "![#{alt}][#{identifier}]"
    end
  end

  defp children_to_ast(children, ctx) do
    children
    |> vec_to_list()
    |> Enum.flat_map(&node_to_ast_list(&1, ctx))
  end

  defp node_to_ast_list(node, ctx) do
    case mdast_to_ast(node, ctx) do
      [] -> []
      list when is_list(list) -> list
      value -> [value]
    end
  end

  defp render_table_row({:markdown_mdast_table_row, cells, _position}, aligns, cell_tag, ctx) do
    rendered_cells =
      cells
      |> vec_to_list()
      |> Enum.with_index()
      |> Enum.map(fn {cell, index} ->
        render_table_cell(cell, Enum.at(aligns, index, :none), cell_tag, ctx)
      end)

    {:tr, [], rendered_cells, %{}}
  end

  defp render_table_row({:markdown_mdast_node, inner, _annotations}, aligns, cell_tag, ctx) do
    render_table_row(inner, aligns, cell_tag, ctx)
  end

  defp render_table_cell({:markdown_mdast_table_cell, children, _position}, align, cell_tag, ctx) do
    {cell_tag, align_style_attrs(align), children_to_ast(children, ctx), %{}}
  end

  defp render_table_cell({:markdown_mdast_node, inner, _annotations}, align, cell_tag, ctx) do
    render_table_cell(inner, align, cell_tag, ctx)
  end

  defp collect_definitions({:markdown_mdast_node, inner, _annotations}, acc) do
    collect_definitions(inner, acc)
  end

  defp collect_definitions({:markdown_mdast_root, children, _position}, acc) do
    children
    |> vec_to_list()
    |> Enum.reduce(acc, &collect_definitions/2)
  end

  defp collect_definitions(
         {:markdown_mdast_definition, _position, url, title, identifier, _label},
         acc
       ) do
    Map.put(acc, String.downcase(identifier), {url, option_value(title)})
  end

  defp collect_definitions(_other, acc), do: acc

  defp fixup(ast) when is_list(ast), do: fixup_list(ast, [])

  defp fixup({:blockquote, attrs, [{tag, h_attrs, h_content, h_meta} | rest], meta})
       when tag in [:h3, :h4] do
    case admonition(h_content) do
      {classes, h_content} ->
        section_attrs = admonition_attrs(attrs, classes)
        h_attrs = Keyword.put(h_attrs, :class, "admonition-title #{classes}")
        fixup({:section, section_attrs, [{tag, h_attrs, h_content, h_meta} | rest], meta})

      nil ->
        {:blockquote, attrs, fixup([{tag, h_attrs, h_content, h_meta} | rest]), meta}
    end
  end

  defp fixup({tag, attrs, children, meta}) when is_list(children) do
    {tag, attrs, fixup(children), meta}
  end

  defp fixup(other), do: other

  defp fixup_list(
         [
           {:comment, _, [" livebook:{\"output\":true} "], %{comment: true}},
           {:pre, pre_attrs, [{:code, code_attrs, [source], code_meta}], pre_meta}
           | rest
         ],
         acc
       ) do
    code_attrs = add_class(code_attrs, "output")
    code_node = {:code, code_attrs, [source], code_meta}
    fixup_list([{:pre, pre_attrs, [code_node], pre_meta} | rest], acc)
  end

  defp fixup_list([head | tail], acc) do
    case fixup(head) do
      [] -> fixup_list(tail, acc)
      fixed -> fixup_list(tail, [fixed | acc])
    end
  end

  defp fixup_list([], acc), do: Enum.reverse(acc)

  defp admonition([text]) when is_binary(text) do
    case Regex.run(~r/\s*\{:\s+((?:\.[[:alnum:]_-]+\s*)+)\}\s*$/u, text) do
      [marker, classes] ->
        class_names =
          classes
          |> String.split()
          |> Enum.map(&String.trim_leading(&1, "."))

        admonitions = Enum.filter(class_names, &(&1 in @admonition_classes))

        case admonitions do
          [] -> nil
          [_ | _] -> {Enum.join(admonitions, " "), [String.trim_trailing(text, marker)]}
        end

      nil ->
        nil
    end
  end

  defp admonition(_other), do: nil

  defp admonition_attrs(attrs, classes) do
    attrs
    |> add_class("admonition #{classes}")
    |> Keyword.put_new(:role, "note")
    |> move_role_first()
  end

  defp add_class(attrs, class) do
    case Keyword.get(attrs, :class) do
      nil -> Keyword.put(attrs, :class, class)
      classes -> Keyword.put(attrs, :class, "#{classes} #{class}")
    end
  end

  defp move_role_first(attrs) do
    case Keyword.pop(attrs, :role) do
      {nil, attrs} -> attrs
      {role, attrs} -> [{:role, role} | attrs]
    end
  end

  defp align_style_attrs(:left), do: [style: "text-align: left;"]
  defp align_style_attrs(:right), do: [style: "text-align: right;"]
  defp align_style_attrs(:center), do: [style: "text-align: center;"]
  defp align_style_attrs(_), do: []

  defp vec_to_list(vec), do: apply(:markdown_vec, :to_list, [vec])

  defp option_value({:some, value}), do: value
  defp option_value(:none), do: nil

  defp optional_attr(attrs, _key, nil), do: attrs
  defp optional_attr(attrs, key, value), do: attrs ++ [{key, value}]
end
