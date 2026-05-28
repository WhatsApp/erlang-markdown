repo_root = Path.expand("../../..", __DIR__)

ebin_paths =
  repo_root
  |> Path.join("_build/default/lib/*/ebin")
  |> Path.wildcard()

if ebin_paths == [] do
  IO.puts(:stderr, """

  No compiled umbrella beams found at _build/default/lib/*/ebin.

  markdown_ex_doc tests load :markdown (and friends) from the umbrella's
  rebar3 build output. Compile the umbrella first, then re-run mix test:

      (from the umbrella root) rebar3 compile
      (from this directory)    mix test
  """)

  System.halt(1)
end

Enum.each(ebin_paths, &Code.prepend_path/1)

ExUnit.start()
