"""Runs headless Godot training runners and talks to them (docs/specs/trained-cpu.md).

Every runner hosts K matches; each match has two players, so one step of the environment is
W * K * 2 "agents". Agent index = (worker * K + match) * 2 + player.
"""
import os
import signal
import socket
import struct
import subprocess

import numpy as np

import config

OBS = config.OBS_SIZE
INFO = config.INFO_SIZE
ROW = OBS + INFO


def encode_ints(values) -> bytes:
    arr = np.asarray(values, dtype="<i4")
    return struct.pack("<i", arr.size) + arr.tobytes()


def decode_floats(payload: bytes) -> np.ndarray:
    return np.frombuffer(payload, dtype="<f4")


def _recv_exact(conn: socket.socket, size: int) -> bytes:
    buf = bytearray()
    while len(buf) < size:
        chunk = conn.recv(size - len(buf))
        if not chunk:
            raise ConnectionError("runner closed the connection")
        buf += chunk
    return bytes(buf)


class GodotVecEnv:
    def __init__(self, workers: int = config.WORKERS, matches: int = config.MATCHES_PER_WORKER,
                 port: int = config.BASE_PORT, seed: int = 0, character: str = "casper",
                 log_dir: str | None = None):
        self.workers = workers
        self.matches = matches
        self.n = workers * matches * 2
        self.port = port
        self.seed = seed
        self.character = character
        self.log_dir = log_dir
        self.procs: list[subprocess.Popen] = []
        self.conns: list[socket.socket] = []

    def start(self) -> tuple[np.ndarray, np.ndarray]:
        server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        server.bind(("127.0.0.1", self.port))
        server.listen(self.workers)
        server.settimeout(120)
        for w in range(self.workers):
            out = subprocess.DEVNULL
            if self.log_dir:
                out = open(os.path.join(self.log_dir, f"runner_{w}.log"), "w")
            cmd = [config.GODOT, "--headless", "--fixed-fps", "60", "--path", str(config.GAME_DIR),
                   "res://ai/training_runner.tscn", "--", f"--port={self.port}",
                   f"--matches={self.matches}", f"--seed={self.seed * 1000 + w}",
                   f"--char={self.character}"]
            if self.log_dir:
                cmd.append(f"--stats={os.path.join(self.log_dir, f'stats_{w}.jsonl')}")
            # Own process group: Ctrl+C in the terminal reaches only the trainer, which then
            # stops the runners itself.
            self.procs.append(subprocess.Popen(cmd, stdout=out, stderr=subprocess.STDOUT,
                                               start_new_session=True))
        for _ in range(self.workers):
            conn, _addr = server.accept()
            conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            self.conns.append(conn)
        server.close()
        return self.receive()

    def receive(self) -> tuple[np.ndarray, np.ndarray]:
        rows = []
        for conn in self.conns:
            (n,) = struct.unpack("<i", _recv_exact(conn, 4))
            rows.append(decode_floats(_recv_exact(conn, n * 4)).reshape(-1, ROW))
        data = np.concatenate(rows)
        return data[:, :OBS].copy(), data[:, OBS:].copy()

    def send(self, actions: np.ndarray, next_characters: np.ndarray) -> None:
        per = self.matches * 2
        for w, conn in enumerate(self.conns):
            a = actions[w * per:(w + 1) * per]
            c = next_characters[w * per:(w + 1) * per]
            conn.sendall(encode_ints(np.concatenate([a, c])))

    def step(self, actions, next_characters) -> tuple[np.ndarray, np.ndarray]:
        self.send(np.asarray(actions), np.asarray(next_characters))
        return self.receive()

    def close(self) -> None:
        for conn in self.conns:
            try:
                conn.close()
            except OSError:
                pass
        for proc in self.procs:
            try:
                os.killpg(proc.pid, signal.SIGTERM)
            except (ProcessLookupError, PermissionError):
                pass
        for proc in self.procs:
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
        self.conns.clear()
        self.procs.clear()
