# Code generation

The codegen image uses Python 3.14.8, Poetry 2.5.1, and Just 1.58.0. Python
dependencies are locked in `poetry.lock`; `requirements.txt` is its exported
runtime dependency list. `just poetry-lock` refreshes both files.

Regeneration has three stages. Run the Python steps in the codegen image with
the checkout mounted at `/project`, and formatting in the OTP 29 toolchain:

1. `just codegen` generates schemas and Erlang source from the checked-in inputs.
2. `make erlfmt` applies the repository's pinned Erlang formatting.
3. `just sign` updates SignedSource signatures after formatting.

Then check `git diff --exit-code -- apps/markdown apps/markdown_debug apps/markdown_test`.
Dependency upgrades should preserve generated Erlang code. The Unicode and
CommonMark inputs are versioned separately; `just commonmark` refreshes those
inputs and may change parser behavior.

Generated suites belong to `codegen/test/`. Keep handwritten regression cases
in separate suites, such as `markdown_doc_labels_SUITE`, so regeneration retains
their assertions.
