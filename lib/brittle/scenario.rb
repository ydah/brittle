# frozen_string_literal: true

module Brittle
  class Scenario
    attr_reader :injections

    def initialize(&block)
      @injections = []
      instance_eval(&block) if block
    end

    def inject(syscall, **options)
      @injections << Injection.new(syscall, **options)
      self
    end

    def notify_syscalls
      (@injections.map(&:syscall) << MARKER_SYSCALL).uniq
    end

    def match(request, path: nil)
      @injections.filter_map { |injection| injection if injection.candidate?(request, path:) && injection.matcher.match? }.first
    end

    def to_h
      @injections.length == 1 ? @injections.first.to_h : {injections: @injections.map(&:to_h)}
    end
  end
end
