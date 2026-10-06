ExUnit.start()

defmodule MarkdownExDoc.CLIFixture do
  @moduledoc false

  # These are Erlang CLI fixtures. Supply real .app/BEAM inputs and an explicit
  # language, and run from the fixture's project directory as ExDoc expects.
  # The existing authored Docs chunks and every output assertion stay intact.
  def generate([_project, _version, ebin | _] = args) do
    root = Path.dirname(ebin)
    File.mkdir_p!(ebin)

    modules =
      for file <- Path.wildcard(Path.join(root, "doc/chunks/*.chunk")) do
        module = file |> Path.basename(".chunk") |> String.to_atom()
        docs = File.read!(file)
        compile_fixture(module, docs, root, ebin)
        module
      end

    File.write!(
      Path.join(ebin, "demo.app"),
      :io_lib.format(~c"~p.~n", [
        {:application, :demo, [vsn: ~c"1.0", modules: modules, applications: [:kernel, :stdlib]]}
      ])
    )

    try do
      File.cd!(root, fn -> MarkdownExDoc.CLI.main(args ++ ["--proglang", "erlang"]) end)
    after
      for module <- modules do
        :code.purge(module)
        :code.delete(module)
      end

      Code.delete_path(ebin)
    end
  end

  defp compile_fixture(module, docs, root, ebin) do
    {:docs_v1, _, _, _, _, _, entries} = :erlang.binary_to_term(docs)
    source = root |> Path.join("#{module}.erl") |> String.to_charlist()

    functions = for {{:function, name, arity}, _, _, _, _} <- entries, do: {name, arity}

    forms = [
      {:attribute, 1, :file, {source, 1}},
      {:attribute, 1, :module, module},
      {:attribute, 1, :export, functions}
    ]

    forms =
      forms ++
        for {name, arity} <- functions do
          args = for _ <- 1..arity//1, do: {:var, 1, :_}
          {:function, 1, name, arity, [{:clause, 1, args, [], [{:atom, 1, :ok}]}]}
        end

    {:ok, ^module, beam, []} =
      :compile.forms(forms, [:binary, :debug_info, :return_errors, :return_warnings])

    {:ok, ^module, chunks} = :beam_lib.all_chunks(beam)
    chunks = List.keystore(chunks, ~c"Docs", 0, {~c"Docs", docs})
    {:ok, beam} = :beam_lib.build_module(chunks)
    File.write!(Path.join(ebin, "#{module}.beam"), beam)
  end
end
