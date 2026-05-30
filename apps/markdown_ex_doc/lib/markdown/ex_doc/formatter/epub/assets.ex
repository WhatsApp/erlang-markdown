defmodule Markdown.ExDoc.Formatter.EPUB.Assets do
  @moduledoc false

  @spec dist(atom() | String.t()) :: [{String.t(), binary()}]
  def dist(proglang), do: dist_js() ++ dist_css(proglang)

  @spec metainfo() :: [{String.t(), binary()}]
  def metainfo, do: read_all!("metainfo/*")

  @spec js_filename() :: String.t()
  def js_filename, do: dist_js() |> extract_filename!()

  @spec css_filename(atom() | String.t()) :: String.t()
  def css_filename(language), do: dist_css(language) |> extract_filename!()

  defp dist_js, do: read_all!("dist/*.js")
  defp dist_css(:elixir), do: read_all!("dist/epub-elixir-*.css")
  defp dist_css(:erlang), do: read_all!("dist/epub-erlang-*.css")
  defp dist_css("elixir"), do: dist_css(:elixir)
  defp dist_css("erlang"), do: dist_css(:erlang)
  defp dist_css(_other), do: dist_css(:erlang)

  defp read_all!(pattern) do
    paths =
      epub_dir()
      |> Path.join(pattern)
      |> Path.wildcard()
      |> Enum.filter(&File.regular?/1)
      |> Enum.sort()

    case paths do
      [] ->
        raise """
        could not find built EPUB assets matching #{pattern} in #{epub_dir()}.
        Run `npm run --prefix assets build` from apps/markdown_ex_doc.
        """

      paths ->
        Enum.map(paths, fn path -> {Path.basename(path), File.read!(path)} end)
    end
  end

  defp extract_filename!([{filename, _content}]), do: filename

  defp epub_dir do
    Path.expand("../../../../../formatters/epub", __DIR__)
  end
end
