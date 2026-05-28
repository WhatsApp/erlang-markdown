repo_root = Path.expand("../../..", __DIR__)

repo_root
|> Path.join("_build/default/lib/*/ebin")
|> Path.wildcard()
|> Enum.each(&Code.prepend_path/1)

ExUnit.start()
