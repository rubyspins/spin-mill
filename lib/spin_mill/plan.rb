# frozen_string_literal: true
# strict: true

require_relative "definition"
require_relative "errors"

module SpinMill
  # What a factory chain and its traits come to: for each name, the last declaration.
  class Plan
    attr_reader :layers, :attributes, :associations, :transients

    def initialize(layers)
      @layers = layers
      @attributes = {}
      @associations = {}
      @transients = {}
      layers.each { |layer| add(layer) }
    end

    private

    def add(layer)
      layer.attributes.each { |entry| @attributes[entry.name.to_sym] = entry } # strict: allow layer is a factory or a trait
      layer.associations.each { |entry| @associations[entry.name.to_sym] = entry } # strict: allow layer is a factory or a trait
      layer.transients.each { |entry| @transients[entry.name.to_sym] = entry } # strict: allow layer is a factory or a trait
      nil
    end
  end

  # The values of one record, as an attribute block sees them. Each is worked out once, when it
  # is first read, so the order of declaration does not matter.
  class Values
    # `given` holds what the caller passed; `blank` names foreign keys that may be unset.
    def initialize(entries, given, blank, transients)
      @entries = entries
      @done = given
      @blank = blank
      @transients = transients
      @running = {}
    end

    def [](name)
      key = name.to_sym # strict: allow accepts Symbol or String
      return @done[key] if @done.key?(key)

      return missing(key) unless @entries.key?(key)
      raise CircularAttributeError, "attribute #{key.inspect} depends on itself" if @running.key?(key) # strict: allow formatting error message

      @running[key] = true
      @done[key] = @entries.fetch(key).evaluate(self, @transients)
    end

    def key?(name)
      key = name.to_sym # strict: allow accepts Symbol or String
      @done.key?(key) || @entries.key?(key)
    end

    # Every value: those declared first, in order, then what else was passed.
    def to_h
      out = {}
      @entries.each_key { |key| out[key.to_sym] = self[key] }
      @done.each { |key, value| out[key.to_sym] = value }
      out
    end

    private

    def missing(key)
      return nil if @blank.include?(key)

      raise UnknownAttributeError, "unknown attribute #{key.inspect}" # strict: allow formatting error message
    end
  end
end
