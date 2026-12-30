import socket

s = socket.create_connection(('192.168.56.1', 7001), timeout=10)
s.sendall(b't3 12.2.1\nAS:255\nHL:19\nMS:10000000\n\n')
try:
    data = s.recv(4096)
    print('RECV:', repr(data))
except socket.timeout:
    print('TIMEOUT: server sent nothing in 10s')
s.close()
