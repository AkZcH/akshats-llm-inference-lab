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

## Glossary

| Term | Meaning | Evidence |
|---|---|---|
| Token | Integer ID for a piece of text from the model's vocabulary | Section 1 |
| Tokenizer | Maps text to token IDs and back | Section 1 |
| Special token | Reserved token that is not ordinary text, such as `<|im_start|>` | Section 1 |
| Chat template | Model-specific wrapper of special tokens around user text | Section 1 |
