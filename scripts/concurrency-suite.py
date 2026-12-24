#!/usr/bin/env python3
"""Usage: scripts/concurrency-suite.py <slots> [requests_per_client]
Starts llama-server with <slots> slots, warms it up, runs scripts/load.py at 1, 2 and 4
clients, records peak RSS, writes CSVs to benchmarks/results/, stops the server."""
import csv, os, re, subprocess, sys, time, urllib.request

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
slots = int(sys.argv[1])
per = int(sys.argv[2]) if len(sys.argv) > 2 else 3
base = f"benchmarks/results/{time.strftime('%Y%m%d-%H%M%S')}-conc-np{slots}"

def healthy():
    try:
        with urllib.request.urlopen("http://127.0.0.1:8080/health", timeout=2) as r:
            return r.status == 200
    except Exception:
        return False

def peak_rss_kb(pid):
    for line in open(f"/proc/{pid}/status"):
        if line.startswith("VmHWM:"):
            return int(line.split()[1])

def g(m, i):
    return m.group(i) if m else ""

assert not healthy(), "a server is already running on port 8080"
srv = subprocess.Popen(["scripts/serve.sh", "4", str(slots), "2048"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
summary, requests = [], []
try:
    for _ in range(120):
        if healthy():
            break
        if srv.poll() is not None:
            sys.exit("server exited early")
        time.sleep(1)
    else:
        sys.exit("server not healthy after 120 s")

    subprocess.run(["scripts/load.py", str(slots), "1"], capture_output=True)  # warm-up, discarded

    for clients in (1, 2, 4):
        p = subprocess.run(["scripts/load.py", str(clients), str(per)], capture_output=True, text=True)
        for ln in p.stdout.strip().splitlines()[1:]:
            requests.append([slots, clients] + ln.split(","))
        e = p.stderr
        ok = re.search(r"requests ok: (\d+)/(\d+)\s+wall: ([\d.]+)s", e)
        tk = re.search(r"tokens: (\d+)\s+aggregate: ([\d.]+) t/s", e)
        la = re.search(r"latency mean/max: ([\d.]+)s / ([\d.]+)s", e)
        tt = re.search(r"ttft mean/max: ([\d.]+)s / ([\d.]+)s", e)
        rss = peak_rss_kb(srv.pid)
        row = [slots, clients, per, g(ok, 1), g(ok, 2), g(ok, 3), g(tk, 1), g(tk, 2),
               g(la, 1), g(la, 2), g(tt, 1), g(tt, 2), rss]
        summary.append(row)
        print(f"np={slots} clients={clients}: ok {row[3]}/{row[4]}, wall {row[5]}s, "
              f"aggregate {row[7]} t/s, latency {row[8]}/{row[9]}s, ttft {row[10]}/{row[11]}s, "
              f"peak RSS {rss / 1024:.0f} MiB")
finally:
    srv.terminate()
    try:
        srv.wait(timeout=30)
    except subprocess.TimeoutExpired:
        srv.kill()

with open(base + ".csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["slots", "clients", "reqs_per_client", "ok", "total", "wall_s", "tokens",
                "aggregate_tps", "lat_mean_s", "lat_max_s", "ttft_mean_s", "ttft_max_s", "peak_rss_kb"])
    w.writerows(summary)
with open(base + "-requests.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["slots", "clients", "client", "req", "ttft_s", "total_s", "chunks", "status"])
    w.writerows(requests)
print(base + ".csv")
