defmodule Markdown.ExDoc.Utils do
  @moduledoc false

  @doc """
  HTML escapes the given string.
  """
  @spec h(String.t()) :: String.t()
  def h(string) do
    String.replace(string, ~w|& < > "|, fn
      "&" -> "&amp;"
      "<" -> "&lt;"
      ">" -> "&gt;"
      ~S(") -> "&quot;"
    end)
  end

  @doc """
  Strips HTML tags from `text`, replacing each tag with `replace_with`.

  Mirrors upstream `ExDoc.Utils.strip_tags/2`; used to turn rendered or
  markdown fragments into plain search text.
  """
  @spec strip_tags(String.t(), String.t()) :: String.t()
  def strip_tags(text, replace_with \\ "") when is_binary(text) do
    clean_html_regex = ~r/<\/?\s*[a-zA-Z]+(?:[^>=]|='[^']*'|="[^"]*"|=[^'"][^\s>]*)*>/
    String.replace(text, clean_html_regex, replace_with)
  end

  @doc """
  Generates a stable, URL-friendly ID from a string.

  Mirrors upstream `ExDoc.Utils.text_to_id/1` closely so generated anchors
  match what the reference implementation emits.
  """
  @spec text_to_id(String.t() | atom()) :: String.t()
  def text_to_id(atom) when is_atom(atom), do: text_to_id(Atom.to_string(atom))

  def text_to_id(text) when is_binary(text) do
    text
    |> String.replace(~r/&#\d+;/, "")
    |> String.replace(~r/&[A-Za-z0-9]+;/, "")
    |> String.replace(~r/\W+/u, "-")
    |> String.trim("-")
    |> String.downcase()
  end

  # ExDoc v0.40.4's ordering keeps numbered names, arities, punctuation and
  # Unicode decomposition consistent across pages, navigation and search.
  def natural_sort_by(enumerable, mapper) when is_function(mapper, 1) do
    Enum.sort_by(enumerable, fn element ->
      element |> mapper.() |> :unicode.characters_to_nfkd_list() |> make_sortable()
    end)
  end

  defp make_sortable([digit | chars]) when digit in ?0..?9 do
    {digits, chars} = Enum.split_while(chars, &(&1 in ?0..?9))
    [-1_000_000_000 + List.to_integer([digit | digits]) | make_sortable(chars)]
  end

  defp make_sortable([?! | chars]), do: [?0 | make_sortable(chars)]
  defp make_sortable([?? | chars]), do: [?1 | make_sortable(chars)]
  defp make_sortable([?_ | chars]), do: [?2 | make_sortable(chars)]

  defp make_sortable([char | chars]) when char in ?a..?z,
    do: [char - 31.5 | make_sortable(chars)]

  defp make_sortable([char | chars]), do: [char | make_sortable(chars)]
  defp make_sortable([]), do: []

  # Upstream `ExDoc.Utils.to_json/1` walks `Map.to_list/1`. Since OTP 26,
  # small maps order atom keys by atom-table index, so upstream's key order is
  # the order in which its escript VM created these atoms, not something this
  # VM reproduces. This is that order, recorded inside the v0.40.4 OTP 29
  # escript for every key its sidebar and search payloads can contain.
  @json_key_order ~w(id name type version nodes deprecated group modules title doc
                     items key sections proglang extras url nested_context
                     nested_title ref labels anchor content_type producer headers
                     tasks nodeGroups searchData)a
                  |> Enum.with_index()
                  |> Map.new()

  @doc """
  A very simple JSON encoder.

  Mirrors upstream `ExDoc.Utils.to_json/1` so we can serialize sidebar data
  without taking on a JSON dependency. Map keys must be atoms; known keys are
  emitted in the reference escript's order and any others follow them.
  """
  @spec to_json(term()) :: iodata()
  def to_json(nil), do: "null"
  def to_json(true), do: "true"
  def to_json(false), do: "false"

  def to_json(map) when is_map(map) do
    mapped =
      map
      |> Map.to_list()
      |> Enum.sort_by(fn {key, _value} -> Map.get(@json_key_order, key, :unknown) end)
      |> Enum.map_intersperse(?,, fn {key, value} ->
        [key |> Atom.to_string() |> inspect(), ?:, to_json(value)]
      end)

    [?{, mapped, ?}]
  end

  def to_json(list) when is_list(list) do
    mapped = Enum.map_intersperse(list, ?,, &to_json/1)
    [?[, mapped, ?]]
  end

  def to_json(atom) when is_atom(atom) do
    atom |> Atom.to_string() |> inspect()
  end

  def to_json(binary) when is_binary(binary) do
    to_json_string(binary, "\"")
  end

  def to_json(integer) when is_integer(integer) do
    Integer.to_string(integer)
  end

  defp to_json_string(<<?\b, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\b">>)

  defp to_json_string(<<?\t, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\t">>)

  defp to_json_string(<<?\n, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\n">>)

  defp to_json_string(<<?\f, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\f">>)

  defp to_json_string(<<?\r, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\r">>)

  defp to_json_string(<<?\\, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\\\">>)

  defp to_json_string(<<?", rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, "\\\"">>)

  defp to_json_string(<<x, rest::binary>>, acc) when x <= 0x000F,
    do: to_json_string(rest, <<acc::binary, "\\u000", Integer.to_string(x, 16)::binary>>)

  defp to_json_string(<<x, rest::binary>>, acc) when x <= 0x001F,
    do: to_json_string(rest, <<acc::binary, "\\u00", Integer.to_string(x, 16)::binary>>)

  defp to_json_string(<<x, rest::binary>>, acc),
    do: to_json_string(rest, <<acc::binary, x>>)

  defp to_json_string(<<>>, acc), do: <<acc::binary, "\"">>
end
