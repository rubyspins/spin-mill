# frozen_string_literal: true
# strict: true

module SpinMill
  # Deterministic incrementing sequence with optional formatting block.
  class Sequence
    attr_reader :name

    def initialize(name, start = 1, &block)
      raise ArgumentError, "start must be an Integer" unless start.is_a?(Integer)

      @name = name.to_sym # strict: allow accepts Symbol or String
      @start = start
      @current = start
      @block = block
    end

    def next
      value = @current
      @current += 1
      @block ? @block.call(value) : value # strict: allow user sequence formatter block
    end

    def rewind!
      @current = @start
      nil
    end
  end
end
