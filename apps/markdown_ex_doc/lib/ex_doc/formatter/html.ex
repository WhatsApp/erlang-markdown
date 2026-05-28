defmodule ExDoc.Formatter.HTML do
  @moduledoc false

  alias ExDoc.Formatter.HTML.Templates

  @spec run(map(), [ExDoc.ModuleNode.t()]) :: %{entrypoint: Path.t(), build: [Path.t()]}
  def run(config, modules) do
    File.mkdir_p!(config.output)

    index = write!(config, "index.html", Templates.index_template(config, modules))

    module_files =
      Enum.map(modules, fn module ->
        filename = "#{module.id}.html"
        write!(config, filename, Templates.module_template(config, module))
      end)

    %{entrypoint: index, build: [index | module_files]}
  end

  defp write!(config, filename, content) do
    path = Path.join(config.output, filename)
    File.write!(path, content)
    path
  end
end
