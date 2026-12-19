# Setup

Everything here was executed and verified on the machine below.

## Environment

| Item | Value |
|---|---|
| Laptop | Lenovo ThinkBook Yoga 14S |
| CPU | Intel Core i7-1255U, 12 threads visible in WSL2 |
| SIMD | avx, avx2, avx_vnni, f16c, fma (no avx512) |
| GPU | Intel Iris Xe (not used, CPU backend only) |
| OS | Ubuntu 24.04.4 LTS on WSL2, kernel 6.18.58.1-microsoft-standard-WSL2 |
| WSL memory limit | 4 GB (`memory=4GB` in Windows `.wslconfig`), about 3.8 GiB visible to Linux |
| Swap | 1 GiB |
| Toolchain | gcc/g++ 13.3.0, cmake 3.28.3, make 4.3, git 2.43.0, Python 3.12.3 |

No packages beyond the Ubuntu defaults were installed.

## Build llama.cpp

Pinned commit: `76559a2ae2a098a09386e04b0a36d6bce6d0f2d7`

```bash
git clone --depth 1 https://github.com/ggml-org/llama.cpp.git
cmake -S llama.cpp -B llama.cpp/build -DCMAKE_BUILD_TYPE=Release -DLLAMA_OPENSSL=OFF
cmake --build llama.cpp/build --config Release -j 4 --target llama-cli llama-bench
```

- `-j 4` limits parallel compile jobs to fit the 4 GB WSL memory limit.
- `LLAMA_OPENSSL=OFF` because models are downloaded manually.
- The clone is shallow and takes the latest commit, so to reproduce exactly, check out the pinned commit.

## Model

Qwen3-1.7B, Q4_K_M, from `ggml-org/Qwen3-1.7B-GGUF`. File size 1282439264 bytes. Verified: starts with `GGUF` magic bytes.

```bash
curl -L -C - -o models/Qwen3-1.7B-Q4_K_M.gguf \
  https://huggingface.co/ggml-org/Qwen3-1.7B-GGUF/resolve/main/Qwen3-1.7B-Q4_K_M.gguf
```

## Running and capturing logs

```bash
llama.cpp/build/bin/llama-cli -m models/Qwen3-1.7B-Q4_K_M.gguf -c 2048 -t 4 -n 64 -st \
  -v --log-file logs/run.log --log-timestamps -p "<prompt>"
```

- `-st` runs one turn and exits (`-no-cnv` is not accepted by this version).
- This `llama-cli` writes its chat UI directly to the terminal, so shell redirection captures nothing.
- Without `-v`, `--log-file` stays empty. With `-v` the log holds loader details and timings.

## Model facts read from the log

- 28 layers, embedding size 2048, 16 attention heads, 8 KV heads
- Trained context 40960 tokens (we run 2048)
- Weights in RAM: about 1.05 GiB (410 MiB mapped plus 646 MiB repacked)
- KV cache at 2048 context: 224 MiB
