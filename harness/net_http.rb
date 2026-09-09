# frozen_string_literal: true

require "brittle/marker"
require "net/http"
require "socket"

server = TCPServer.new("127.0.0.1", Integer(ENV.fetch("BRITTLE_PORT", "0")))
port = server.local_address.ip_port
thread = Thread.new do
  socket = server.accept
  loop do
    line = socket.gets
    break if line.nil? || line == "\r\n"
  end
  socket.write("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK")
  socket.close
rescue IOError, Errno::EBADF
  nil
end

Brittle.arm!
result = begin
  body = Net::HTTP.get(URI("http://127.0.0.1:#{port}/"))
  raise "HTTP content mismatch" unless body == "OK"

  "OK:http"
rescue Net::OpenTimeout => error
  "EXPECTED:#{error.class}:#{error.message}"
rescue => error
  "ERR:#{error.class}:#{error.message}"
ensure
  Brittle.disarm!
end
server.close
thread.join(1)
puts result
