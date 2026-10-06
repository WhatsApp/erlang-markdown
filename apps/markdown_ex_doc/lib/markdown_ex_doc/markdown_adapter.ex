defmodule MarkdownExDoc.MarkdownAdapter do
  @moduledoc false

  require Record

  @type ast :: term()
  @type message :: {atom(), non_neg_integer(), String.t()}

  @admonition_classes ~w(warning error info tip neutral)
  # ExDoc's Earmark dialect permits whitespace inside emphasis, tries strong
  # first, and recognizes the closing run before parsing its contents.
  @strong ~r/\A(?:__([\s\S]+?)__(?!_)|\*\*([\s\S]+?)\*\*(?!\*))/
  @emphasis ~r/\A(?:_((?:__|[\s\S])+?)_\b|\*((?:\*\*|[\s\S])+?)\*(?!\*))/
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
    options = parse_options(opts)

    case :markdown.to_mdast(text, options) do
      {:ok, mdast} ->
        {:ok, to_doc_ast(mdast, text, options), []}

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
      [
        {:constructs, [{:attention, false}, {:character_reference, false} | construct_overrides]},
        {:extensions, [:markdown_ial]}
      ],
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

  defp to_doc_ast(markdown_mdast_node(inner: inner), source, options) do
    definitions = collect_definitions(inner, %{})

    inner
    |> mdast_to_ast(%{
      definitions: definitions,
      definition_sources: definition_sources(inner, source),
      source: source,
      options: options,
      block_indent: 0
    })
    |> fixup()
  end

  defp mdast_to_ast(node = markdown_mdast_node(inner: inner), ctx) do
    inner
    |> mdast_to_ast(ctx)
    |> apply_ial_attrs(node, ctx)
  end

  defp mdast_to_ast(markdown_mdast_root(children: children), ctx) do
    children_to_ast(children, ctx)
  end

  defp mdast_to_ast(markdown_mdast_paragraph(children: children, position: position), ctx) do
    source = expanded_source(position, ctx)

    case interrupting_code(source, ctx) do
      nil ->
        # CommonMark drops terminal paragraph whitespace. Earmark keeps it.
        trailing = trailing_spaces(source)
        children = inline_children_to_ast(children, ctx)
        [padding] = Regex.run(~r/\A */, source)
        padding = if start_line(position) == Map.get(ctx, :list_line), do: "", else: padding
        children = prepend_text(padding, children)
        children = if trailing == "", do: children, else: children ++ [trailing]
        {:p, [], children, %{}}

      blocks ->
        blocks
    end
  end

  defp mdast_to_ast(markdown_mdast_delete(children: children), ctx) do
    {:del, [], inline_children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_heading(children: children, depth: depth), ctx) do
    {String.to_atom("h#{depth}"), [], inline_children_to_ast(children, ctx), %{}}
  end

  defp mdast_to_ast(markdown_mdast_text(value: value, position: position), ctx) do
    preserve_soft_break_spaces(value, position, ctx)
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

  defp mdast_to_ast(markdown_mdast_code(meta: {:some, _}, position: position, value: value), ctx) do
    source = block_source(position, ctx)
    [opening | _] = String.split(source, "\n")

    if closed_fence?(source) and String.starts_with?(opening, "`") do
      content = Regex.replace(~r/\A`+/, opening, "") <> "\n" <> value
      [{:p, [], [{:code, [class: "inline"], [Enum.join(String.split(content), " ")], %{}}], %{}}]
    else
      fragment_ast(source, ctx, code_fenced: false)
    end
  end

  defp mdast_to_ast(markdown_mdast_code(value: value, lang: lang), _ctx) do
    attrs =
      case option_value(lang) do
        nil -> []
        language -> [class: language]
      end

    {:pre, [], [{:code, attrs, [value], %{}}], %{}}
  end

  defp mdast_to_ast(markdown_mdast_blockquote(children: children, position: position), ctx) do
    ctx = %{ctx | block_indent: start_column(position) + 1}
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

    task_list? =
      not ordered? and
        Enum.all?(vec_to_list(children), fn child ->
          Regex.match?(~r/\A[*+-] \[[ x]\] (?:\S|$)/, source_slice(node_position(child), ctx))
        end)

    item_ctx = Map.merge(ctx, %{tight_list?: not spread, task_list?: task_list?})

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
    [marker] = Regex.run(~r/\A *(?:[*+-]|\d+[.)]) */, expanded_source(position, ctx))

    ctx =
      Map.merge(ctx, %{
        block_indent: start_column(position) + byte_size(marker) - 1,
        list_line: start_line(position)
      })

    attrs =
      case if(ctx.task_list?, do: option_value(checked)) do
        nil -> []
        true -> [class: "checked"]
        false -> [class: "unchecked"]
      end

    children =
      children
      |> children_to_ast(ctx)
      |> restore_task_marker(checked, position, ctx)
      |> preserve_list_padding(position, ctx)
      |> maybe_unwrap_tight_list_paragraphs(ctx, spread)

    {:li, attrs, children, %{}}
  end

  defp mdast_to_ast(
         markdown_mdast_link(children: children, url: url, title: title, position: position) =
           link,
         ctx
       ) do
    if incompatible_link?(link, ctx) do
      literal_link(source_slice(node_position(link), ctx), ctx)
    else
      attrs = optional_attr([href: url], :title, inline_title(title, position, ctx))
      {:a, attrs, inline_children_to_ast(children, ctx), %{}}
    end
  end

  defp mdast_to_ast(
         markdown_mdast_image(alt: alt, url: url, title: title, position: position),
         ctx
       ) do
    attrs = optional_attr([src: url, alt: alt], :title, inline_title(title, position, ctx))
    {:img, attrs, [], %{}}
  end

  defp mdast_to_ast(markdown_mdast_thematic_break(position: position), ctx) do
    class =
      case String.trim_leading(source_slice(position, ctx)) do
        "*" <> _ -> "thick"
        "_" <> _ -> "medium"
        "-" <> _ -> "thin"
      end

    {:hr, [class: class], [], %{}}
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
        # Earmark gives every resolved reference a title, empty when the
        # definition has none.
        {:a, [href: url, title: title || ""], inline_children_to_ast(children, ctx), %{}}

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
        {:img, [src: url, alt: alt, title: title || ""], [], %{}}

      nil ->
        "![#{alt}][#{identifier}]"
    end
  end

  defp children_to_ast(children, ctx) do
    children
    |> vec_to_list()
    |> nodes_to_ast(ctx)
  end

  defp interrupting_code(source, ctx) do
    unless Map.get(ctx, :inline?, false) or Map.get(ctx, :literal_continuation?, false) do
      source = String.replace(source, ~r/\r\n?/, "\n")
      [first | rest] = String.split(source, "\n")
      prefix = Regex.compile!("\\A[ >]{0,#{ctx.block_indent}}")
      rest = Enum.map(rest, &Regex.replace(prefix, &1, ""))
      code? = &String.starts_with?(&1, "    ")

      if Enum.any?(rest, code?) do
        ctx = ctx |> Map.put(:block_indent, 0) |> Map.delete(:list_line)

        [first | rest]
        |> Enum.chunk_by(code?)
        |> Enum.flat_map(fn lines ->
          if code?.(hd(lines)) do
            code = Enum.map_join(lines, "\n", &binary_part(&1, 4, byte_size(&1) - 4))
            [{:pre, [], [{:code, [], [code], %{}}], %{}}]
          else
            fragment_ast(with_definitions(Enum.join(lines, "\n"), ctx), ctx)
          end
        end)
      end
    end
  end

  defp inline_children_to_ast(children, ctx),
    do: children |> vec_to_list() |> inline_nodes_to_ast(ctx)

  defp coalesce_text(nodes) do
    nodes
    |> Enum.reduce([], fn
      text, [previous | rest] when is_binary(text) and is_binary(previous) ->
        [previous <> text | rest]

      node, rest ->
        [node | rest]
    end)
    |> Enum.reverse()
  end

  defp inline_nodes_to_ast([], _ctx), do: []

  defp inline_nodes_to_ast([node | rest] = nodes, ctx) do
    text = source_slice(node_position(node), ctx)

    match =
      if match?(markdown_mdast_text(), node_inner(node)) and String.contains?(text, ["*", "_"]) do
        last = List.last(nodes)
        source = source_slice(span(node_position(node), node_position(last)), ctx)
        source = source <> following_ial_source(last, ctx)
        attention_match(text, source, escaped_text_start?(node_position(node), ctx))
      end

    case match do
      {tag, before, content, after_text} ->
        emphasis = {tag, [], inline_fragment_ast(content, ctx), %{}}

        {emphasis, after_text} =
          case leading_ial_attrs(after_text) do
            {:ok, attrs, rest} -> {merge_ast_attrs(emphasis, attrs), rest}
            :error -> {emphasis, after_text}
          end

        inline_fragment_ast(before, ctx) ++
          [emphasis] ++
          inline_fragment_ast(after_text, ctx)

      nil ->
        if incompatible_link?(node_inner(node), ctx) and escaped_break_after?(node, rest, ctx) do
          literal_link(source_slice(node_position(node), ctx) <> "\\", ctx) ++
            ["\n" | inline_nodes_to_ast(tl(rest), ctx)]
        else
          node_to_ast_list(node, ctx) ++ inline_nodes_to_ast(rest, ctx)
        end
    end
  end

  defp attention_match(text, source, escaped_start?) do
    # Only consider openers in a text node. Code, links and escaped openers
    # remain protected by the Erlang parser; a match can enclose inline nodes.
    {text, source} = if escaped_start?, do: {"\\" <> text, "\\" <> source}, else: {text, source}

    Regex.scan(~r/\\.|\{:\s*[^}\n]*\}|[_*]/s, text, return: :index)
    |> Enum.find_value(fn [{offset, length}] ->
      if length == 1 do
        suffix = binary_part(source, offset, byte_size(source) - offset)

        Enum.find_value([{:strong, @strong}, {:em, @emphasis}], fn {tag, regex} ->
          case Regex.run(regex, suffix) do
            [matched | captures] ->
              content = Enum.find(captures, &(&1 != ""))
              consumed = offset + byte_size(matched)

              {tag, binary_part(source, 0, offset), content,
               binary_part(source, consumed, byte_size(source) - consumed)}

            nil ->
              nil
          end
        end)
      end
    end)
  end

  defp escaped_text_start?({:some, position}, ctx) do
    offset = position |> markdown_unist_position(:start) |> markdown_unist_point(:offset)
    before = binary_part(ctx.source, 0, offset)
    escaped = byte_size(before) - byte_size(String.trim_trailing(before, "\\"))
    rem(escaped, 2) == 1
  end

  defp inline_fragment_ast("", _ctx), do: []

  defp inline_fragment_ast(source, ctx) do
    # Reparse only the affected inline fragment, retaining the core parser for
    # its links, code, escapes and extensions. Container prefixes are not text.
    [first | lines] = String.split(source, "\n")
    prefix = Regex.compile!("\\A[ >\\t]{0,#{ctx.block_indent}}")
    source = Enum.join([first | Enum.map(lines, &Regex.replace(prefix, &1, ""))], "\n")
    [_, leading, source, trailing] = Regex.run(~r/\A([ \t\r\n]*)(.*?)([ \t\r\n]*)\z/s, source)
    leading = if source == "", do: [leading], else: inline_whitespace_ast(leading)
    source = with_definitions(source, ctx)
    ctx = ctx |> Map.put(:block_indent, 0) |> Map.put(:inline?, true) |> Map.delete(:list_line)

    nodes =
      fragment_ast(source, ctx,
        block_quote: false,
        code_indented: false,
        code_fenced: false,
        heading_atx: false,
        heading_setext: false,
        list_item: false,
        thematic_break: false,
        gfm_table: false,
        html_flow: false,
        math_flow: false
      )
      |> Enum.flat_map(fn
        {:p, [], children, %{}} -> children
        node -> [node]
      end)

    (leading ++ nodes ++ [trailing])
    |> Enum.reject(&(&1 == ""))
    |> coalesce_text()
  end

  defp inline_whitespace_ast(source) do
    ~r/ {2,}\r?\n/
    |> Regex.split(source, include_captures: true, trim: true)
    |> Enum.map(fn part ->
      if Regex.match?(~r/\A {2,}\r?\n\z/, part), do: {:br, [], [], %{}}, else: part
    end)
  end

  defp following_ial_source(node, ctx) do
    if node |> :markdown_ial.attributes() |> vec_to_list() != [] do
      {:some, position} = node_position(node)
      offset = position |> markdown_unist_position(:end) |> markdown_unist_point(:offset)
      after_node = binary_part(ctx.source, offset, byte_size(ctx.source) - offset)

      case Regex.run(~r/\A[ \t]*\{:\s*[^}\n]*\}/, after_node) do
        [ial] -> ial
        nil -> ""
      end
    else
      ""
    end
  end

  defp definition_sources(markdown_mdast_root(children: children), source) do
    children
    |> vec_to_list()
    |> Enum.flat_map(fn node ->
      case node_inner(node) do
        markdown_mdast_definition(identifier: id) ->
          [{id, source_slice(node_position(node), %{source: source})}]

        _ ->
          []
      end
    end)
  end

  defp with_definitions(source, ctx) do
    # A fragment needs its references, but reparsing hundreds of unrelated
    # release-note definitions for every emphasis span is prohibitively slow.
    # Substring matching is conservative and uses the parser's normalization.
    definitions =
      if ctx.definition_sources != [] and String.contains?(source, "[") do
        normalized =
          source
          |> :markdown_util_normalize_identifier.normalize_identifier()
          |> :string.casefold()
          |> IO.chardata_to_string()

        ctx.definition_sources
        |> Enum.filter(fn {id, _} -> String.contains?(normalized, id) end)
        |> Enum.map_join("\n", &elem(&1, 1))
      else
        ""
      end

    source <> "\n\n" <> definitions
  end

  defp nodes_to_ast([], _ctx), do: []

  defp nodes_to_ast([node | rest], ctx) do
    inner = node_inner(node)

    cond do
      match?(markdown_mdast_code(meta: {:some, _}), inner) and
          String.starts_with?(source_slice(node_position(inner), ctx), "~") ->
        tilde_fence_ast(node, rest, ctx)

      match?(markdown_mdast_list(), inner) and marker_only_list?(inner, ctx) ->
        split_marker_only_list(inner, ctx) ++ nodes_to_ast(rest, ctx)

      incompatible_link?(inner, ctx) and escaped_break_after?(node, rest, ctx) ->
        literal_link(source_slice(node_position(node), ctx) <> "\\", ctx) ++
          ["\n" | nodes_to_ast(tl(rest), ctx)]

      true ->
        node_to_ast_list(node, ctx) ++ nodes_to_ast(rest, ctx)
    end
  end

  # Earmark's fenced-block opener accepts a single info word. Backticks then
  # form inline code; a closing tilde line instead starts the next fenced block.
  defp tilde_fence_ast(node, rest, ctx) do
    position = node_position(node)
    source = block_source(position, ctx)

    if closed_fence?(source) do
      last = node_position(List.last(rest, node))
      combined = block_source(span(position, last), ctx)

      {paragraph, fence} =
        Enum.split(String.split(combined, "\n"), length(String.split(source, "\n")) - 1)

      fragment_ast(Enum.join(paragraph, "\n"), ctx, code_fenced: false) ++
        fragment_ast(Enum.join(fence, "\n"), ctx)
    else
      fragment_ast(source, ctx, code_fenced: false) ++ nodes_to_ast(rest, ctx)
    end
  end

  defp closed_fence?(source) do
    case String.split(source, "\n") do
      [opening | [_ | _] = lines] ->
        [marker] = Regex.run(~r/\A(?:`{3,}|~{3,})/, opening)
        closing = lines |> List.last() |> String.trim()

        String.starts_with?(closing, marker) and
          String.trim(closing, binary_part(marker, 0, 1)) == ""

      _ ->
        false
    end
  end

  defp fragment_ast(source, ctx, overrides \\ []) do
    options = :markdown_parse_options.new([constructs: overrides], %{extend: ctx.options})
    {:ok, markdown_mdast_node(inner: root)} = :markdown.to_mdast(source, options)
    mdast_to_ast(root, %{ctx | source: source, options: options})
  end

  defp node_inner(markdown_mdast_node(inner: inner)), do: inner
  defp node_inner(inner), do: inner
  defp node_position(markdown_mdast_node() = node), do: :markdown_mdast_node.position(node)
  defp node_position(inner), do: node_position(markdown_mdast_node(inner: inner))

  defp span({:some, first}, {:some, last}),
    do: {:some, markdown_unist_position(first, end: markdown_unist_position(last, :end))}

  defp block_source({:some, position} = wrapped, ctx) do
    column = position |> markdown_unist_position(:start) |> markdown_unist_point(:column)
    [first | rest] = String.split(source_slice(wrapped, ctx), "\n")
    prefix = Regex.compile!("\\A[ >\\t]{0,#{column - 1}}")
    rest = Enum.map(rest, &Regex.replace(prefix, &1, ""))
    Enum.join([first | rest], "\n")
  end

  defp marker_only?(node, ctx),
    do: Regex.match?(~r/\A(?:[*+-]|\d+[.)])(?:\r?\n|$)/, source_slice(node_position(node), ctx))

  defp marker_only_list?(markdown_mdast_list(children: children), ctx),
    do: Enum.any?(vec_to_list(children), &marker_only?(&1, ctx))

  defp split_marker_only_list(markdown_mdast_list(children: children) = list, ctx) do
    children
    |> vec_to_list()
    |> merge_setext_markers(ctx)
    |> Enum.chunk_by(&marker_only?(&1, ctx))
    |> Enum.flat_map(fn items ->
      if marker_only?(hd(items), ctx) do
        Enum.flat_map(items, fn item ->
          source = block_source(node_position(item), ctx)

          ctx =
            ctx
            |> Map.put(:block_indent, 0)
            |> Map.put(:literal_continuation?, true)
            |> Map.delete(:list_line)

          fragment_ast(source, ctx,
            list_item: false,
            heading_setext: false,
            code_indented: false
          )
        end)
      else
        [mdast_to_ast(markdown_mdast_list(list, children: :markdown_vec.from_list(items)), ctx)]
      end
    end)
  end

  # A bare dash after list text is Earmark's setext underline, not a new item.
  defp merge_setext_markers(items, ctx) do
    items
    |> Enum.reduce([], fn item, acc ->
      case acc do
        [previous | rest] ->
          case merge_setext_item(previous, item, ctx) do
            nil -> [item | acc]
            merged -> [merged | rest]
          end

        [] ->
          [item]
      end
    end)
    |> Enum.reverse()
  end

  defp merge_setext_item(previous, item, ctx) do
    markdown_mdast_list_item(children: before) = previous_inner = node_inner(previous)
    markdown_mdast_list_item(children: after_children) = node_inner(item)
    before = vec_to_list(before)

    with true <- Regex.match?(~r/\A-(?:\r?\n|$)/, source_slice(node_position(item), ctx)),
         markdown_mdast_paragraph(children: content, position: position) <-
           node_inner(List.last(before)) do
      heading =
        markdown_mdast_node(
          inner: markdown_mdast_heading(children: content, position: position, depth: 2)
        )

      children =
        :markdown_vec.from_list(Enum.drop(before, -1) ++ [heading | vec_to_list(after_children)])

      position = span(node_position(previous), node_position(item))

      markdown_mdast_node(previous,
        inner: markdown_mdast_list_item(previous_inner, children: children, position: position)
      )
    else
      _ -> nil
    end
  end

  defp incompatible_link?(markdown_mdast_link(position: position), ctx) do
    case Regex.run(~r/\A\[(.*)\]\(/s, source_slice(position, ctx)) do
      [_, label] ->
        label
        |> String.replace(~r/\\./s, "")
        |> String.graphemes()
        |> Enum.reduce_while(0, fn
          "]", 0 -> {:halt, :unbalanced}
          "]", depth -> {:cont, depth - 1}
          "[", depth -> {:cont, depth + 1}
          _, depth -> {:cont, depth}
        end)
        |> Kernel.!=(0)

      nil ->
        false
    end
  end

  defp incompatible_link?(_node, _ctx), do: false

  defp escaped_break_after?(node, [next | _], ctx) do
    {:some, position} = node_position(node)
    offset = position |> markdown_unist_position(:end) |> markdown_unist_point(:offset)

    match?(markdown_mdast_break(), node_inner(next)) and
      binary_part(ctx.source, offset, 1) == "\\"
  end

  defp escaped_break_after?(_node, [], _ctx), do: false

  defp literal_link(source, ctx) do
    [{:p, _, children, _}] =
      fragment_ast(source, ctx, label_start_link: false, gfm_autolink_literal: false)

    Enum.flat_map(children, fn
      text when is_binary(text) -> literal_autolinks(text)
      node -> [node]
    end)
  end

  defp literal_autolinks(text) do
    ~r/(https?:\/\/[^\s<]+)/u
    |> Regex.split(text, include_captures: true, trim: true)
    |> Enum.flat_map(fn part ->
      if String.starts_with?(part, ["http://", "https://"]) do
        url = String.trim_trailing(part, ")")
        suffix = binary_part(part, byte_size(url), byte_size(part) - byte_size(url))
        [{:a, [href: URI.encode(url)], [url], %{}}] ++ if(suffix == "", do: [], else: [suffix])
      else
        [part]
      end
    end)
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
    children =
      children
      |> inline_children_to_ast(ctx)
      |> trim_cell_edge(:leading)
      |> Enum.reverse()
      |> trim_cell_edge(:trailing)
      |> Enum.reverse()

    {cell_tag, align_style_attrs(align), children, %{}}
  end

  defp render_table_cell(markdown_mdast_node(inner: inner), align, cell_tag, ctx) do
    render_table_cell(inner, align, cell_tag, ctx)
  end

  defp trim_cell_edge([text | rest], edge) when is_binary(text) do
    text = if edge == :leading, do: String.trim_leading(text), else: String.trim_trailing(text)
    if text == "", do: rest, else: [text | rest]
  end

  defp trim_cell_edge(children, _edge), do: children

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
  defp restore_task_marker([{:p, attrs, children, meta} | rest], {:some, _}, position, ctx)
       when not ctx.task_list? do
    [_, marker] =
      Regex.run(~r/\A(?:[*+-]|\d+[.)])[ \t]+(\[[xX ]\][ \t])/, source_slice(position, ctx))

    [{:p, attrs, prepend_text(marker, children), meta} | rest]
  end

  defp restore_task_marker(children, _checked, _position, _ctx), do: children

  defp preserve_list_padding([{:p, attrs, children, meta} | rest], position, ctx) do
    case Regex.run(~r/\A *(?:[*+-]|\d+[.)]) ([ ]+)(?=\S)/, expanded_source(position, ctx)) do
      [_, padding] -> [{:p, attrs, prepend_text(padding, children), meta} | rest]
      nil -> [{:p, attrs, children, meta} | rest]
    end
  end

  defp preserve_list_padding(children, _position, _ctx), do: children

  defp prepend_text("", children), do: children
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

  defp start_column({:some, position}),
    do: position |> markdown_unist_position(:start) |> markdown_unist_point(:column)

  defp start_line({:some, position}),
    do: position |> markdown_unist_position(:start) |> markdown_unist_point(:line)

  defp continuation_padding(source, ctx) do
    [prefix] = Regex.run(~r/\A[ >]*/, source)
    String.duplicate(" ", max(byte_size(prefix) - ctx.block_indent, 0))
  end

  defp preserve_soft_break_spaces(value, position, ctx) do
    if String.contains?(value, "\n") do
      text_lines = String.split(value, "\n")
      source_lines = position |> expanded_source(ctx) |> String.split(~r/\r\n|\n|\r/)

      # A character reference can introduce a newline without a source line
      # break. In that case there is no one-to-one line mapping to restore.
      if length(text_lines) == length(source_lines) do
        last = length(text_lines) - 1

        Enum.zip(text_lines, source_lines)
        |> Enum.with_index()
        |> Enum.map_join("\n", fn {{text, source}, index} ->
          # A text node ending at a soft break may stop before the following
          # line's indentation. Read that line through its next visible byte.
          source = if index == last and source == "", do: line_after(position, ctx), else: source
          prefix = if index == 0, do: "", else: continuation_padding(source, ctx)
          suffix = if index == last, do: "", else: trailing_spaces(source)
          prefix <> text <> suffix
        end)
      else
        value
      end
    else
      value
    end
  end

  defp line_after({:some, position}, ctx) do
    offset = position |> markdown_unist_position(:end) |> markdown_unist_point(:offset)

    ctx.source
    |> binary_part(offset, byte_size(ctx.source) - offset)
    |> String.split("\n", parts: 2)
    |> hd()
  end

  defp trailing_spaces(source) do
    case Regex.run(~r/ +\z/, source) do
      [spaces] -> spaces
      nil -> ""
    end
  end

  defp expanded_source(:none, _ctx), do: ""

  defp expanded_source({:some, position} = wrapped, ctx) do
    source = source_slice(wrapped, ctx)

    if String.contains?(source, "\t") do
      column = position |> markdown_unist_position(:start) |> markdown_unist_point(:column)

      source
      |> String.codepoints()
      |> Enum.map_reduce(column - 1, fn
        "\t", column ->
          width = 4 - rem(column, 4)
          {String.duplicate(" ", width), column + width}

        char, _column when char in ["\r", "\n"] ->
          {char, 0}

        char, column ->
          {char, column + 1}
      end)
      |> elem(0)
      |> IO.iodata_to_binary()
    else
      source
    end
  end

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

  defp apply_ial_attrs(ast = {tag, attrs, children, meta}, node, ctx) when is_atom(tag) do
    case ial_attrs(node, ctx) do
      [] -> ast
      ial_attrs -> {tag, merge_attrs(attrs, ial_attrs), children, meta}
    end
  end

  defp apply_ial_attrs(ast, _node, _ctx), do: ast

  defp ial_attrs(node, ctx) do
    case node |> :markdown_ial.attributes() |> vec_to_list() do
      [] ->
        []

      attrs ->
        {:some, position} = node_position(node)
        offset = position |> markdown_unist_position(:end) |> markdown_unist_point(:offset)
        after_node = binary_part(ctx.source, offset, byte_size(ctx.source) - offset)

        case Regex.run(~r/\A[ \t\r\n]*\{:\s*([^}\n]*)\}/, after_node) ||
               Regex.run(~r/\{:\s*([^}\n]*)\}\s*\z/, source_slice(node_position(node), ctx)) do
          [_, raw] -> ial_attrs_from_text(":" <> raw)
          nil -> Enum.map(attrs, &ial_attr/1)
        end
    end
  end

  defp ial_attr(markdown_mdast_attribute(name: name, value: value)) do
    {String.to_atom(name), [value]}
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
    case Regex.run(~r/\A(?! {2,}\r?\n)\s*\{:\s*(?<attrs>[^}\n]*?)\s*\}(?<rest>.*)\z/s, text,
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
    # Retain repeated values separately: Earmark prepends them, and combining
    # them with an existing attribute differs from introducing a new key.
    ~r/(?:\.[^\s]+|\#[^\s]+|[^\s=]+=(?:"[^"]*"|'[^']*'|[^\s]+))/u
    |> Regex.scan(String.trim_leading(text, ":"))
    |> Enum.reduce([], fn [token], attrs ->
      Enum.reduce(:markdown_attribute_list.parse(":" <> token), attrs, fn {key, value}, attrs ->
        Keyword.update(attrs, String.to_atom(key), [value], &[value | &1])
      end)
    end)
  end

  defp maybe_keep_text("", tail), do: tail
  defp maybe_keep_text(text, tail), do: [text | tail]

  defp merge_ast_attrs({tag, attrs, children, meta}, ial_attrs) do
    {tag, merge_attrs(attrs, ial_attrs), children, meta}
  end

  defp merge_attrs(attrs, ial_attrs) do
    # A fresh key joins values with spaces. Earmark's merge with an existing
    # string instead treats the repeated values as one iodata element.
    Enum.reduce(ial_attrs, attrs, fn {key, values}, attrs ->
      Keyword.update(attrs, key, Enum.join(values, " "), &(&1 <> " " <> Enum.join(values)))
    end)
    |> Enum.sort_by(fn {key, _value} -> Atom.to_string(key) end)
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

  # mdast has no title for an explicitly empty inline one, which Earmark keeps
  # as `title=""` when quoted after a space and directly closing the resource.
  defp inline_title(title, position, ctx) do
    case option_value(title) do
      nil ->
        if Regex.match?(~r/[ \t](?:""|'')\)\z/, source_slice(position, ctx)), do: ""

      value ->
        value
    end
  end

  defp optional_attr(attrs, _key, nil), do: attrs
  defp optional_attr(attrs, key, value), do: attrs ++ [{key, value}]
end
