# Releasing packages

Each production package is released on its own, as one DAR attached to one
GitHub Release. A release tag has the form `<package-name>-<package-version>`,
for example `openzeppelin-token-cip112-v1-1.0.0`.

## Release branch

A release starts from a `release/<component>-v<version>` branch, for example
`release/token-cip112-v1.0.0`. The branch starts at the commit whose package
sources are released. Only release changes merge into it, such as package
versions and `CHANGELOG.md`. Daml sources on the branch do not change.

On the branch:

1. Set `version:` in the `daml.yaml` of each package to release.
2. Move the package entries out of `Unreleased` in `CHANGELOG.md` into a
   section for the release. The section heading contains the package version,
   for example `## Token CIP-0112 1.0.0 - 2026-12-16`.
3. Merge the changes through a pull request, so that `ci` and `test coverage`
   pass on the release commit.

## Tags and draft releases

Push one tag per package on the release commit:

```sh
git tag -a openzeppelin-token-cip112-types-v1-1.0.0 -m "openzeppelin-token-cip112-types-v1 1.0.0" <release-commit>
git push origin openzeppelin-token-cip112-types-v1-1.0.0
```

The `release` workflow runs on each tag. It:

1. Checks that the tag names exactly one package under `packages/` and that the
   package declares the tag version.
2. Builds all packages, checks the package boundaries, and runs the tests with
   the coverage gate.
3. Creates a draft GitHub Release with the DAR, `LICENSE`, and the license files
   below. `scripts/release-notes.sh` writes the release notes: the package
   entries of the release section in `CHANGELOG.md`, the main package ID, and a
   link to the DAR.

A maintainer reviews the draft and publishes it.

## After publication

On `main`, a pull request:

1. Copies each published DAR to
   `dars/released/<package-name>/<package-version>/<package-name>-<package-version>.dar`.
2. Adds a `kind: release` entry for each DAR to `dars/manifest.yaml`, with the
   DAR SHA-256 and the package IDs that `dpm damlc inspect-dar --json` reports
   for the DAR.
3. Adds the DAR SHA-256 to the audit entry in `audits/README.md` when an audit
   covers the package.
4. Brings the release section of `CHANGELOG.md` to `main`.

## License files

A DAR has no place for license files, so each GitHub Release attaches them as
release assets next to the DAR. Every release attaches `LICENSE`.

The token and async vault packages also contain Apache-2.0 code. Each of their
DARs bundles Splice token standard packages from `dars/vendor/` as compiled
DALFs, and two of the token packages contain source derived from the Splice
TestTokenV2 example and the Splice `splice-token-standard-utils` package:

| Package | Apache-2.0 content in the DAR |
|---|---|
| `openzeppelin-token-cip112-types-v1` | Splice DALFs |
| `openzeppelin-token-cip112-utils` | Splice DALFs; `OpenZeppelin.Token.Cip112.Utils.Holding`, `.Transfer`, and `.Allocation` |
| `openzeppelin-token-cip112-v1` | Splice DALFs; `OpenZeppelin.Token.Cip112.V1.Holding` and `.Registry` |
| `openzeppelin-api-async-vault-v1` | Splice DALFs |
| `openzeppelin-async-vault-types-v1` | Splice DALFs |
| `openzeppelin-async-vault-utils` | Splice DALFs |
| `openzeppelin-async-vault-v1` | Splice DALFs |
| `openzeppelin-async-vault-permits-v1` | Splice DALFs |

A release of one of these packages:

1. Attaches `LICENSES/Apache-2.0.txt` in addition to `LICENSE`.
2. Records `license: MIT AND Apache-2.0` in its `dars/manifest.yaml` entry.

If the Splice release tag recorded in `dars/manifest.yaml` contains a `NOTICE`
file, the release also attaches that file. Splice `0.8.3` has none.

A package that adds a Splice dependency or Splice-derived source joins the
table above.
