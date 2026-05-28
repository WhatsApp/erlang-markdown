defmodule ExDoc.Formatter.HTML do
  @moduledoc false

  alias ExDoc.Formatter.HTML.Templates

  @spec run(map(), [ExDoc.ModuleNode.t()], [ExDoc.ExtraNode.t() | ExDoc.URLNode.t()]) ::
          %{entrypoint: Path.t(), build: [Path.t()]}
  def run(config, modules, extras \\ []) do
    File.mkdir_p!(config.output)

    extra_files =
      extras
      |> Enum.filter(&match?(%ExDoc.ExtraNode{}, &1))
      |> Enum.map(fn extra ->
        write!(config, "#{extra.id}.html", Templates.extra_template(config, extra))
      end)

    main_id = main_extra_id(config.main, extras)
    main_extra = main_id && Enum.find(extras, &match?(%ExDoc.ExtraNode{id: ^main_id}, &1))

    index_content =
      cond do
        main_extra ->
          Templates.extra_template(config, main_extra)

        true ->
          Templates.index_template(config, modules, extras)
      end

    index = write!(config, "index.html", index_content)

    module_files =
      Enum.map(modules, fn module ->
        filename = "#{module.id}.html"
        write!(config, filename, Templates.module_template(config, module, extras))
      end)

    %{entrypoint: index, build: [index | extra_files ++ module_files]}
  end

  defp main_extra_id(nil, _extras), do: nil
  defp main_extra_id("", _extras), do: nil

  defp main_extra_id(main, extras) when is_binary(main) do
    target = String.downcase(main)

    case Enum.find(extras, &match?(%ExDoc.ExtraNode{id: ^target}, &1)) do
      %ExDoc.ExtraNode{} -> target
      _ -> nil
    end
  end

  defp write!(config, filename, content) do
    path = Path.join(config.output, filename)
    File.write!(path, content)
    path
  end
end
