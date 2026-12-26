# Lessons learned

Where our assumptions met reality. Each entry: what we assumed, what happened, how we investigated, what it turned out to be. Status is Resolved, Partly resolved or Open. Everything here was observed on this machine.

## 1. The home directory was a Git repo (M1)
- **Assumed:** the lab folder was plain, so our `git init` would be the only repo.
- **Happened:** `git rev-parse --show-toplevel` printed `/home/akshat`. The home repo had the lab README staged and listed `.aws`, `.azure` (symlinks to Windows cloud credentials) and `.bash_history` as untracked, with no ignore rules for them.
- **Investigation:** `git status`, `git log` (no commits).
- **Cause:** a leftover `~/.git` with zero commits.
- **Fix:** deleted `~/.git` after confirming nothing was lost. The project got its own repo.
- **Lesson:** check which repo owns a directory before creating files. One `git add .` in that home repo would have staged credentials.
- **Status:** Resolved.

## 2. `llama-gguf` printed keys, not values (M1)
- **Assumed:** read mode would print the metadata values (layers, context length).
- **Happened:** only key names, for example `kv[12]: key = qwen3.block_count`.
- **Cause:** this tool lists keys without values.
- **Fix:** read the values from the llama.cpp loader log instead (28 layers, trained context 40960).
- **Lesson:** when a tool shows structure but not content, find the source that has the content.
- **Status:** Resolved.

## 3. `-no-cnv` was rejected (M1)
- **Assumed:** the flag for non-interactive mode existed in this build.
- **Happened:** `error: invalid argument: -no-cnv`.
- **Investigation:** `llama-cli --help | grep` for conversation flags.
- **Cause:** flag no longer exists. The replacement is `-st` (`--single-turn`).
- **Lesson:** read the help of the build in hand. Flags drift between versions. The same thing happened with `--parse-special` (entry 6).
- **Status:** Resolved.

## 4. Empty log files, and a wrong first explanation (M1)
- **Assumed:** `> logs/first-run.log 2>&1` would capture the run.
- **Happened:** the file was 0 bytes and `grep` found nothing. My first explanation (that this version hides loader details unless verbose) was wrong. Next, `--log-file` also produced 0 bytes. One retry reused the old command from shell history without `-v`, so it failed identically.
- **Investigation:** `ls -l` on the log after each attempt, `--help` for log flags, then `-v`.
- **Cause:** `llama-cli` draws its chat UI directly to the terminal, so shell redirection captures nothing. `--log-file` stays empty unless `-v` is set. With `-v` the log was 613 KB.
- **Lesson:** check output sizes before reasoning about content. A wrong explanation cost two steps. Compare the command you pasted with the command you meant to run.
- **Status:** Resolved. Recorded in `docs/setup.md`.

## 5. Qwen3 spends the token budget thinking (M1)
- **Assumed:** 64 to 100 generated tokens were enough for a two-sentence answer.
- **Happened:** every run stopped inside `[Start thinking]`. No answer text was reached.
- **Cause:** Qwen3 is a thinking model, and the budget goes to reasoning first.
- **Status:** Partly resolved. Understood, but we did not disable thinking, so our outputs are never finished answers.

## 6. 11 prompt tokens became 19 (M2)
- **Assumed:** tokenizing our prompt would give the count the runs reported.
- **Happened:** `llama-tokenize` gave 11 tokens. The runs reported 19.
- **Hypothesis:** the chat template adds 8 tokens.
- **Verification trouble:** `--parse-special` was rejected (I assumed it existed). The help showed special-token parsing is on by default. Then `wc -l` printed 22, not 19.
- **Cause of the 22:** each newline token prints as a literal line break inside quotes, so it takes two lines. With 3 newline tokens, 19 tokens print as 22 lines. Template: 3 tokens before the text, 5 after, so 11 + 8 = 19.
- **Lesson:** the hypothesis was right and the measuring tool was misleading. Read the raw output before doubting the hypothesis. Prompt throughput figures count template tokens too.
- **Status:** Resolved.

