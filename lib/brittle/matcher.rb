# frozen_string_literal: true

module Brittle
  class Matcher
    attr_reader :at, :count, :every, :probability, :seed

    def initialize(at: nil, every: nil, probability: nil, seed: nil)
      selectors = [at, every, probability].compact
      raise ArgumentError, "choose only one of at, every, or probability" if selectors.length > 1

      @at = Array(at || (selectors.empty? ? 1 : nil))
      raise ArgumentError, "at must not be empty" if at && @at.empty?
      validate_positive_integers!(@at, "at") unless @at.empty?
      validate_positive_integers!([every], "every") if every
      unless probability.nil? || probability.is_a?(Numeric) && probability.between?(0, 1)
        raise ArgumentError, "probability must be between 0 and 1"
      end
      raise ArgumentError, "seed is required with probability" if probability && seed.nil?

      @every = every
      @probability = probability
      @seed = seed
      @random = Random.new(seed) if probability
      @count = 0
    end

    def match?
      @count += 1
      return @at.include?(@count) unless @at.empty?
      return (@count % @every).zero? if @every

      @random.rand < @probability
    end

    private

    def validate_positive_integers!(values, name)
      return if values.all? { |value| value.is_a?(Integer) && value.positive? }

      raise ArgumentError, "#{name} must contain positive integers"
    end
  end
end
