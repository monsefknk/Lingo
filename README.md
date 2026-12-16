# Lingo — a linter for Xcode String Catalogs

[![CI](https://github.com/monsefknk/Lingo/actions/workflows/ci.yml/badge.svg)](https://github.com/monsefknk/Lingo/actions/workflows/ci.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![macOS 13](https://img.shields.io/badge/macOS-13%2B-000?logo=apple)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

Xcode's String Catalogs (`.xcstrings`) make localisation easy to start and easy to break. A translator
swaps `%lld` for `%@`, drops an argument, or a new string ships untranslated, and nothing complains until
the app crashes or shows English in the middle of French. **Lingo catches that in CI.**

```text
$ lingo check Examples/Localizable.xcstrings
error: [placeholders] "%lld items" de (plural.other): uses %@, which the source "%lld items" doesn't have
error: [missing] "Delete" has no de translation
error: [untranslated] "Delete" fr translation is empty or not started
error: [placeholders] "Hello, %@! You have %lld new messages." de: is missing %lld (argument 2)
warning: [stale] "Old onboarding title" no longer used in code; remove it from the catalog
error: [placeholders] "Saved %.1f%% of your battery" de: argument 1 is %d but the source uses %.1f
warning: [needs-review] "Settings" de translation is marked as needing review

Examples/Localizable.xcstrings: 5 errors, 2 warnings

$ lingo stats Examples/Localizable.xcstrings
de       ███████████████████░░░░░  80.0%  4/5
fr       ███████████████████░░░░░  80.0%  4/5
```

## Rules

| Rule | Severity | Catches |
|---|---|---|
| `placeholders` | error | Missing, extra or mismatched format specifiers (`%@`, `%lld`, `%.1f`…), with positional `%2$@` support |
| `missing` | error | A required language has no entry for the key |
| `untranslated` | error | An entry exists but is empty or still in the `new` state |
| `needs-review` | warning | Xcode marked the translation as needing review after the source changed |
| `stale` | warning | The key is no longer used in code |

Placeholders are compared by **argument position and kind**, not spelling: `%d` and `%lld` both take an
integer, and a French translation may reorder arguments with `%2$lld … %1$@`. Plural forms are allowed to
drop the count ("Un article" for `%lld item`) but not to add or change arguments. Keys marked
*Don't translate* are skipped.

## Usage

```bash
swift build -c release
.build/release/lingo check App/Localizable.xcstrings          # every language in the catalog
.build/release/lingo check *.xcstrings --languages fr,de --strict
.build/release/lingo check App/Localizable.xcstrings --disable stale --format json
.build/release/lingo stats App/Localizable.xcstrings
```

`check` exits with status 1 when there are errors (or any finding, with `--strict`).

### In GitHub Actions

`--format github` prints workflow commands, so every problem becomes an annotation on the pull request:

```yaml
- name: Lint translations
  run: swift run --package-path Tools/Lingo lingo check App/Localizable.xcstrings --format github
```

## Design

- `LingoCore` has no dependencies. It decodes only the parts of the catalog it needs, so new Xcode
  fields don't break it, and it flattens plural and device variations into concrete strings.
- The placeholder parser understands flags, width, precision, length modifiers, positional indices and
  `%%`, and classifies each specifier by the kind of argument it consumes.
- The `lingo` executable is a thin layer on [swift-argument-parser](https://github.com/apple/swift-argument-parser).

```bash
swift test   # 13 tests
```

## License

MIT — see [LICENSE](LICENSE).