## 7. KV cache size: formula first, log second (M1 to M2)
- **Assumed:** KV cache = 28 x 2 x 8 KV heads x 128 head dim x 2048 x 2 bytes = 224 MiB. The 128 came from Qwen3's published value, not from our log.
- **Happened:** the log showed `224.00 MiB`. An earlier line showed `0.00 MiB`, which I guessed was an early probing pass. That guess was never verified.
- **Investigation (M2):** the log printed `n_embd_head_k = n_embd_head_v = 128` and `n_embd_k_gqa = 1024`.
- **Remaining gap:** the 2 bytes per value (f16) is inferred from the size match. The log does not print the cache type.
- **Status:** Resolved (M6). Head dim confirmed in M2. The log prints `K (f16)` and `V (f16)` at every context size from 512 to 8192, and the size scales exactly as the formula predicts.

## 8. `llama-cli` and `llama-bench` disagree (M2 to M3)
- **Observed:** `llama-cli` baseline gave prompt 22.8 t/s and generation 6.1 t/s. `llama-bench` gave 33.7 and 9.9 (M2), and 29.05 and 9.89 in the same shape as the baseline (M3).
- **Hypotheses:** chat template, UI and `-v` overhead, timing method, test shape, pauses between tests.
- **Tests and results:**
  - Same shape (pp19, tg64, 5 repetitions, no delay): still about 9.9 t/s decode. Test shape and pauses ruled out.
  - Early `llama-cli` runs without `-v` gave 6.0 and 6.9 t/s. The `-v` flag ruled out.
- **Untested candidates:** context setup (`llama-cli` used `-c 2048`, `llama-bench` its default), sampling and terminal streaming in `llama-cli`.
- **Update (M4):** `llama-server` with the same `-c 2048 -t 4` as `llama-cli` reported 10.16 t/s decode on one request, in line with `llama-bench` (9.4 to 11 t/s) and well above `llama-cli` (6.1 t/s). This points away from context setup. One request only. The slowdown looks specific to `llama-cli`, cause still untested.
- **Lesson:** two tools measuring "the same thing" can disagree. Never compare numbers across tools.
- **Status:** Open.

## 9. One run is not a baseline (M1)
- **Assumed:** a single run gives a usable number.
- **Happened:** the first two runs gave 12.1 and 21.1 t/s prompt speed. Generation ranged from 5.9 to 7.0 t/s.
- **Fix:** 5-run baseline. Prompt processing was stable (22.56 to 23.21 t/s). Generation ranged from 4.47 to 6.81 t/s, with run 3 an unexplained outlier. Short prompts are noisy (pp19 deviation up to 18%).
- **Lesson:** repeat, record the spread, and never quote small-prompt prefill without its deviation.
- **Status:** Partly resolved. Method fixed, outlier cause unknown.

## 10. Process memory was higher than the model file suggested (M3)
- **Assumed:** about 1.0 to 1.5 GB peak, from a 1.19 GiB model.
- **Happened:** peak RSS 1.92 GiB (short run) and 2.01 GiB (full suite). Average CPU was 304% and 319% of 400%.
- **Hypothesis:** the memory-mapped model plus the repacked weight copy (410 MiB mapped plus 646 MiB repacked in the log), and larger buffers during the 512-token prefill. Not verified.
- **Lesson:** model file size is not process memory. Headroom inside WSL is about 1 GiB of the 3.0 GiB available.
- **Status:** Partly resolved. Measured, cause unverified.

## 11. The answer was in a different field (M4)
- **Assumed:** `choices[0].message.content` would hold the model's text.
- **Happened:** `content` was an empty string and `finish_reason` was `length`. The text was in `reasoning_content`.
- **Cause:** the server returns Qwen3's thinking separately from the answer. All 64 tokens went to thinking, so the answer field stayed empty. Same root as entry 5, now visible in the API.
- **Lesson:** an empty `content` with `finish_reason: length` means the budget ran out before the answer, not that generation failed. A client must read both fields and the finish reason.
- **Status:** Resolved (understood). We did not disable thinking.

