defmodule Markdown.ExDoc.Formatter.HTML.Assets do
  @moduledoc false

  @spec copy_dist!(Path.t(), atom() | String.t()) :: [Path.t()]
  def copy_dist!(output, proglang) do
    target = Path.join(output, "dist")
    File.mkdir_p!(target)

    Enum.map(dist_files(proglang), fn source ->
      destination = Path.join(target, Path.basename(source))
      File.cp!(source, destination)
      Path.relative_to(destination, output)
    end)
  end

  @spec dist_files(atom() | String.t()) :: [Path.t()]
  def dist_files(proglang) do
    [
      "html-*.js",
      "html-#{normalize_proglang(proglang)}-*.css",
      "lato-latin-*.woff2",
      "lato-latin-ext-*.woff2",
      "remixicon-*.woff2"
    ]
    |> Enum.flat_map(&find_all!/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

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

  defp find_all!(pattern) do
    matches =
      dist_dir()
      |> Path.join(pattern)
      |> Path.wildcard()
      |> Enum.filter(&File.regular?/1)

    case matches do
      [] -> raise "could not find built HTML asset matching #{pattern} in #{dist_dir()}"
      paths -> paths
    end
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
