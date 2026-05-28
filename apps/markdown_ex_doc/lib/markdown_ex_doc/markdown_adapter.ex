defmodule MarkdownExDoc.MarkdownAdapter do
  @moduledoc false

  @type ast :: term()
  @type message :: {atom(), non_neg_integer(), String.t()}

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
    if Keyword.get(opts, :gfm, true) do
      apply(:markdown_parse_options, :gfm, [])
    else
      apply(:markdown_parse_options, :default, [])
    end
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
    mdast_to_ast(inner)
  end

  defp mdast_to_ast({:markdown_mdast_root, children, _position}) do
    children_to_ast(children)
  end

  defp mdast_to_ast({:markdown_mdast_paragraph, children, _position}) do
    {:p, [], children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_heading, children, _position, depth}) do
    {String.to_atom("h#{depth}"), [], children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_text, value, _position}) do
    value
  end

  defp mdast_to_ast({:markdown_mdast_emphasis, children, _position}) do
    {:em, [], children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_strong, children, _position}) do
    {:strong, [], children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_inline_code, value, _position}) do
    {:code, [], [value], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_code, value, _position, lang, _meta}) do
    attrs =
      case option_value(lang) do
        nil -> []
        language -> [class: language]
      end

    {:pre, [], [{:code, attrs, [value], %{}}], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_blockquote, children, _position}) do
    {:blockquote, [], children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_list, children, _position, ordered?, start, _spread}) do
    tag = if ordered?, do: :ol, else: :ul

    attrs =
      if ordered? and option_value(start) not in [nil, 1],
        do: [start: option_value(start)],
        else: []

    {tag, attrs, children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_list_item, children, _position, _spread, checked}) do
    attrs =
      case option_value(checked) do
        nil -> []
        true -> [class: "checked"]
        false -> [class: "unchecked"]
      end

    {:li, attrs, children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_link, children, _position, url, title}) do
    attrs = optional_attr([href: url], :title, option_value(title))
    {:a, attrs, children_to_ast(children), %{}}
  end

  defp mdast_to_ast({:markdown_mdast_image, _position, alt, url, title}) do
    attrs = optional_attr([src: url, alt: alt], :title, option_value(title))
    {:img, attrs, [], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_thematic_break, _position}) do
    {:hr, [], [], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_break, _position}) do
    {:br, [], [], %{}}
  end

  defp mdast_to_ast({:markdown_mdast_html, value, _position}) do
    value
  end

  defp children_to_ast(children) do
    children
    |> then(&apply(:markdown_vec, :to_list, [&1]))
    |> Enum.map(&mdast_to_ast/1)
  end

  defp option_value({:some, value}), do: value
  defp option_value(:none), do: nil

  defp optional_attr(attrs, _key, nil), do: attrs
  defp optional_attr(attrs, key, value), do: attrs ++ [{key, value}]
end