## 12. curl's time to first byte is not time to first token (M4)
- **Assumed:** `curl -w %{time_starttransfer}` on a streaming request approximates TTFT. I predicted about 1 s.
- **Happened:** 2 to 17 ms on all five runs, while totals were about 3 s.
- **Cause:** the server sends the HTTP response headers as soon as it accepts the request, before prefill finishes, and curl stops its clock at the first byte.
- **Fix:** `scripts/ttft.py` reads the stream and timestamps the first chunk with token text. Mean TTFT 0.74 s.
- **Cross-check:** the first data chunk matched the server-logged prefill time within 3 to 29 ms in all five runs.
- **Lesson:** test a measurement method against a prediction. A metric can look fast because it measures a different event.
- **Status:** Resolved.

## 13. The first TTFT results were failed connections (M4)
- **Assumed:** `ttfb=0` and a total of 0.0002 s meant a very fast server.
- **Happened:** the server was not running (`curl` returned `http=000`). Its log had last been written 2026-12-22 16:05, before the WSL boot at 2026-12-23 03:07.
- **Cause (likely, not proven):** the server was started in the foreground, and closing its terminal ended it. The log holds no shutdown message. An out-of-memory kill is unlikely (peak RAM about 2 GiB of 3.0 available) but not ruled out, since `dmesg` only covers the current boot.
- **Fix:** print `%{http_code}` in every timing loop, and start the server detached with `nohup`.
- **Lesson:** a number that looks too good is a symptom. Check status codes before interpreting latency.
- **Status:** Resolved (cause likely, not proven).

## 14. The throughput ceiling that wasn't (M5)
- **Assumed:** after 1 and 2 slots, parallel requests would hit a ceiling of about 10 to 11 t/s because decode shares memory bandwidth. I predicted the same for 4 slots.
- **Happened:** 4 slots gave 21.26 t/s at 4 clients, and a repeat gave 21.13. Latency halved and TTFT fell about 5x against 1 slot.
- **Cause:** not explained. The ceiling was an extrapolation from two configurations, and the third broke it.
- **Lesson:** do not call a ceiling from two points. Reproduce a surprising result before building on it. The earlier "decode is memory-bandwidth bound" estimate is weaker now.
- **Status:** Resolved as a measurement, open as an explanation.

## 15. The first run after startup is slow (M5)
- **Assumed:** a freshly started server performs like a warm one.
- **Happened:** 2 clients gave TTFT 4.26 s and 6.75 t/s on the first run, against 1.37 s and 10.50 t/s on the same server a minute later. The first request after the first startup (M4) also showed slow prefill (15 t/s).
- **Cause:** not established. Candidates: weights read in from disk on first use, thread warm-up.
- **Fix:** the suite sends warm-up requests and discards them.
- **Status:** Partly resolved. Practice fixed, mechanism untested.

## 16. Single-client speed depended on the slot count (M5)
- **Assumed:** with one client, the number of idle slots does not matter.
- **Happened:** 1-client aggregate was 8.58 and 8.97 t/s with 1 slot, 9.50 with 2, and 11.37 and 11.47 with 4. I first suspected noise, then time drift. A 1-slot rerun at the end of the session (8.97) ruled out drift. Same-configuration noise is up to about 7%.
- **Cause:** unknown.
- **Lesson:** change the order of runs to separate a configuration effect from a time effect.
- **Status:** Open.

## 17. A commit that deleted 47 lines (M5)
- **Assumed:** appending a section to `docs/serving.md` adds lines only.
- **Happened:** the commit stat read 13 insertions and 47 deletions. The TTFT, operating notes and request lifecycle sections were missing from the file.
- **Investigation:** I compared the stat with what we meant to change. `git show --stat` and the section headings showed the loss. The file at `HEAD~1` was intact.
- **Fix:** restored the file from `HEAD~1`, re-added the new section, and amended the unpushed commit.
- **Cause:** unknown. Pasted multi-line commands have also run twice in this terminal before (entries 11 to 13), but I did not establish that here.
- **Lesson:** check the commit stat against what you meant to change. Amend before pushing. Guard appends so they are safe to run twice.
- **Status:** Resolved (cause unknown).

