# Changelog

## 1.0.5 — 2027-01-01

- Updated the license year to 2027

## 1.0.4 — 2026-09-12

- Added the `vibe_check` dev dependency (`^1.0.1`) and switched static analysis
  to its Nylo rule set (`package:vibe_check/nylo.yaml`) with the analyzer
  plugin enabled.
- Added explicit type annotations to local variables across the library,
  tests, example and tooling. No behaviour or public API changes.

## 1.0.3 — 2026-09-07

- Raised the minimum `dio` constraint to `^5.11.1`.
- Updated dev dependency `test` to `^1.32.0`.

## 1.0.2 — 2026-08-02

- Raised the minimum `dio` constraint to `^5.11.0`.
- Updated dev dependencies: `lints` to `^6.1.0`, `test` to `^1.31.2`.

## 1.0.1 — 2026-07-15

- Fixed a broken link in the README pointing to the companion
  `nylo/smalljson` Laravel package repository.

## 1.0.0 — 2026-07-13

Initial release.

- `SmallJsonInterceptor` for Dio: advertises support via `X-Small-Json`,
  decodes `application/vnd.smalljson+json` responses in place (including
  error responses), rewrites the content type back to `application/json`,
  and surfaces corrupt envelopes as `DioException`s.
- `SmallJsonCodec` implementing SmallJson wire format v1: packed
  mode everywhere, deflate mode on `dart:io` platforms (web advertises
  packed-only automatically).
- Strict envelope validation with typed exceptions.
- Cross-implementation test vectors shared with the `nylo/smalljson`
  Laravel package, verified in both directions.
