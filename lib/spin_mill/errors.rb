# frozen_string_literal: true
# strict: true

module SpinMill
  class Error < StandardError; end
  class UnknownFactoryError < Error; end
  class UnknownTraitError < Error; end
  class UnknownSequenceError < Error; end
end
