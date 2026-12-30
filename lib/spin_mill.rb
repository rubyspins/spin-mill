# frozen_string_literal: true
# strict: true

require_relative "spin_mill/version"
require_relative "spin_mill/errors"
require_relative "spin_mill/sequence"
require_relative "spin_mill/definition"
require_relative "spin_mill/plan"
require_relative "spin_mill/builder"
require_relative "spin_mill/registry"

# Build test records with explicit factories, sequences, traits, and associations.
module SpinMill
  REGISTRY = Registry.new

  def self.registry = REGISTRY
  def self.define(name, **options, &) = REGISTRY.define(name, **options, &)
  def self.sequence(name, start = 1, &) = REGISTRY.sequence(name, start, &)
  def self.next(name) = REGISTRY.next(name)
  def self.rewind_sequences! = REGISTRY.rewind_sequences!
  def self.attributes_for(name, *traits, **overrides) = REGISTRY.attributes_for(name, *traits, **overrides)
  def self.build(name, *traits, **overrides) = REGISTRY.build(name, *traits, **overrides)
  def self.create(name, *traits, **overrides) = REGISTRY.create(name, *traits, **overrides)
  def self.build_list(name, count, *traits, **overrides) = REGISTRY.build_list(name, count, *traits, **overrides)
  def self.create_list(name, count, *traits, **overrides) = REGISTRY.create_list(name, count, *traits, **overrides)
  def self.reset! = REGISTRY.reset!
end
