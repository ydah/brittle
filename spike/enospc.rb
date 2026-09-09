# frozen_string_literal: true

require "seccomp/notify"
require "tmpdir"

def inject(response)
  reader, writer = IO.pipe
  policy = Seccomp::Notify::Policy.new { notify :write }
  Dir.mktmpdir("brittle-spike-") do |directory|
    path = File.join(directory, "out.txt")
    supervisor = Seccomp::Notify.spawn(policy) do
      reader.close
      result = begin
        written = File.write(path, "x" * 100)
        "OK:reported=#{written}:actual=#{File.size(path)}"
      rescue => error
        "ERR:#{error.class}:#{error.message}"
      end
      writer.write(result)
      writer.close
    end
    writer.close
    count = 0
    supervisor.on(:write) do |request|
      count += 1
      count == 1 ? response.call(request) : request.continue!
    end
    supervisor.run
    reader.read
  end
ensure
  reader&.close
end

puts inject(->(request) { request.error!(Errno::ENOSPC) })
puts inject(->(request) { request.allow!(10) })
