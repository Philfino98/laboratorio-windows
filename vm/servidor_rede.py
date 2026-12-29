import socket
import sys
import threading

IP = sys.argv[1] if len(sys.argv) > 1 else '0.0.0.0'
BLOCO = bytes(1 << 20)


def ler(s, n):
    b = b''
    while len(b) < n:
        d = s.recv(n - len(b))
        if not d:
            raise ConnectionError
        b += d
    return b


def atender(s):
    try:
        m = ler(s, 1)
        if m == b'E':
            s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            while True:
                s.sendall(ler(s, 32))
        elif m == b'W':
            while True:
                s.sendall(ler(s, 32))
        elif m == b'R':
            while True:
                ler(s, 1)
                s.send(BLOCO[:16])
                s.send(BLOCO[:16])
        elif m == b'D':
            while True:
                s.sendall(BLOCO)
        elif m == b'U':
            while s.recv(1 << 20):
                pass
    except OSError:
        pass
    finally:
        s.close()


def udp():
    u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    u.bind((IP, 7702))
    while True:
        d, o = u.recvfrom(2048)
        u.sendto(d, o)


threading.Thread(target=udp, daemon=True).start()
t = socket.socket()
t.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
t.bind((IP, 7701))
t.listen(16)
while True:
    c, _ = t.accept()
    threading.Thread(target=atender, args=(c,), daemon=True).start()
