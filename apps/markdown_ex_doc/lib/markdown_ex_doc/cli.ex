defmodule MarkdownExDoc.CLI do
  @moduledoc false

  @switches [
    canonical: :string,
    config: :string,
    formatter: [:keep, :string],
    language: :string,
    logo: :string,
    output: :string,
    package: :string,
    paths: [:keep, :string],
    quiet: :boolean,
    source_ref: :string
  ]

  @aliases [
    c: :config,
    f: :formatter,
    l: :logo,
    o: :output,
    q: :quiet
  ]

  @doc """
  Entry point invoked by the rebar3 provider via `mix markdown_ex_doc`.

  Mirrors the upstream `ExDoc.CLI.main/1` argv shape:
  `[project, version, ebin_dir, ...switches]`.

  For now this writes a stub HTML tree into the output directory so the
  end-to-end provider wiring can be validated without the formatter port.
  """
  @spec main([String.t()]) :: :ok
  def main(args) when is_list(args) do
    {opts, positional} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    case positional do
      [project, version, ebin_dir | _rest] ->
        config = read_config(opts[:config])
        formatters = pick_formatters(opts, config)
        merged = Keyword.merge(config, scalar_opts(opts))
        output = merged[:output] || "doc"

        Enum.each(formatters, fn formatter ->
          render_stub(formatter, project, version, ebin_dir, output, merged)
        end)

        :ok

      _ ->
        IO.puts(:stderr, "markdown_ex_doc: expected `project version ebin_dir [opts]`")
        exit({:shutdown, 1})
    end
  end

  defp scalar_opts(opts) do
    opts
    |> Enum.flat_map(fn
      {:formatter, _} -> []
      {:paths, _} -> []
      {:config, _} -> []
      pair -> [pair]
    end)
  end

  defp pick_formatters(opts, config) do
    case Keyword.get_values(opts, :formatter) do
      [] -> List.wrap(config[:formatters] || ["html"])
      values -> values
    end
  end

  defp read_config(nil), do: []

  defp read_config(path) do
    case Path.extname(path) do
      ".exs" ->
        {result, _} = Code.eval_string(File.read!(path))

        unless is_list(result) do
          raise "expected keyword list from config: #{inspect(path)}"
        end

        result

      ".config" ->
        case :file.consult(path) do
          {:ok, terms} -> terms
          {:error, reason} -> raise "error reading #{path}: #{inspect(reason)}"
        end

      other ->
        raise "expected .exs or .config config file, got: #{inspect(other)}"
    end
  end

  defp render_stub("html", project, version, _ebin_dir, output, opts) do
    File.mkdir_p!(output)
    main = to_string(opts[:main] || "api-reference")
    file = Path.join(output, "index.html")
    File.write!(file, html_stub(project, version, main, opts))

    unless opts[:quiet] do
      IO.puts("View html docs at #{inspect(file)}")
    end
  end

  defp render_stub("epub", _project, _version, _ebin_dir, output, opts) do
    File.mkdir_p!(output)
    file = Path.join(output, "stub.epub")
    File.write!(file, "")

    unless opts[:quiet] do
      IO.puts("View epub docs at #{inspect(file)}")
    end
  end

  defp render_stub(other, _project, _version, _ebin_dir, _output, _opts) do
    IO.puts(:stderr, "markdown_ex_doc: unknown formatter #{inspect(other)}; skipping")
  end

  defp html_stub(project, version, main, opts) do
    source = opts[:source_url] || ""

    """
    <!DOCTYPE html>
    <html lang="#{Keyword.get(opts, :language, "en")}">
      <head>
        <meta charset="utf-8" />
        <title>#{escape(project)} v#{escape(to_string(version))}</title>
      </head>
      <body class="markdown-ex-doc-stub">
        <h1>#{escape(project)} <small>v#{escape(to_string(version))}</small></h1>
        <p>Documentation entry point: <code>#{escape(main)}</code></p>
        <p>Source: <code>#{escape(to_string(source))}</code></p>
        <p><em>Stub output from markdown_ex_doc; the HTML formatter port
        will replace this page in a follow-up slice.</em></p>
      </body>
    </html>
    """
  end

  defp escape(value) when is_binary(value) do
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
  end

  defp escape(value), do: escape(to_string(value))
end
