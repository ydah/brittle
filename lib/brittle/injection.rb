# frozen_string_literal: true

module Brittle
  class Injection
    attr_reader :syscall, :errno, :return_value, :matcher, :port

    def initialize(syscall, errno: nil, return_value: nil, at: nil, every: nil, probability: nil, seed: nil,
      when_fd_path: nil, when_path: nil, port: nil)
      raise ArgumentError, "choose exactly one of errno or return_value" if errno.nil? == return_value.nil?
      unless errno.nil? || errno.is_a?(Integer) || errno.is_a?(Class) && errno < SystemCallError
        raise ArgumentError, "errno must be an Errno class or integer"
      end
      raise ArgumentError, "return_value must be an integer" unless return_value.nil? || return_value.is_a?(Integer)
      raise ArgumentError, "port must be between 1 and 65535" unless port.nil? || port.is_a?(Integer) && port.between?(1, 65_535)

      @syscall = syscall.to_sym
      @errno = errno
      @return_value = return_value
      @matcher = Matcher.new(at:, every:, probability:, seed:)
      @when_fd_path = pattern(when_fd_path)
      @when_path = pattern(when_path)
      @port = port
    end

    def candidate?(request, path: nil)
      return false unless request.syscall == @syscall
      path ||= request.read_string(request.args[1]) if @when_path && %i[openat newfstatat].include?(request.syscall)
      return false if @when_path && !@when_path.match?(path.to_s)
      return false if @when_fd_path && !@when_fd_path.match?(fd_path(request))
      return false if @port && request.read_sockaddr(request.args[1], request.args[2]).ip_port != @port

      true
    rescue StandardError
      false
    end

    def inject!(request)
      @errno ? request.error!(@errno) : request.allow!(@return_value)
    end

    def returned
      @errno ? errno_name : @return_value
    end

    def to_h
      {
        syscall: @syscall,
        errno: errno_name,
        return_value: @return_value,
        at: matcher.at.empty? ? nil : (matcher.at.length == 1 ? matcher.at.first : matcher.at),
        every: matcher.every,
        probability: matcher.probability,
        seed: matcher.seed,
        scope: {fd_path: pattern_source(@when_fd_path), path: pattern_source(@when_path), port: @port}.compact,
        realism: realism
      }.compact
    end

    private

    def fd_path(request)
      File.readlink("/proc/#{request.tid}/fd/#{request.args[0]}")
    end

    def pattern(value)
      value && (value.is_a?(Regexp) ? value : Regexp.new(value.to_s))
    end

    def pattern_source(value) = value&.source

    def errno_name
      @errno.is_a?(Class) ? @errno.name.delete_prefix("Errno::") : @errno
    end

    def realism
      return {realistic: false, note: "EINTR is injected without delivering a signal"} if errno_name == "EINTR"
      if @return_value
        return {realistic: false, note: "the emulated return value does not perform the partial syscall side effect"}
      end

      {realistic: true}
    end
  end
end
