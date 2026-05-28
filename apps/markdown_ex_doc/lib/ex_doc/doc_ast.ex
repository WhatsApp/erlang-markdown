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

  @doc """
  Extracts a leading H1 title from the AST.

  Returns `{:ok, title_inner, rest}` when a leading H1 (possibly after a
  comment) is found, or `:error`.
  """
  @spec extract_title(term()) :: {:ok, term(), term()} | :error
  def extract_title([{:comment, _, _, _} | rest]), do: extract_title(rest)
  def extract_title([{:h1, _attrs, inner, _meta} | rest]), do: {:ok, inner, rest}
  def extract_title(_other), do: :error

  @doc """
  Adds `id` attributes to header tags in the AST.

  IDs are computed from header text via `ExDoc.Utils.text_to_id/1`.
  Duplicate IDs within the same document are disambiguated with a numeric
  suffix.
  """
  @spec add_ids_to_headers(term(), [atom()], String.t()) :: term()
  def add_ids_to_headers(ast, headers, prefix \\ "") do
    prefix = URI.encode(prefix)

    ast
    |> map_reduce_tags(%{}, fn {tag, attrs, inner, meta} = node, seen ->
      if tag in headers and not Keyword.has_key?(attrs, :id) do
        base = inner |> text() |> ExDoc.Utils.text_to_id()
        count = Map.get(seen, base, 0)
        suffix = if count >= 1, do: "-#{count}", else: ""
        seen = Map.put(seen, base, count + 1)
        {{tag, [{:id, prefix <> base <> suffix} | attrs], inner, meta}, seen}
      else
        {node, seen}
      end
    end)
    |> elem(0)
  end

  @doc """
  Extracts the headers that carry anchors (ids) in them.

  Returns `[{tag, text, id}]` in document order for every header whose tag is
  in `headers` and which has a non-empty `id` attribute. Mirrors upstream
  `ExDoc.DocAST.extract_headers_with_ids/2`, implemented here on top of
  `map_reduce_tags/3` (same post-order traversal as upstream `reduce_tags/3`).
  """
  @spec extract_headers_with_ids(term(), [atom()]) :: [{atom(), String.t(), String.t()}]
  def extract_headers_with_ids(ast, headers) do
    {_ast, acc} =
      map_reduce_tags(ast, [], fn {tag, attrs, inner, _meta} = node, acc ->
        with true <- tag in headers,
             id = Keyword.get(attrs, :id, ""),
             content = text(inner),
             true <- id != "" and content != "" do
          {node, [{tag, content, id} | acc]}
        else
          _ -> {node, acc}
        end
      end)

    Enum.reverse(acc)
  end

  @doc """
  Walks the AST tag-by-tag, threading an accumulator.
  """
  @spec map_reduce_tags(term(), term(), function()) :: {term(), term()}
  def map_reduce_tags({tag, attrs, inner, meta}, acc, fun) do
    {inner, acc} = Enum.map_reduce(inner, acc, &map_reduce_tags(&1, &2, fun))
    fun.({tag, attrs, inner, meta}, acc)
  end

  def map_reduce_tags(list, acc, fun) when is_list(list),
    do: Enum.map_reduce(list, acc, &map_reduce_tags(&1, &2, fun))

  def map_reduce_tags(other, acc, _fun), do: {other, acc}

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

  defp to_iodata({:comment, _attrs, inner, _meta}) do
    ["<!--", inner, "-->"]
  end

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

  @doc """
  Compute a synopsis from a document by looking at its first paragraph.
  """
  @spec synopsis(term()) :: String.t()
  def synopsis({:p, _attrs, [_ | _] = inner, meta}) do
    inner =
      case Enum.split(inner, -1) do
        {pre, [post]} when is_binary(post) ->
          pre ++ [String.trim_trailing(post, ":")]

        _ ->
          inner
      end

    to_html({:p, [], remove_ids(inner), meta})
  end

  def synopsis([{:comment, _, _, _} | rest]), do: synopsis(rest)
  def synopsis([head | _]), do: synopsis(head)
  def synopsis(_other), do: ""

  defp remove_ids(ast) do
    map_tags(ast, fn {tag, attrs, inner, meta} ->
      {tag, Keyword.delete(attrs, :id), inner, meta}
    end)
  end

  @doc """
  Maps tags in the AST, first mapping child tags and then the tag itself.
  """
  @spec map_tags(term(), function()) :: term()
  def map_tags({tag, attrs, inner, meta}, fun) do
    inner =
      if is_list(inner) do
        Enum.map(inner, &map_tags(&1, fun))
      else
        inner
      end

    fun.({tag, attrs, inner, meta})
  end

  def map_tags(list, fun) when is_list(list), do: Enum.map(list, &map_tags(&1, fun))
  def map_tags(other, _fun), do: other

  defp h(value) do
    ExDoc.Utils.h(value)
  end
end
