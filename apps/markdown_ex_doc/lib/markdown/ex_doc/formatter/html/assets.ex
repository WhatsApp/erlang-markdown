defmodule Markdown.ExDoc.Formatter.HTML.Assets do
  @moduledoc false

  # Mirrors upstream `ExDoc.Formatter.HTML.Assets.dist/1` and `fonts/0`:
  # `{basename, content}` pairs copied into the output's `dist` directory.
  @spec dist(atom() | String.t()) :: [{String.t(), binary()}]
  def dist(proglang) do
    read_all("html-*.js") ++
      read_all("html-#{normalize_proglang(proglang)}-*.css") ++ read_all("*.LICENSE.txt")
  end

  @spec fonts() :: [{String.t(), binary()}]
  def fonts, do: read_all("*.woff2")

  @spec inline_js_source() :: String.t()
  def inline_js_source, do: read_one!("inline_html-*.js")

  @spec js_filename() :: String.t()
  def js_filename, do: basename_one!("html-*.js")

  @spec css_filename(atom() | String.t()) :: String.t()
  def css_filename(:elixir), do: basename_one!("html-elixir-*.css")
  def css_filename(:erlang), do: basename_one!("html-erlang-*.css")
  def css_filename("elixir"), do: css_filename(:elixir)
  def css_filename("erlang"), do: css_filename(:erlang)
  def css_filename(_other), do: css_filename(:erlang)

  @spec rev(Path.t(), String.t()) :: Path.t()
  def rev(output, pattern) do
    output = Path.expand(output)

    matches =
      output
      |> Path.join(pattern)
      |> Path.wildcard()

    case matches do
      [] -> raise "could not find matching #{output}/#{pattern}"
      [asset | _] -> Path.relative_to(asset, output)
    end
  end

  defp basename_one!(pattern) do
    pattern
    |> find_one!()
    |> Path.basename()
  end

  defp read_one!(pattern) do
    pattern
    |> find_one!()
    |> File.read!()
  end

  defp read_all(pattern) do
    dist_dir()
    |> Path.join(pattern)
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&{Path.basename(&1), File.read!(&1)})
  end

  defp find_one!(pattern) do
    dist_dir = dist_dir()

    matches =
      dist_dir
      |> Path.join(pattern)
      |> Path.wildcard()

    case matches do
      [path] -> path
      [] -> raise "could not find built HTML asset matching #{pattern} in #{dist_dir}"
      paths -> raise "expected one asset matching #{pattern}, got: #{inspect(paths)}"
    end
  end

  defp normalize_proglang(:elixir), do: "elixir"
  defp normalize_proglang(:erlang), do: "erlang"
  defp normalize_proglang("elixir"), do: "elixir"
  defp normalize_proglang("erlang"), do: "erlang"
  defp normalize_proglang(_other), do: "erlang"

  defp dist_dir do
    Path.expand("../../../../../formatters/html/dist", __DIR__)
  end
end
