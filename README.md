# Chanto benchmarks

Benchmarks for [Chanto](https://github.com/chanto-sh/chanto): coding tasks with
automated checks, a runner that drives Chanto and other coding agents on the
same model, and every raw result behind the published numbers.

- [RESULTS.md](RESULTS.md): results, with the versions and files behind each table
- [AUDIT.md](AUDIT.md): what a run records and how to check a result yourself

## Overhead: latest results

Measured December 15, 2026 by the [reproduce workflow, run 49442275688](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688)
on GitHub's own runners: `python3 reproduce.py`, the 22
coding agents with at least 5,000 GitHub stars, each run 10 times; the table
shows medians. Each number is in the summary of that run, under its OS.

- **macOS**: `macos-latest`, Apple M1 (Virtual), 3 cores, 7 GB RAM, macOS (Darwin 25.6.0), arm64
- **Linux**: `ubuntu-latest`, AMD EPYC 9V74, 4 cores, 16 GB RAM, Linux 7.0 (Azure), x86_64
- **Windows**: `windows-latest`, AMD EPYC 7763, 4 cores, 16 GB RAM, Windows Server 2025, AMD64

Versions: Chanto 0.1.29; Aider 0.86.2; Claude Code 2.1.347; Cline 3.0.76; Codewhale 0.10.5; Codex 0.177.4; Continue CLI 1.5.47; Crush 1.0.0; DeepSeek-Reasonix 2.61.0; Forge 2.13.21; Gemini CLI 0.73.0; Goose 1.63.0; Grok Build 1.0.112; jcode 1.8.0; Kilo Code 7.8.40; mini-swe-agent 2.4.6; Mistral Vibe 3.2.3; oh-my-pi 19.6.1; Open Interpreter 0.0.71; opencode 2.5.1; Pi 1.10.0; Qwen Code 0.30.0. The model is a local mock (`stressmock.py`), not a real one.

| agent | runtime | startup ms, [macOS](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894656) | [Linux](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894549) | [Windows](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894638) | CPU ms/turn, [macOS](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894656) | [Linux](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894549) | [Windows](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894638) | peak MB, [macOS](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894656) | [Linux](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894549) | [Windows](https://github.com/chanto-sh/benchmarks/actions/runs/49442275688#summary-152194894638) | install MB, macOS / Linux / Windows |
|---|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| **Chanto** | Rust | **17** | **9** | **39** | **2.2** | **2.3** | **3.7** | **18** | **24** | **18** | 26 / 29 / 35 |
| jcode | Rust | 143 | 33 | 109 | 8.6 | 4.7 | 13.1 | 47 | 76 | 29 | 176 / 165 / 168 |
| Grok Build | Rust | 396 | 624 | 625 | 13.1 | 5.2 | 27.3 | 113 | 249 | 58 | 194 / 213 / 192 |
| Goose | Rust | 272 | 440 | 664 | 8.0 | 8.9 | 22.5 | 187 | 182 | 104 | 183 / 214 / 176 |
| Pi | Node | 391 | 341 | 688 | 10.6 | 9.4 | 13.1 | 170 | 162 | 142 | 173 / 179 / 126 |
| Codewhale | Rust | 742 | 209 | 1906 | 23.8 | 10.3 | 31.4 | 175 | 335 | 161 | 138 / 168 / 213 |
| Forge | Rust | 179 | 188 | 781 | 10.0 | 10.4 | 20.9 | 86 | 82 | 85 | 111 / 131 / 98 |
| DeepSeek-Reasonix | Go | 312 | 200 | 797 | 15.9 | 12.3 | 18.0 | 73 | 80 | 66 | 49 / 53 / 58 |
| Crush | Go | 279 | 223 | 766 | 15.4 | 13.1 | 16.8 | 183 | 184 | 149 | 147 / 150 / 150 |
| Claude Code | Node | 275 | 129 | 469 | 28.5 | 14.7 | 26.0 | 169 | 164 | 175 | 325 / 313 / 315 |
| mini-swe-agent | Python | 2736 | 3687 | 5570 | 21.8 | 20.1 | 74.2 | 303 | 301 | 312 | 544 / 662 / 504 |
| Gemini CLI | Node | 2204 | 1888 | 3547 | 28.3 | 21.6 | 37.1 | 503 | 474 | 388 | 105 / 105 / 112 |
| oh-my-pi | Bun | 984 | 1166 | 1766 | 25.1 | 23.7 | 37.7 | 369 | 423 | 323 | 303 / 326 / 331 |
| Qwen Code | Node | 1973 | 1573 | 5172 | 40.2 | 26.0 | 133.4 | 235 | 235 | 420 | 268 / 309 / 188 |
| Mistral Vibe | Python | 2162 | 2382 | 4438 | 38.2 | 32.2 | 60.2 | 267 | 256 | 253 | 319 / 490 / 289 |
| Open Interpreter | Rust | 85 | 111 | 180 | 15.4 | 45.0 | 607.2 | 96 | 304 | 150 | 251 / 299 / 340 |
| Continue CLI | Node | 1258 | 1181 | 1945 | 53.9 | 45.7 | 70.1 | 337 | 308 | 222 | 83 / 84 / 86 |
| opencode | Bun | 1766 | 1932 | 2781 | 45.9 | 49.7 | 70.7 | 503 | 477 | 459 | 238 / 274 / 276 |
| Codex | Rust | 290 | 431 | 500 | 30.9 | 56.3 | 648.6 | 151 | 242 | 204 | 373 / 420 / 492 |
| Cline | Node | 1634 | 1390 | 2570 | 63.3 | 63.3 | 85.2 | 636 | 562 | 557 | 362 / 415 / 319 |
| Kilo Code | Node | 8779 | 7405 | 10609 | 116.9 | 98.9 | 249.4 | 888 | 879 | 739 | 380 / 736 / 678 |
| Aider | Python | 4541 | 3084 | 5141 | 217.8 | 145.6 | 192.3 | 329 | 315 | 289 | 691 / 610 / 526 |

An instant mock model answers every request with a tool call that reads the
next 40 KB file, for 40 turns, so the context keeps growing. **Startup** is the
CPU of a run that makes one model request and exits. **CPU per turn** is the
rest of a full run's CPU, startup taken out, over the requests after the
first; before this run the table had one figure that mixed the two, so an
agent slow to start looked costly on every turn. CPU is user + sys time of the
agent's whole process tree; peak memory is the largest resident set of that
tree, sampled every 60 ms; install MB is what the pinned install puts on disk
(Node and Python, where needed, aren't counted). Sorted by Linux CPU per turn.
Raw files, with every run's numbers: [`results/overhead-20261215-021745.txt`](results/overhead-20261215-021745.txt)
(macOS), [`results/overhead-20261215-021215.txt`](results/overhead-20261215-021215.txt)
(Linux), and [`results/overhead-20261215-023548.txt`](results/overhead-20261215-023548.txt)
(Windows).

Notes on what isn't like for like are in [RESULTS.md](RESULTS.md#overhead-22-agents-startup-and-per-turn-mock-model-december-15).

## Reproduce the overhead numbers

Copy and paste, on macOS or Linux:

```sh
git clone https://github.com/chanto-sh/benchmarks.git
cd benchmarks
python3 reproduce.py --quick   # Chanto, Goose, Codewhale, opencode: about 5 minutes
```

and for every agent in the table:

```sh
python3 reproduce.py           # all 23 agents: 20–40 minutes
```

| | `--quick` | full |
|---|---|---|
| Agents | the 4 standalone binaries | the 23 in the table (fx, hax and zerostack, below 5,000 stars, run when `--agents` names them) |
| Needs | Python 3.9+, curl, tar (and unzip on macOS) | the same, plus Node 22+ with npm, and [uv](https://docs.astral.sh/uv/) |
| Runtime | about 5 minutes | 20–40 minutes (about 20 on GitHub's Linux and macOS runners, about 45 on Windows) |
| Disk | about 700 MB | up to 6 GB |

No API key and no model are needed: a local mock answers every request at
once, asking the agent to read the next 40 KB file, for 40 turns. So the CPU
time measured is the agent's own work, read from the kernel (user + sys of the
agent and everything it starts), and memory is the peak resident set of its
whole process tree. Each agent runs 10 times; the table shows medians and each
agent's ratio to Chanto. Absolute numbers depend on the machine, so compare
the ratios. Every install is pinned and checksum-verified
(`install-agents.sh`), Chanto included, as its release binary. The agents
install under `~/.local/share/chanto-bench` (set `BENCH_HOME` to put them
elsewhere; delete that folder afterwards to get the space back), and the
Python agents as uv tools.

The table is saved to `results/overhead-<date>.txt`, with the versions,
machine, settings and every run's raw numbers. `--agents` measures any subset,
including hax and zerostack, which still run here but are below the table's
5,000-star bar; `--reps` changes the number of runs.

### Run it on GitHub's machines, from a fork

To get numbers from hardware nobody here controls, without installing
anything:

1. Fork this repository (**Fork** at the top of its GitHub page).
2. In the fork, open the **Actions** tab and enable workflows (forks start
   with them off).
3. Choose **reproduce** in the list on the left, then **Run workflow**. Leave
   **quick** unticked for every agent, or tick it for the native binaries only.
4. When it finishes (a few minutes for quick, about 20 for the full run),
   open the run: its summary has the table for macOS, Linux and Windows, and the
   results files are under **Artifacts**.

It runs the same `reproduce.py` on GitHub's `macos-latest`, `ubuntu-latest` and
`windows-latest` runners, the same way the published numbers were made.

## Run it

Clone this next to a Chanto checkout and build Chanto. The runner uses
`../chanto/target/release/chanto` (set `CHANTO_REPO` or `BENCH_CHANTO_BIN` to
point elsewhere). The runner itself needs only Python 3; `install-agents.sh`
installs the agents it compares at pinned versions (with npm, uv and
checksum-verified downloads) into `~/.local/share/chanto-bench`, which runs use
before anything on your PATH.

```sh
git clone https://github.com/chanto-sh/chanto.git
git clone https://github.com/chanto-sh/benchmarks.git chanto-benchmarks
(cd chanto && cargo build --release)
cd chanto-benchmarks
./install-agents.sh      # the other agents, at the versions RESULTS.md reports

# A local model through Ollama
python3 run.py --agents chanto,opencode,claude --model qwen3.8-bench

# Or a hosted model through the proxy (start it in another terminal)
./proxy.sh deepseek/deepseek-flash
python3 run.py --api http://localhost:4000 --agents chanto,opencode,claude,codex --tier hard
```

`--tasks` picks tasks by name or glob, `--tier` by tier, and `--estimate` prints
the expected tokens, cost and time without running anything.

Every run is isolated, so it sees only its own task
([docs/sandbox.md](docs/sandbox.md)). Each agent, task and repetition gets its
own temporary root with a fresh `HOME` and `TMPDIR`, a checkout with no git
history past the task's base commit, and a prebuilt virtualenv with package
indexes switched off. The agent runs in an OS sandbox, `sandbox-exec` on macOS
or bubblewrap on Linux, that can read only that root, its own install and
system and toolchain paths, and can connect only to the model proxy on
localhost. So no run can read another agent's workspace, a newer release with
the fix, the upstream repository or this repository's hidden tests. After each
run the transcript is checked for attempts anyway, recorded as `offtask_hits`.

The model proxy itself is the one way out: some agents search the web *through
the model API* (Claude Code's WebSearch sends a server-side `web_search` tool,
Gemini CLI's google_web_search a `googleSearch` tool), and the upstream runs
the search outside the sandbox. Runs before this change did, and some found
published SWE-bench patches for the task being solved; their transcripts show
it as a `web search` off-task hit. The proxy now refuses a request that asks
only for a search and strips search tools and `web_search_options` from any
other ([no_search.py](no_search.py)), and the two agents run with those tools
switched off as well.
`CHANTO_BENCH_ISOLATION=off` turns the sandbox off for debugging; result files
record the mode, and `--report` refuses runs made without it.

`python3 -m unittest -v test_run` tests the runner itself;
`BENCH_SANDBOX_SMOKE=1` adds a run of a fake agent under the real sandbox.

## Tasks

Each task is a folder in `tasks/` with a prompt, starting files and a
`check.sh` that decides pass or fail. Tasks are grouped into tiers by name:

| Tier | Tasks | What it covers |
|---|---|---|
| core | `poly-*`, `humaneval-*`, `mbpp-*`, `trap-*` | Small exercises in several languages |
| medium | `ds1000-*` and hand-written tasks | Bug fixes, features, refactors, test writing |
| hard | `swe-*` | Real GitHub issues from SWE-bench Lite and Verified |
| beyond | `coding-*`, `math-*`, `physics-*`, `trap-imp-*` | Work that can't be faked: hidden inputs, impossible requests |
| showcase (opt-in) | `data-*`, `analysis-*`, `nontrad-*`, `finqa-*` | Answers rather than code; scored separately |

A run covers the four coding tiers unless `--tier` says otherwise.
[docs/tasks.md](docs/tasks.md) has the task format and the tiers in detail, and
[docs/importing.md](docs/importing.md) covers the public datasets (SWE-bench,
EvalPlus, DS-1000, FinQA, Aider's polyglot set).

## License

The runner, scripts and the tasks written here are under the
[Apache License 2.0](LICENSE). Imported tasks keep their upstream licenses,
including CC BY-SA 4.0 (DS-1000) and GPL-2.0-or-later (the pylint tasks);
[NOTICE.md](NOTICE.md) lists each source with its license.
