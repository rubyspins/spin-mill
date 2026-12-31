# Changelog

## 0.1.1

- The gem's files have no `# frozen_string_literal: true`: run Ruby with `--enable-frozen-string-literal` to freeze string literals, as Spinel does.

## 0.1.0

First release.

- Explicit factory registration (`SpinMill.define(name, class:, parent:, build_with:, save_with:)`) with zero `method_missing` or `const_get`.
- Static, lazy and derived attributes (`attr`), factory-scoped and standalone sequences (`sequence`, `next`, `rewind_sequences!`), composable `trait` blocks, and `parent:` inheritance.
- Explicit `belongs_to(name, factory:, foreign_key:)`, `transient` options, and `after_build` / `after_create` hooks.
- `attributes_for`, `build`, `create`, `build_list`, `create_list`, `reset!`, and explicit errors for unknown factories, traits, sequences and attributes, circular attributes, and records that were not saved.
