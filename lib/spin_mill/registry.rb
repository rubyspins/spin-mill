# frozen_string_literal: true
# strict: true

require_relative "builder"
require_relative "definition"
require_relative "errors"
require_relative "sequence"

module SpinMill
  # Explicit registry of factories and sequences (no const_get, no autoloading).
  class Registry
    OPTIONS = %i[class parent build_with save_with].freeze

    def initialize
      @factories = {}
      @sequences = {}
      @builder = Builder.new(self)
    end

    def define(name, **options, &)
      raise ArgumentError, "define requires a block" unless block_given?

      unknown = options.keys - OPTIONS
      raise ArgumentError, "unknown options #{unknown.join(", ")}: use class, parent, build_with and save_with" unless unknown.empty?

      key = normalize_key(name)
      parent_name = options[:parent] ? normalize_key(options[:parent]) : nil
      parent = parent_name ? fetch_factory(parent_name) : nil
      definition = build_definition(key, parent_name, parent, options)
      yield definition
      @factories[key] = definition
    end

    def sequence(name, start = 1, &)
      key = normalize_key(name)
      @sequences[key] = Sequence.new(key, start, &)
    end

    def next(name)
      key = normalize_key(name)
      seq = @sequences[key]
      raise UnknownSequenceError, "unknown sequence #{key.inspect}" if seq.nil? # strict: allow Hash#[] returns Sequence or nil

      seq.next
    end

    def rewind_sequences!
      @sequences.each_value(&:rewind!)
      @factories.each_value(&:rewind_sequences!)
      nil
    end

    def attributes_for(name, *traits, **overrides) = @builder.attributes_for(name, traits, overrides)
    def build(name, *traits, **overrides) = @builder.build(name, traits, overrides)
    def create(name, *traits, **overrides) = @builder.create(name, traits, overrides)

    def build_list(name, count, *traits, **overrides)
      validate_count(count)
      Array.new(count) { @builder.build(name, traits, overrides) }
    end

    def create_list(name, count, *traits, **overrides)
      validate_count(count)
      Array.new(count) { @builder.create(name, traits, overrides) }
    end

    def factory_chain(name)
      chain = []
      seen = {}
      current_key = normalize_key(name)
      while current_key
        raise ArgumentError, "cyclic factory parent #{current_key.inspect}" if seen[current_key] # strict: allow Symbol#inspect on error path

        factory = fetch_factory(current_key)
        seen[current_key] = true
        chain.unshift(factory)
        current_key = factory.parent_name
      end
      chain
    end

    def reset!
      @factories.clear
      @sequences.clear
      nil
    end

    private

    def build_definition(key, parent_name, parent, options)
      model_class = options[:class] || parent&.model_class
      raise ArgumentError, "define requires class: (or parent:)" if model_class.nil? # strict: allow model_class may be any Class or nil

      build_with = options.key?(:build_with) ? options[:build_with] : parent&.build_with
      save_with = options.key?(:save_with) ? options[:save_with] : parent&.save_with
      FactoryDefinition.new(name: key, model_class:, parent_name:, build_with:, save_with:)
    end

    def fetch_factory(key)
      factory = @factories[key]
      raise UnknownFactoryError, "unknown factory #{key.inspect}" if factory.nil?

      factory
    end

    def validate_count(count)
      raise ArgumentError, "count must be a non-negative Integer" unless count.is_a?(Integer) && count >= 0
    end

    def normalize_key(value)
      text = value.to_s.strip # strict: allow accepts Symbol or String
      raise ArgumentError, "name must not be empty" if text.empty?

      text.to_sym
    end
  end
end
