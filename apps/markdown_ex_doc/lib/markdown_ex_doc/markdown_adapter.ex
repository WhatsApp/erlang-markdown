defmodule MarkdownExDoc.MarkdownAdapter do
  @moduledoc false

  require Record

  @type ast :: term()
  @type message :: {atom(), non_neg_integer(), String.t()}

  @admonition_classes ~w(warning error info tip neutral)
  @mdast_header "markdown/include/markdown_mdast.hrl"
  @mdast_records [
    :markdown_mdast_blockquote,
    :markdown_mdast_break,
    :markdown_mdast_code,
    :markdown_mdast_definition,
    :markdown_mdast_delete,
    :markdown_mdast_emphasis,
    :markdown_mdast_attribute,
    :markdown_mdast_footnote_definition,
    :markdown_mdast_footnote_reference,
    :markdown_mdast_heading,
    :markdown_mdast_html,
    :markdown_mdast_image,
    :markdown_mdast_image_reference,
    :markdown_mdast_inline_code,
    :markdown_mdast_inline_math,
    :markdown_mdast_link,
    :markdown_mdast_link_reference,
    :markdown_mdast_list,
    :markdown_mdast_list_item,
    :markdown_mdast_math,
    :markdown_mdast_node,
    :markdown_mdast_paragraph,
    :markdown_mdast_root,
    :markdown_mdast_strong,
    :markdown_mdast_table,
    :markdown_mdast_table_cell,
    :markdown_mdast_table_row,
    :markdown_mdast_text,
    :markdown_mdast_thematic_break
  ]

  for record <- @mdast_records do
    Record.defrecordp(record, Record.extract(record, from_lib: @mdast_header))
  end

  for record <- [:markdown_unist_position, :markdown_unist_point] do
    Record.defrecordp(
      record,
      Record.extract(record, from_lib: "markdown/include/markdown_unist.hrl")
    )
  end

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
    case :markdown.to_mdast(text, parse_options(opts)) do
      {:ok, mdast} ->
        {:ok, to_doc_ast(mdast, text), []}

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

    :markdown_parse_options.new(
      [{:constructs, construct_overrides}, {:extensions, [:markdown_ial]}],
      %{extend: extend}
    )
  end

  defp print_messages(messages, opts) do
    for {_severity, line, message} <- messages do
      IO.warn(message, file: Keyword.get(opts, :file, "nofile"), line: line)
    end
  end

  defp format_message(message) do
    {:error, 1, inspect(message)}
  end

  defp to_doc_ast(markdown_mdast_node(inner: inner), source) do
    definitions = collect_definitions(inner, %{})

    inner
    |> mdast_to_ast(%{definitions: definitions, source: source})
    |> fixup()
  end

  defp mdast_to_ast(node = markdown_mdast_node(inner: inner), ctx) do
    inner
    |> mdast_to_ast(ctx)
    |> apply_ial_attrs(node)
  end

  defp mdast_to_ast(markdown_mdast_root(children: children), ctx) do
    children_to_ast(children, ctx)
  end

  defp mdast_to_ast(markdown_mdast_paragraph(children: children), ctx) do
    {:p, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_delete(children: children), ctx) do
    {:del, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_heading(children: children, depth: depth), ctx) do
    {String.to_atom("h#{depth}"), [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_text(value: value), _ctx) do
    value
  end

  defp mdast_to_ast(markdown_mdast_emphasis(children: children), ctx) do
    {:em, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_strong(children: children), ctx) do
    {:strong, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_inline_code(value: value), _ctx) do
    # Match EarmarkParser, which tags inline code spans with class="inline"
    # (ExDoc's HTML stylesheet targets `code.inline`). Block/fenced code goes
    # through the separate :markdown_mdast_code clause below.
    {:code, [class: "inline"], [value |> String.split() |> Enum.join(" ")], %{}}
  end

  defp mdast_to_ast(markdown_mdast_code(value: value, lang: lang), _ctx) do
    attrs =
      case option_value(lang) do
        nil -> []
        language -> [class: language]
      end

    {:pre, [], [{:code, attrs, [value], %{}}], %{}}
  end

  defp mdast_to_ast(markdown_mdast_blockquote(children: children), ctx) do
    {:blockquote, [], children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(
         markdown_mdast_list(children: children, ordered: ordered?, start: start, spread: spread),
         ctx
       ) do
    tag = if ordered?, do: :ol, else: :ul

    attrs =
      if ordered? and option_value(start) not in [nil, 1],
        do: [start: option_value(start)],
        else: []

    item_ctx = Map.put(ctx, :tight_list?, not spread)

    {tag, attrs, children_to_ast(children, item_ctx), %{}}
  end

  defp mdast_to_ast(
         markdown_mdast_list_item(
           children: children,
           position: position,
           spread: spread,
           checked: checked
         ),
         ctx
       ) do
    attrs =
      case option_value(checked) do
        nil -> []
        true -> [class: "checked"]
        false -> [class: "unchecked"]
      end

    children =
      children
      |> children_to_ast(ctx)
      |> preserve_list_padding(position, ctx)
      |> maybe_unwrap_tight_list_paragraphs(ctx, spread)

    {:li, attrs, children, %{}}
  end

  defp mdast_to_ast(markdown_mdast_link(children: children, url: url, title: title), ctx) do
    attrs = optional_attr([href: url], :title, option_value(title))
    {:a, attrs, children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_image(alt: alt, url: url, title: title), _ctx) do
    attrs = optional_attr([src: url, alt: alt], :title, option_value(title))
    {:img, attrs, [], %{}}
  end

  defp mdast_to_ast(markdown_mdast_thematic_break(), _ctx) do
    {:hr, [], [], %{}}
  end

  defp mdast_to_ast(markdown_mdast_break(), _ctx) do
    {:br, [], [], %{}}
  end

  defp mdast_to_ast(markdown_mdast_html(value: value), _ctx) do
    case Regex.run(~r/\A<!--(.*)-->\z/s, value) do
      [_, content] -> {:comment, [], [content], %{comment: true}}
      _ -> value
    end
  end

  defp mdast_to_ast(markdown_mdast_inline_math(value: value), _ctx) do
    "$#{value}$"
  end

  defp mdast_to_ast(markdown_mdast_math(value: value), _ctx) do
    "$$\n#{value}\n$$"
  end

  defp mdast_to_ast(markdown_mdast_table(children: children, align: align), ctx) do
    [header_row | body_rows] = vec_to_list(children)
    aligns = vec_to_list(align)

    {:table, [],
     [
       {:thead, [], [render_table_row(header_row, aligns, :th, ctx)], %{}},
       {:tbody, [], Enum.map(body_rows, &render_table_row(&1, aligns, :td, ctx)), %{}}
     ], %{}}
  end

  defp mdast_to_ast(
         markdown_mdast_footnote_reference(identifier: identifier),
         _ctx
       ) do
    href = "#fn:" <> identifier
    backref = "fnref:" <> identifier

    {:a, [href: href, id: backref, class: "footnote", title: "see footnote"], [identifier], %{}}
  end

  defp mdast_to_ast(
         markdown_mdast_footnote_definition(children: children, identifier: identifier),
         ctx
       ) do
    {:section, [class: "footnote-definition", id: "fn:" <> identifier],
     children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(
         markdown_mdast_definition(),
         _ctx
       ) do
    []
  end

  defp mdast_to_ast(
         markdown_mdast_link_reference(children: children, identifier: identifier),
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
         markdown_mdast_image_reference(alt: alt, identifier: identifier),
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

  defp render_table_row(markdown_mdast_table_row(children: cells), aligns, cell_tag, ctx) do
    rendered_cells =
      cells
      |> vec_to_list()
      |> Enum.with_index()
      |> Enum.map(fn {cell, index} ->
        render_table_cell(cell, Enum.at(aligns, index, :none), cell_tag, ctx)
      end)

    {:tr, [], rendered_cells, %{}}
  end

  defp render_table_row(markdown_mdast_node(inner: inner), aligns, cell_tag, ctx) do
    render_table_row(inner, aligns, cell_tag, ctx)
  end

  defp render_table_cell(markdown_mdast_table_cell(children: children), align, cell_tag, ctx) do
    {cell_tag, align_style_attrs(align), children_to_ast(children, ctx), %{}}
  end

  defp render_table_cell(markdown_mdast_node(inner: inner), align, cell_tag, ctx) do
    render_table_cell(inner, align, cell_tag, ctx)
  end

  defp maybe_unwrap_tight_list_paragraphs(children, ctx, spread) do
    if Map.get(ctx, :tight_list?, false) and not spread do
      Enum.flat_map(children, fn
        {:p, [], paragraph_children, %{}} -> paragraph_children
        other -> [other]
      end)
    else
      children
    end
  end

  # Earmark removes one separator after a list marker. MDAST treats the rest as
  # indentation, so recover it from the source for ExDoc's rendered paragraph.
  defp preserve_list_padding([{:p, attrs, children, meta} | rest], position, ctx) do
    case Regex.run(~r/\A(?:[*+-]|\d+[.)]) ([ ]+)(?=\S)/, source_slice(position, ctx)) do
      [_, padding] -> [{:p, attrs, prepend_text(padding, children), meta} | rest]
      nil -> [{:p, attrs, children, meta} | rest]
    end
  end

  defp preserve_list_padding(children, _position, _ctx), do: children

  defp prepend_text(prefix, [text | rest]) when is_binary(text), do: [prefix <> text | rest]
  defp prepend_text(prefix, children), do: [prefix | children]

  defp source_slice(
         {:some,
          markdown_unist_position(
            start: markdown_unist_point(offset: first),
            end: markdown_unist_point(offset: last)
          )},
         ctx
       ),
       do: binary_part(ctx.source, first, last - first)

  defp source_slice(:none, _ctx), do: ""

  defp collect_definitions(markdown_mdast_node(inner: inner), acc) do
    collect_definitions(inner, acc)
  end

  defp collect_definitions(markdown_mdast_root(children: children), acc) do
    children
    |> vec_to_list()
    |> Enum.reduce(acc, &collect_definitions/2)
  end

  defp collect_definitions(
         markdown_mdast_definition(url: url, title: title, identifier: identifier),
         acc
       ) do
    Map.put(acc, String.downcase(identifier), {url, option_value(title)})
  end

  defp collect_definitions(_other, acc), do: acc

  defp fixup(ast) when is_list(ast), do: fixup_list(ast, [])

  defp fixup({:blockquote, attrs, [{tag, h_attrs, h_content, h_meta} | rest], meta})
       when tag in [:h3, :h4] do
    case admonition(h_attrs, h_content) do
      {classes, h_attrs, h_content} ->
        section_attrs = admonition_attrs(attrs, classes)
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
      [] ->
        fixup_list(tail, acc)

      fixed ->
        {fixed, tail} = maybe_attach_following_ial(fixed, tail)
        fixup_list(tail, [fixed | acc])
    end
  end

  defp fixup_list([], acc), do: Enum.reverse(acc)

  defp admonition(attrs, content) do
    admonition_from_attrs(attrs, content) || admonition_from_content(attrs, content)
  end

  defp admonition_from_attrs(attrs, content) do
    with classes when is_binary(classes) <- Keyword.get(attrs, :class),
         class_names <- String.split(classes),
         [_ | _] = admonitions <- Enum.filter(class_names, &(&1 in @admonition_classes)) do
      {Enum.join(admonitions, " "), Keyword.put(attrs, :class, "admonition-title #{classes}"),
       content}
    else
      _ -> nil
    end
  end

  defp admonition_from_content(attrs, [text]) when is_binary(text) do
    case Regex.run(~r/\s*\{:\s+((?:\.[[:alnum:]_-]+\s*)+)\}\s*$/u, text) do
      [marker, classes] ->
        class_names =
          classes
          |> String.split()
          |> Enum.map(&String.trim_leading(&1, "."))

        admonitions = Enum.filter(class_names, &(&1 in @admonition_classes))

        case admonitions do
          [] ->
            nil

          [_ | _] ->
            classes = Enum.join(admonitions, " ")

            {classes, Keyword.put(attrs, :class, "admonition-title #{classes}"),
             [String.trim_trailing(text, marker)]}
        end

      nil ->
        nil
    end
  end

  defp admonition_from_content(_attrs, _other), do: nil

  defp apply_ial_attrs(ast = {tag, attrs, children, meta}, node) when is_atom(tag) do
    case ial_attrs(node) do
      [] -> ast
      ial_attrs -> {tag, merge_attrs(attrs, ial_attrs), children, meta}
    end
  end

  defp apply_ial_attrs(ast, _node), do: ast

  defp ial_attrs(node) do
    node
    |> :markdown_ial.attributes()
    |> vec_to_list()
    |> Enum.map(&ial_attr/1)
  end

  defp ial_attr(markdown_mdast_attribute(name: name, value: value)) do
    {String.to_atom(name), value}
  end

  defp maybe_attach_following_ial(ast = {_tag, _attrs, _children, _meta}, [text | tail])
       when is_binary(text) do
    case leading_ial_attrs(text) do
      {:ok, ial_attrs, rest} ->
        {merge_ast_attrs(ast, ial_attrs), maybe_keep_text(rest, tail)}

      :error ->
        {ast, [text | tail]}
    end
  end

  defp maybe_attach_following_ial(ast, tail), do: {ast, tail}

  defp leading_ial_attrs(text) do
    case Regex.run(~r/\A[ \t]*\{:(?<attrs>[^}\n]*)\}(?<rest>.*)\z/s, text,
           capture: ["attrs", "rest"]
         ) do
      [attrs, rest] ->
        case ial_attrs_from_text(":" <> attrs) do
          [] -> :error
          ial_attrs -> {:ok, ial_attrs, rest}
        end

      nil ->
        :error
    end
  end

  defp ial_attrs_from_text(text) do
    text
    |> :markdown_attribute_list.parse()
    |> Enum.map(fn {name, value} -> {String.to_atom(name), value} end)
  end

  defp maybe_keep_text("", tail), do: tail
  defp maybe_keep_text(text, tail), do: [text | tail]

  defp merge_ast_attrs({tag, attrs, children, meta}, ial_attrs) do
    {tag, merge_attrs(attrs, ial_attrs), children, meta}
  end

  defp merge_attrs(attrs, ial_attrs) do
    Enum.reduce(ial_attrs, attrs, fn
      {:class, class}, attrs -> add_class(attrs, class)
      {key, value}, attrs -> Keyword.put(attrs, key, value)
    end)
  end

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
  defp align_style_attrs(_), do: [style: "text-align: left;"]

  defp vec_to_list(vec), do: :markdown_vec.to_list(vec)

  defp option_value({:some, value}), do: value
  defp option_value(:none), do: nil

  defp optional_attr(attrs, _key, nil), do: attrs
  defp optional_attr(attrs, key, value), do: attrs ++ [{key, value}]
end
