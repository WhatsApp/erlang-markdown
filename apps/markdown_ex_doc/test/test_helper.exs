repo_root = Path.expand("../../..", __DIR__)

ebin_paths =
  repo_root
  |> Path.join("_build/default/lib/*/ebin")
  |> Path.wildcard()

Enum.each(ebin_paths, &Code.prepend_path/1)

ExUnit.start()
