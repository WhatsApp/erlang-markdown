# Upstream ExDoc

This fork incorporates the applicable changes through ExDoc v0.40.4:

- Repository: `https://github.com/elixir-lang/ex_doc`
- Release: `v0.40.4` (2026-09-03)
- Commit: `80270f3a4c4fe0d85c4b86029128e50995fcc21a`
- Previous snapshot: `281d449e820e8b46aa30c18a91ad49073599fb97`

The 22-commit update includes package-subdomain HexDocs links, navigation across
documentation builds, `api_reference_noindex`, reproducible Makeup group IDs,
stable EPUB identifiers and `SOURCE_DATE_EPOCH` metadata, and the Remix Design
Apache-2.0 font notices. Frontend bundles are rebuilt from the updated sources.
The self-doc parity repairs additionally port application-level shell lexer
registration, natural entry sorting, opaque/optional-callback metadata, the
HTML extra-page template and EPUB's `samp` highlight tags. The local adapter
matches the reference's inline-code whitespace, list padding and table alignment.

The config structs, CLI, BEAM retriever, Erlang and Elixir language modules,
source URL handling, formatter orchestration, Markdown formatter and `mix docs`
task now follow v0.40.4. This includes function-valued source URL patterns and
OTP's grouping, annotation, search, asset and warning options. Legacy raw-chunk
retrieval remains available through `Retriever.Chunks`. The fork keeps its
`Markdown.ExDoc.*` namespace, application version and local `markdown` adapter;
EarmarkParser is not a production dependency. These ports do not establish
complete output parity; see [PARITY.md](PARITY.md).

Existing Hex/npm toolchain upgrades are retained where newer than this release's
lockfile. In particular, the frontend uses ESLint 10 with Standard's attributed
rule list, rather than upstream's older lint configuration.
The added HTML and C lexer packages use their latest releases, 1.0.0 and 0.1.1.
An ExDoc-only token adapter maps HTML text, quoted attributes, comments and
entities to the reference formatting without changing their bytes or the
registered lexer. The Markdown adapter also handles Earmark's multiword fences,
unbalanced brackets inside links, and padded/marker-only list behavior. Forty
exact reference fixtures cover these cases. Native parser behavior is unchanged.
Additional fixtures cover terminal paragraph spaces, continuation indentation,
and sorted and combined inline attributes found in OTP's documentation.

Generated documentation names the mirrored release, `ExDoc v0.40.4`, as its
producer, exactly as that release does; the application keeps its own version.
Formatters record `.build` manifests and redirects as upstream does, and JSON
payload keys follow the order recorded inside the release escript.

Full self-doc output parity remains required. Complete comparisons now differ
only in four frontend assets built from upstream's unchanged sources with newer
handlebars, swup, @swup/a11y-plugin and @fontsource/lato releases, plus the
pages and manifest that name them. All 38 OTP source doc sets have now been
attempted with their Makefile arguments; renderer differences and source-build
failures remain. The top-100 Hex comparison, including Elixir packages, remains
required work.

The reference comparison uses the release's `ex_doc_otp_29` escript, SHA-256
`a7380157280beba3e8772edc9070f114681a807ab51cea5143516afff5ef12c8`, verified
against the GitHub release metadata.
OTP source comparisons use the build's actual `ex_doc_otp_28` v0.40.4 escript,
SHA-256 `118ba88f04a1bedf665d34f3c1f6312c6d28fcbea34bb1166c74c54339e02b69`,
verified against both the source checksum and release checksum. In-VM probes
confirm that the two escripts use the same JSON key order on OTP 29.1.1.
