defmodule ExDoc.DocAST do
  @moduledoc false

  alias MarkdownExDoc.MarkdownAdapter

  @void_elements ~w(area base br col command embed hr img input keygen link meta param source track wbr)a

  @spec parse!(term(), String.t(), keyword()) :: term()
  def parse!(%{"en" => content}, format, opts), do: parse!(content, format, opts)
  def parse!(%{en: content}, format, opts), do: parse!(content, format, opts)

  def parse!(markdown, "text/markdown", opts) when is_binary(markdown) do
    MarkdownAdapter.to_ast(markdown, opts)
  end

  def parse!(ast, "application/erlang+html", _opts) do
    parse_erl_ast(ast)
  end

  def parse!(_ast, other, _opts) do
    raise "content type #{inspect(other)} is not supported"
  end

  @spec to_html(term()) :: String.t()
  def to_html(nil), do: ""

  def to_html(ast) do
    ast
    |> to_iodata()
    |> IO.iodata_to_binary()
  end

  @spec text(term(), String.t()) :: String.t()
  def text(ast, joiner \\ "") do
    ast
    |> do_text(joiner)
    |> IO.iodata_to_binary()
    |> String.trim()
  end

  defp parse_erl_ast(:none), do: nil
  defp parse_erl_ast(map) when map == %{}, do: nil
  defp parse_erl_ast(binary) when is_binary(binary), do: binary
  defp parse_erl_ast(list) when is_list(list), do: Enum.map(list, &parse_erl_ast/1)
  defp parse_erl_ast({tag, attrs, content}), do: {tag, attrs, parse_erl_ast(content), %{}}
  defp parse_erl_ast({tag, attrs, content, meta}), do: {tag, attrs, parse_erl_ast(content), meta}
  defp parse_erl_ast(other), do: other

  defp to_iodata(nil), do: ""
  defp to_iodata(binary) when is_binary(binary), do: h(binary)
  defp to_iodata(list) when is_list(list), do: Enum.map(list, &to_iodata/1)

  defp to_iodata({tag, attrs, _inner, _meta}) when tag in @void_elements do
    ["<", Atom.to_string(tag), attrs_to_iodata(attrs), "/>"]
  end

  defp to_iodata({tag, attrs, inner, %{verbatim: true}}) do
    ["<", Atom.to_string(tag), attrs_to_iodata(attrs), ">", inner, "</", Atom.to_string(tag), ">"]
  end

  defp to_iodata({tag, attrs, inner, _meta}) do
    [
      "<",
      Atom.to_string(tag),
      attrs_to_iodata(attrs),
      ">",
      to_iodata(inner),
      "</",
      Atom.to_string(tag),
      ">"
    ]
  end

  defp to_iodata(other), do: h(to_string(other))

  defp attrs_to_iodata(attrs) do
    Enum.map(attrs, fn {key, value} ->
      [" ", Atom.to_string(key), "=\"", h(to_string(value)), "\""]
    end)
  end

  defp do_text(ast, joiner) when is_list(ast) do
    ast
    |> Enum.map(&do_text(&1, joiner))
    |> Enum.intersperse(joiner)
  end

  defp do_text(ast, _joiner) when is_binary(ast), do: ast
  defp do_text({_tag, _attrs, ast, _meta}, joiner), do: do_text(ast, joiner)
  defp do_text(_other, _joiner), do: ""

  defp h(value) do
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
