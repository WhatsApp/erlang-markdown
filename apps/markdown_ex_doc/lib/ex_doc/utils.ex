defmodule ExDoc.Utils do
  @moduledoc false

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
end
