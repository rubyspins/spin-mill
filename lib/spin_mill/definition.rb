# frozen_string_literal: true
# strict: true

require_relative "errors"
require_relative "sequence"

module SpinMill
  UNSET = Object.new

  # A default's own copy for each record, so that changing one record leaves the next alone.
  def self.fresh(value)
    return value unless value.is_a?(String) || value.is_a?(Array) || value.is_a?(Hash)

    value.dup # strict: allow one of three classes that all have dup
  end

  # One attribute declaration inside a factory or trait.
  class AttributeEntry
    attr_reader :name, :value, :block, :sequence

    def initialize(name:, value: nil, block: nil, sequence: nil)
      @name = name
      @value = value
      @block = block
      @sequence = sequence
    end

    def evaluate(attrs, transients)
      return @sequence.next if @sequence
      return evaluate_block(attrs, transients) if @block

      SpinMill.fresh(@value)
    end

    private

    def evaluate_block(attrs, transients)
      case @block.arity # strict: allow Proc#arity on lazy attribute block
      when 0 then @block.call # strict: allow 0-arg lazy attribute block
      when 1 then @block.call(attrs) # strict: allow 1-arg lazy attribute block
      else @block.call(attrs, transients) # strict: allow 2-arg lazy attribute block
      end
    end
  end

  # Explicit belongs_to association declaration.
  class AssociationEntry
    attr_reader :name, :factory, :foreign_key

    def initialize(name:, factory:, foreign_key:)
      @name = name
      @factory = factory
      @foreign_key = foreign_key
    end
  end

  # Explicit transient option declaration.
  class TransientEntry
    attr_reader :name, :default, :block

    def initialize(name:, default: nil, block: nil)
      @name = name
      @default = default
      @block = block
    end

    def evaluate
      @block ? @block.call : SpinMill.fresh(@default) # strict: allow lazy transient default block
    end
  end

  # Shared explicit builder DSL for factories and traits (zero method_missing).
  module DefinitionDsl
    attr_reader :attributes, :associations, :transients, :after_build_hooks, :after_create_hooks

    def attr(name, value = UNSET, &block)
      key = normalize_key(name)
      if block_given?
        @attributes << AttributeEntry.new(name: key, block:)
      elsif !value.equal?(UNSET)
        @attributes << AttributeEntry.new(name: key, value:)
      else
        raise ArgumentError, "attr #{key.inspect} requires a value or block"
      end
      self
    end

    def sequence(name, start = 1, &)
      key = normalize_key(name)
      seq = Sequence.new(key, start, &)
      @sequences << seq
      @attributes << AttributeEntry.new(name: key, sequence: seq)
      self
    end

    def belongs_to(name, factory:, foreign_key:)
      @associations << AssociationEntry.new(
        name: normalize_key(name),
        factory: normalize_key(factory),
        foreign_key: normalize_key(foreign_key)
      )
      self
    end

    def transient(name, default = nil, &block)
      @transients << TransientEntry.new(name: normalize_key(name), default:, block:)
      self
    end

    def after_build(&block)
      raise ArgumentError, "after_build requires a block" unless block_given?

      @after_build_hooks << block
      self
    end

    def after_create(&block)
      raise ArgumentError, "after_create requires a block" unless block_given?

      @after_create_hooks << block
      self
    end

    def rewind_sequences!
      @sequences.each(&:rewind!)
      nil
    end

    private

    def init_dsl
      @attributes = []
      @associations = []
      @transients = []
      @after_build_hooks = []
      @after_create_hooks = []
      @sequences = []
      nil
    end

    def normalize_key(value)
      text = value.to_s.strip # strict: allow accepts Symbol or String
      raise ArgumentError, "name must not be empty" if text.empty?

      text.to_sym
    end
  end

  # Reusable trait attached to a FactoryDefinition.
  class TraitDefinition
    include DefinitionDsl

    attr_reader :name

    def initialize(name)
      @name = name
      init_dsl
    end
  end

  # Explicit factory definition for a class, with optional parent, traits, and hooks.
  class FactoryDefinition
    include DefinitionDsl

    attr_reader :name, :model_class, :parent_name, :build_with, :save_with

    def initialize(name:, model_class:, parent_name: nil, build_with: nil, save_with: nil)
      @name = name
      @model_class = model_class
      @parent_name = parent_name
      @build_with = build_with
      @save_with = save_with
      @traits = {}
      init_dsl
    end

    def trait(name, &)
      raise ArgumentError, "trait requires a block" unless block_given?

      key = normalize_key(name)
      definition = TraitDefinition.new(key)
      yield definition
      @traits[key] = definition
      self
    end

    def find_trait(name) = @traits[name]

    def rewind_sequences!
      super
      @traits.each_value(&:rewind_sequences!)
      nil
    end
  end
end
