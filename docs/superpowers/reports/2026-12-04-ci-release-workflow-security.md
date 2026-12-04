# Security Review: ci/release-workflow

Date: 2026-12-04. Scope: diff of `ci/release-workflow` against `origin/main`: `.github/workflows/release.yml`, `scripts/build-release.sh` and the README.

## Result

No findings.

## Checked Areas

- Token exposure: the workflow passes the token only to one `git fetch` through `http.extraheader`. Git does not write the token to `.git/config`. GitHub masks the token in logs.
- Script injection: `run` scripts interpolate only `github.sha` and `github.repository`. The tag name reaches the scripts only as the quoted variable `$GITHUB_REF_NAME`. A tag push already requires write access.
- Archive contents: `git archive` takes tracked files of `HEAD` only. Ignored files and secrets do not enter the archive. The pathspec removes `tests/`.
- Permissions: `contents: write` is the minimum for `gh release create`.
