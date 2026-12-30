# SpinMill

Build test records with explicit factories, sequences, traits, and associations — a CRuby and [Spinel](https://github.com/rubyspins/spinel) replacement for `factory_bot` with zero runtime dependencies.

```ruby
# Gemfile: gem "spin-mill"
require "spin_mill"

SpinMill.define(:user, class: User) do |f|
  f.sequence(:email) { |n| "user#{n}@example.com" }
  f.attr(:name) { "Alice" }
  f.attr(:role, "member")

  f.trait(:admin) do |t|
    t.attr(:role, "admin")
  end
end

SpinMill.define(:post, class: Post) do |f|
  f.belongs_to(:user, factory: :user, foreign_key: :user_id)
  f.sequence(:title) { |n| "Post #{n}" }
  f.attr(:published, true)
end

user = SpinMill.create(:user, :admin, name: "Bob")
post = SpinMill.build(:post, user: user)
attrs = SpinMill.attributes_for(:user)
list = SpinMill.create_list(:post, 3, user: user)
SpinMill.rewind_sequences!
```

## Features

- **Explicit class references:** pass `class:` (or `parent:`) directly — no `method_missing`, no `Object.const_get`, and no file autoloading.
- **Attributes, sequences & traits:** static values (`f.attr(:role, "member")`), lazy blocks (`f.attr(:name) { "Alice" }`), values derived from others in any order (`f.attr(:email) { |a| "#{a[:name].downcase}@example.com" }`, with transients as a second argument), per-factory and standalone sequences (`SpinMill.sequence`, `SpinMill.next`, `SpinMill.rewind_sequences!`), composable `f.trait(:admin)`, and `parent:` factory inheritance. The last declaration of a name wins, then what the caller passes. Array, Hash and String defaults are copied for each record.
- **Associations:** `f.belongs_to(:user, factory: :user, foreign_key: :user_id)` reuses a passed instance (`user:`), respects an explicit foreign key (`user_id:`), or creates the record in `create`. `build` and `attributes_for` create nothing: without `user:` or `user_id:` the key stays unset.
- **Transients & hooks:** `f.transient(:with_comments, 0)`, `f.after_build { |record, tr| ... }`, `f.after_create { |record, tr| ... }`, plus optional `build_with:` and `save_with:` hooks (defaults call `klass.new(**attrs)` and `record.save`, working with both plain Ruby classes and `Spinoff::Model`). `save_with:` returns the saved record, or nil to keep the one it got.
- **Clear errors:** unknown factories, traits, and sequences raise `SpinMill::UnknownFactoryError`, `SpinMill::UnknownTraitError`, and `SpinMill::UnknownSequenceError`. So do a misspelled or circular attribute in a block, and a `save` that returns false. All are `SpinMill::Error`.

## Scope

In 0.1.0: `define`, `sequence`, `next`, `rewind_sequences!`, `attributes_for`, `build`, `create`, `build_list`, `create_list`, `trait`, `parent:`, `belongs_to`, `transient`, `after_build`, `after_create`, `build_with:`, `save_with:`, and `reset!`.

Left out: `method_missing` attribute DSL, implicit ActiveRecord reflection, automatic `spec/factories` autoloading, and `build_stubbed`.

## Verify

```sh
bundle install
./bin/verify --index
./bin/lint
./bin/strict
```

## License

MIT — see [LICENSE](LICENSE).