## 18. Thread-scaling predictions were mostly wrong (M6)
- **Assumed:** prefill improves up to 8 to 12 threads, decode plateaus around 4 to 6, and 12 threads might hurt a little.
- **Happened:** prefill never peaked at 12. It was highest at 2 to 8 threads depending on the run. 12 threads cut decode to about 0.6 t/s, about 20x below 4 threads, in both sweep orders. One thread decoded within 21 to 40% of the best.
- **Cause:** not established. Untested candidates: the hybrid P/E core layout (2 performance and 8 efficiency cores) hidden by WSL, and oversubscription at 12 logical CPUs.
- **Lesson:** the default of 4 threads was never tuned, and more threads is not a safe default on a hybrid CPU.
- **Status:** Open as an explanation.

## 19. Run order changed the numbers (M6)
- **Assumed:** a replicate in reverse order would reproduce each cell within the roughly 7% noise seen on the server.
- **Happened:** several cells moved 20 to 40% (8 threads prefill 39.4 to 66.2, 2 threads prefill 70.8 to 56.2). The 5th and 6th positions in each sweep scored lower than the same thread counts earlier in the other sweep.
- **Cause:** unknown. A slowdown late in a roughly 5 minute run fits but is untested.
- **Lesson:** reverse the order to learn whether a pattern belongs to the variable or to elapsed time. Only effects that appear in both orders count (12 threads, 6 against 4 on prefill).
- **Status:** Open.

## 20. File size did not predict quantization speed or memory (M6)
- **Assumed:** Q8_0 would be about 1.7 GiB, decode about 40% slower (bytes per token scale with file size), prefill within 20%, and memory much higher.
- **Happened:** the file is 2.01 GiB (1.69x). Decode was only about 20% slower, prefill 2.5x slower, and peak RSS only 0.2 to 0.3 GiB higher. Run order did not matter this time.
- **Cause:** not established. Untested candidates: Q4_K_M's repacked CPU kernels (its load log showed a 646 MiB `CPU_REPACK` buffer) speed up its prefill and add memory, and Q4_K costs more compute per byte to unpack, which cancels part of its bandwidth advantage in decode.
- **Also:** my first guess of the Q8_0 file size was wrong, and the memory guard uses `MemAvailable`, which counts page cache and understates pressure.
- **Lesson:** do not predict speed or memory from the file size. Under a pure bandwidth limit both formats would reach the same bytes per second (assuming one weight read per token), but we measured about 13.5 GiB/s against about 18.4 GiB/s, so the earlier bandwidth-ceiling estimate does not hold as stated.
- **Status:** Open as an explanation.

## Open hypotheses
- Decode is memory-bandwidth bound. This is an estimate only (about 11.8 GiB/s implied if each token reads all weights once), not measured directly.
- Decode at 128 tokens differed by about 9% between two suite runs (10.27 and 9.35 t/s). Cause unknown.
- The generation outlier in the M1 baseline (run 3, 4.47 t/s). Cause unknown.
- Single-client speed rose with slot count (8.6 to 11.5 t/s from 1 to 4 slots). Cause unknown.
- Why 4 slots scale far better than 2 (about 1.85x against 1.14x from 1 to 4 clients). Untested.
- Mechanism behind the slow first run after startup (disk reads or thread warm-up). Untested.
- Every request returned 30 stream chunks, not 32 tokens. Cause unknown.
- Why 12 threads collapses decode to about 0.6 t/s. Untested.
- Why 6 threads beat 4 on prefill by about 25%. Untested.
- Whether a slowdown late in a long run explains the order effects. Untested.
- Why Q8_0 prefill is 2.5x slower than Q4_K_M. Candidate: repacked kernels. Untested.
- Whether Q8_0 has a repack buffer in its load log. Not checked.

## Habits that paid off
- Read the `--help` of the exact build before using a flag.
- Check file sizes and raw output before interpreting them.
- Change one thing per test.
- State a hypothesis, then test it, and record it as unverified until tested.
