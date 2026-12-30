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
      @lock = Mutex.new
    end

    def next
      value = @lock.synchronize { (@current += 1) - 1 }
      @block ? @block.call(value) : value # strict: allow user sequence formatter block
    end

    def rewind!
      @lock.synchronize { @current = @start }
      nil
    end
  end
end
