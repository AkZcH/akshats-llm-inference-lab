# Inference fundamentals

Every claim here is backed by output captured on this machine.

## 1. Tokenization

The model never sees text, only integer token IDs. The tokenizer maps text to IDs using a fixed vocabulary stored in the GGUF file.

Tool: `llama-tokenize -m <model> --prompt "<text>"`.

### Observed: plain prompt

Prompt `Explain what a CPU cache is in two sentences.` is 11 tokens:

`Ex`(840) `plain`(20772) ` what`(1128) ` a`(264) ` CPU`(13940) ` cache`(6500) ` is`(374) ` in`(304) ` two`(1378) ` sentences`(22870) `.`(13)

- A word can split into pieces (`Explain` became `Ex` + `plain`).
- A leading space belongs to the next token (` what`, not `what`).

### Observed: why runs report 19 prompt tokens, not 11

`llama-cli` wraps the prompt in Qwen3's chat template before the model sees it:

- Before the text: `<|im_start|>`(151644) `user`(872) newline(198) = 3 tokens
- The text itself = 11 tokens
- After the text: `<|im_end|>`(151645) newline `<|im_start|>` `assistant`(77091) newline = 5 tokens
- Total: 3 + 11 + 5 = 19, which matches the prompt token count in our run logs.

So prompt throughput figures count template tokens too.

### Tool notes

- This llama.cpp build does not accept `--parse-special`. Special-token parsing is on by default (`--no-parse-special` turns it off).
- Newline tokens print as a literal line break inside quotes, so `wc -l` on the output overcounts tokens (22 lines for 19 tokens).

## 2. Prefill vs decode

- **Prefill:** the model processes all prompt tokens in one batch and fills the KV cache.
- **Decode:** the model generates one token at a time, each depending on the previous one.

Measured with `llama-bench -t 4 -p 19,128 -n 32 -r 3` (llama.cpp 76559a2, Qwen3-1.7B Q4_K_M, 1.19 GiB). Raw output: `benchmarks/prefill-decode-t4.md`.

| Test | Tokens/s (mean ± std) |
|---|---|
| pp19 (prefill, 19 tokens) | 33.66 ± 5.95 |
| pp128 (prefill, 128 tokens) | 44.33 ± 3.59 |
| tg32 (decode, 32 tokens) | 9.91 ± 1.63 |

Observations:
- Prefill throughput rises with batch size (19 to 128 tokens: 33.7 to 44.3 t/s).
- Decode is about 4x slower per token than prefill at 128 tokens.
- Rough estimate, assuming one full weight read per decoded token: 9.91 t/s x 1.19 GiB is about 11.8 GiB/s of memory traffic. This suggests decode is memory-bandwidth bound. Not yet verified directly.
- Run-to-run deviation is large, so treat values as approximate.

Open issue: `llama-cli` baseline (prompt 22.8 t/s, generation 6.1 t/s) differs from `llama-bench` here. Cause not established. Do not compare numbers across the two tools.

## 3. KV cache

During attention, every token needs the key (K) and value (V) vectors of all earlier tokens. Prefill computes them and stores them. Decode reuses them instead of recomputing the whole history for each new token. That stored data is the KV cache.

### Observed (from `logs/baseline-run-01.log`, context 2048)

- 28 layers, 16 attention heads, 8 KV heads (grouped-query attention)
- `n_embd_head_k = n_embd_head_v = 128`, `n_embd_k_gqa = n_embd_v_gqa = 1024` (8 KV heads x 128)
- Logged KV buffer: 224.00 MiB

### Formula check

`layers x 2 (K and V) x n_embd_k_gqa x context x bytes per value`
= 28 x 2 x 1024 x 2048 x 2 = 234,881,024 bytes = 224 MiB.

This matches the log exactly. The cache element type is confirmed as f16: the log prints `K (f16)` and `V (f16)` at every context size from 512 to 8192 (Milestone 6), and the size is linear at 112 KiB per token (56, 112, 224, 448 and 896 MiB). Details: `docs/experiments/context-kv.md`.

### Why it matters

- Size grows linearly with context length (prediction from the formula, to be tested in the context-length experiment).
- Grouped-query attention helps: with 8 KV heads instead of 16, the cache is half the size it would otherwise be.
- On a 4 GB WSL limit, the cache competes with the 1.05 GiB of weights.

## 4. Quantization

Quantization stores the model's weights with fewer bits each, shrinking the file and the data read per token. The cost is lower precision. We did not measure output quality, only size, speed and memory.

Measured on Qwen3-1.7B (about 2.03 B parameters), 4 threads (details: `docs/experiments/quantization.md`):

| Format | File | Bits per parameter (approx) | pp128 (t/s) | tg64 (t/s) | Peak RSS |
|---|---|---|---|---|---|
| Q4_K_M | 1.19 GiB | 5.05 | about 56.4 | about 11.4 | 1.82 to 1.92 GiB |
| Q8_0 | 2.01 GiB | 8.53 | about 22.7 | about 9.2 | about 2.12 GiB |

- The file is 1.69x bigger, but decode is only about 20% slower and peak RAM only 0.2 to 0.3 GiB higher.
- Prefill is 2.5x slower with Q8_0. Cause not established.
- The file holds weights plus metadata, so bits per parameter is approximate.

## Glossary

| Term | Meaning | Evidence |
|---|---|---|
| Token | Integer ID for a piece of text from the model's vocabulary | Section 1 |
| Tokenizer | Maps text to token IDs and back | Section 1 |
| Special token | Reserved token that is not ordinary text, such as `<|im_start|>` | Section 1 |
| Chat template | Model-specific wrapper of special tokens around user text | Section 1 |
| Prefill | Processing all prompt tokens in one batch before generation starts | Section 2, pp19/pp128 |
| Decode | Generating output one token at a time | Section 2, tg32 |
| Throughput | Tokens processed or generated per second (t/s) | Section 2 |
| TTFT | Time to first token, roughly prefill time plus the first decode step | docs/serving.md: measured through the API, mean 0.74 s for a 19-token prompt |
| KV cache | Stored key and value vectors of all previous tokens, reused during decode | Section 3, 224 MiB at 2048 context |
| Context window | Maximum number of tokens the model attends over in one run, set with `-c` | Section 3 (we use 2048, trained on 40960) |
| GQA | Grouped-query attention: fewer KV heads than attention heads, shrinking the KV cache | Section 3 (16 heads, 8 KV heads) |
| Quantization | Storing weights with fewer bits to shrink the model and the data read per token | Section 4, Q4_K_M 1.19 GiB against Q8_0 2.01 GiB |
| Bits per parameter | File size in bits divided by the parameter count, approximate | Section 4, 5.05 and 8.53 |
