defmodule Markdown.ExDoc.HTMLTokens do
  @moduledoc false

  # ExDoc 0.40.4 bundles Makeup HTML 0.2. The current lexer understands quoted
  # attributes and entities, whereas the release formats their individual words.
  # Adapt its tokens here; do not change the registered lexer or parser dialect.
  def for_ex_doc(tokens), do: convert(tokens, false)

  defp convert([], _text?), do: []

  defp convert(
         [{:punctuation, _, opening} = open, {:name_tag, _, _} = name | rest],
         _text?
       )
       when opening in ["<", "</"] do
    {attributes, rest} =
      Enum.split_while(rest, fn
        {:punctuation, _, closing} when closing in [">", "/>"] -> false
        _ -> true
      end)

    attributes = attributes |> values() |> words() |> attributes()
    [open, name | attributes ++ convert(rest, false)]
  end

  defp convert([{:punctuation, _, ">"} = token | rest], _text?),
    do: [token | convert(rest, true)]

  defp convert([{:comment_multiline, metadata, value} | rest], _text?),
    do: [{:comment, metadata, value} | convert(rest, true)]

  defp convert([{type, _, _} | _] = tokens, text?) when type in [:text, :name_entity] do
    {text, rest} = Enum.split_while(tokens, &(elem(&1, 0) in [:text, :name_entity]))
    value = values(text)

    converted =
      if text?,
        do: [{:string, %{language: :html}, value}],
        else: Enum.map(words(value), &stringify/1)

    converted ++ convert(rest, text?)
  end

  defp convert([token | rest], text?), do: [token | convert(rest, text?)]

  defp values(tokens), do: tokens |> Enum.map(&elem(&1, 2)) |> IO.iodata_to_binary()

  # Tabs were ordinary characters in the release lexer, not word separators.
  defp words(value) do
    for [word] <- Regex.scan(~r/[\r\n\f ]+|=|[^=\r\n\f ]+/u, value) do
      type =
        cond do
          word == "=" -> :operator
          Regex.match?(~r/\A[\r\n\f ]+\z/, word) -> :whitespace
          Regex.match?(~r/\A[a-zA-Z0-9_.:-]+\z/, word) -> :keyword
          true -> :string
        end

      {type, %{language: :html}, word}
    end
  end

  defp attributes([
         {:keyword, metadata, name},
         {:operator, _, _} = operator,
         {_, value_metadata, value}
         | rest
       ]) do
    [
      {:name_attribute, metadata, name},
      operator,
      {:string, value_metadata, value}
      | attributes(rest)
    ]
  end

  defp attributes([{:keyword, metadata, name} | rest]),
    do: [{:name_attribute, metadata, name} | attributes(rest)]

  defp attributes([token | rest]), do: [token | attributes(rest)]
  defp attributes([]), do: []

  defp stringify({:keyword, metadata, value}), do: {:string, metadata, value}
  defp stringify(token), do: token
end
