# frozen_string_literal: true
# strict: true

require_relative "definition"
require_relative "errors"
require_relative "plan"

module SpinMill
  # Evaluated attribute and transient hashes for one factory invocation.
  class Resolved
    attr_reader :attrs, :transients

    def initialize(attrs, transients)
      @attrs = attrs
      @transients = transients
    end
  end

  # Turns a factory chain, traits and overrides into attributes, built objects or created records.
  class Builder
    def initialize(registry) = (@registry = registry)

    def attributes_for(name, traits, overrides) = resolve(plan(@registry.factory_chain(name), traits), overrides, create: false).attrs

    def build(name, traits, overrides)
      chain = @registry.factory_chain(name)
      plan = plan(chain, traits)
      make(chain, plan, resolve(plan, overrides, create: false))
    end

    def create(name, traits, overrides)
      chain = @registry.factory_chain(name)
      plan = plan(chain, traits)
      resolved = resolve(plan, overrides, create: true)
      saved = persist(chain.last, make(chain, plan, resolved))
      run_hooks(plan.layers, :after_create, saved, resolved.transients)
      saved
    end

    private

    def plan(chain, traits) = Plan.new(collect_layers(chain, traits))

    def make(chain, plan, resolved)
      record = instantiate(chain.last, resolved.attrs)
      run_hooks(plan.layers, :after_build, record, resolved.transients)
      record
    end

    def collect_layers(chain, trait_names)
      layers = chain.dup
      trait_names.each do |raw_name|
        trait_key = raw_name.to_sym # strict: allow trait name is Symbol or String
        layers << find_trait_in_chain(chain, trait_key)
      end
      layers
    end

    def find_trait_in_chain(chain, trait_key)
      index = chain.length - 1
      while index >= 0
        factory = chain[index]
        found = factory&.find_trait(trait_key)
        return found if found

        index -= 1
      end
      factory_name = chain.last&.name
      raise UnknownTraitError, "unknown trait #{trait_key.inspect} for factory #{factory_name.inspect}" # strict: allow formatting error message
    end

    def resolve(plan, overrides, create:)
      given = normalize_overrides(overrides)
      transients = extract_transients(plan, given)
      blank = []
      plan.associations.each_value do |assoc|
        blank << assoc.foreign_key
        resolve_association(assoc, plan, given, create)
      end
      Resolved.new(Values.new(plan.attributes, given, blank, transients).to_h, transients)
    end

    def normalize_overrides(overrides)
      out = {}
      overrides.each { |key, value| out[key.to_sym] = value } # strict: allow override keys are Symbol or String
      out
    end

    def extract_transients(plan, given)
      result = {}
      plan.transients.each do |key, entry|
        result[key.to_sym] = given.key?(key) ? given.delete(key) : entry.evaluate
      end
      result
    end

    # Sets the foreign key from the record that was passed, or from a new one when creating.
    def resolve_association(assoc, plan, given, create)
      key = assoc.foreign_key
      if given.key?(assoc.name)
        supplied = given.delete(assoc.name)
        given[key] = supplied.nil? ? nil : extract_id(supplied) # strict: allow supplied override may be any record or nil
      elsif create && !given.key?(key) && !plan.attributes.key?(key)
        given[key] = extract_id(@registry.create(assoc.factory))
      end
      nil
    end

    def extract_id(record)
      record.id # strict: allow associated record responds to #id
    end

    def instantiate(factory, attrs)
      custom = factory.build_with
      return custom.call(attrs) if custom # strict: allow custom build_with Proc

      klass = factory.model_class
      klass.new(**attrs) # strict: allow user model class instantiation
    end

    def persist(factory, record)
      custom = factory.save_with
      return custom.call(record) || record if custom # strict: allow custom save_with Proc

      saved = record.save # strict: allow model persistence hook
      raise NotSavedError, "factory #{factory.name.inspect}: save returned false" if saved == false # strict: allow save answers anything

      record
    end

    def run_hooks(layers, kind, record, transients)
      layers.each do |layer|
        hooks = kind == :after_build ? layer.after_build_hooks : layer.after_create_hooks
        hooks.each { |hook| hook.call(record, transients) } # strict: allow user callback block
      end
      nil
    end
  end
end
