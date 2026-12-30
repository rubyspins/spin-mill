# frozen_string_literal: true
# strict: true

require_relative "definition"
require_relative "errors"

module SpinMill
  # Evaluated attribute and transient hashes for one factory invocation.
  class Resolved
    attr_reader :attrs, :transients

    def initialize(attrs, transients)
      @attrs = attrs
      @transients = transients
    end
  end

  # Evaluates a factory chain + traits + overrides into attributes, built objects, or created records.
  class Builder
    def initialize(registry) = (@registry = registry)

    def attributes_for(name, traits, overrides)
      chain = @registry.factory_chain(name)
      layers = collect_layers(chain, traits)
      evaluate_attributes(layers, overrides, :attributes).attrs
    end

    def build(name, traits, overrides)
      chain = @registry.factory_chain(name)
      layers = collect_layers(chain, traits)
      resolved = evaluate_attributes(layers, overrides, :build)
      record = instantiate(chain.last, resolved.attrs)
      run_hooks(layers, :after_build, record, resolved.transients)
      record
    end

    def create(name, traits, overrides)
      chain = @registry.factory_chain(name)
      layers = collect_layers(chain, traits)
      resolved = evaluate_attributes(layers, overrides, :create)
      record = instantiate(chain.last, resolved.attrs)
      run_hooks(layers, :after_build, record, resolved.transients)
      saved = persist(chain.last, record)
      run_hooks(layers, :after_create, saved, resolved.transients)
      saved
    end

    private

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

    def evaluate_attributes(layers, overrides, strategy)
      clean_overrides = normalize_overrides(overrides)
      transients = extract_transients(layers, clean_overrides)
      attrs = {}
      apply_all_attributes(layers, attrs, transients, clean_overrides)
      apply_all_associations(layers, attrs, clean_overrides, strategy)
      clean_overrides.each { |key, value| attrs[key] = value }
      Resolved.new(attrs, transients)
    end

    def apply_all_attributes(layers, attrs, transients, overrides)
      layers.each { |layer| apply_layer_attributes(layer, attrs, transients, overrides) }
      nil
    end

    def apply_all_associations(layers, attrs, overrides, strategy)
      layers.each { |layer| apply_layer_associations(layer, attrs, overrides, strategy) }
      nil
    end

    def normalize_overrides(overrides)
      out = {}
      overrides.each { |key, value| out[key.to_sym] = value } # strict: allow override keys are Symbol or String
      out
    end

    def extract_transients(layers, overrides)
      result = {}
      layers.each do |layer|
        layer.each_transient do |entry| # strict: allow layer is FactoryDefinition or TraitDefinition
          key = entry.name.to_sym # strict: allow TransientEntry#name is Symbol
          result[key] = overrides.key?(key) ? overrides.delete(key) : entry.evaluate # strict: allow TransientEntry#evaluate
        end
      end
      result
    end

    def apply_layer_attributes(layer, attrs, transients, overrides)
      layer.each_attribute do |entry| # strict: allow layer is FactoryDefinition or TraitDefinition
        key = entry.name.to_sym # strict: allow AttributeEntry#name is Symbol
        attrs[key] = overrides.key?(key) ? overrides[key] : entry.evaluate(attrs, transients) # strict: allow AttributeEntry#evaluate
      end
      nil
    end

    def apply_layer_associations(layer, attrs, overrides, strategy)
      layer.each_association do |assoc| # strict: allow layer is FactoryDefinition or TraitDefinition
        resolve_association(assoc, attrs, overrides, strategy)
      end
      nil
    end

    def resolve_association(assoc, attrs, overrides, strategy)
      if overrides.key?(assoc.name)
        supplied = overrides.delete(assoc.name)
        attrs[assoc.foreign_key] = extract_id(supplied) unless supplied.nil? # strict: allow supplied override may be any record or nil
      elsif !overrides.key?(assoc.foreign_key) && !attrs.key?(assoc.foreign_key)
        build_associated_record(assoc, attrs, strategy)
      end
      nil
    end

    def build_associated_record(assoc, attrs, strategy)
      return nil if strategy == :attributes

      record = strategy == :create ? @registry.create(assoc.factory) : @registry.build(assoc.factory)
      record_id = extract_id(record)
      attrs[assoc.foreign_key] = record_id unless record_id.nil?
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
      return custom.call(record) if custom # strict: allow custom save_with Proc

      record.save # strict: allow model persistence hook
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
