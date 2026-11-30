#!/bin/sh
# Installs every agent the benchmark compares, at the versions RESULTS.md
# reports, into the benchmark's own locations. run.py uses these installs
# before anything on your PATH, so a global upgrade can't change a run.
#
#   ./install-agents.sh            # everything
#   ./install-agents.sh npm        # or just one group: npm, uv, bin
#   ./install-agents.sh hax        # or one binary agent: chanto, goose,
#                                  # opencode, codewhale, zerostack, hax,
#                                  # jcode, reasonix, omp, interpreter, grok, fx
#
# Needs npm, uv, curl and tar (plus unzip on macOS). `./install-agents.sh chanto`
# installs the pinned Chanto release, which reproduce.py measures; run.py
# otherwise uses a sibling checkout's build (../chanto, `cargo build --release`).
set -eu

PREFIX=${BENCH_HOME:-$HOME/.local/share/chanto-bench}
HERE=$(cd "$(dirname "$0")" && pwd)
only=${1:-all}

need() { command -v "$1" >/dev/null 2>&1 || { echo "error: $1 is required" >&2; exit 1; }; }
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

# Downloads $1 to $2 and checks it against the SHA-256 in $3.
fetch() {
    curl -fsSL -o "$2" "$1"
    got=$(sha256 "$2")
    if [ "$got" != "$3" ]; then
        echo "error: $1 has SHA-256 $got, expected $3" >&2
        rm -f "$2"
        exit 1
    fi
}

# npm agents, from agents/package-lock.json (every dependency pinned):
# Claude Code, Codex, Cline, Continue, Crush, Forge, Gemini CLI, Kilo Code, Pi,
# Qwen Code.
install_npm() {
    need npm
    mkdir -p "$PREFIX/agents"
    cp "$HERE/agents/package.json" "$HERE/agents/package-lock.json" "$PREFIX/agents/"
    (cd "$PREFIX/agents" && npm ci --no-audit --no-fund)
}

# Python agents, as uv tools (~/.local/share/uv/tools). All run on Python
# 3.12, which uv downloads if needed; left to choose, uv takes the newest
# interpreter it finds, and on a machine with a newer Python than the agents'
# compiled dependencies support (macos-latest ships 3.15) the install fails
# building them from source.
install_uv() {
    need uv
    uv tool install --force --python 3.12 aider-chat==0.86.2
    uv tool install --force --python 3.12 openhands==1.16.0
    # mini-swe-agent's litellm moves with the rest, but never to a release in
    # update_agents.py's BLOCKED (1.107.0 shipped a credential stealer).
    uv tool install --force --python 3.12 mini-swe-agent==2.4.6 --with litellm==1.111.1
    uv tool install --force --python 3.12 mistral-vibe==3.1.5
}

# Standalone binaries, each pinned by version and SHA-256:
#   Chanto 0.1.28 (checksums from the release's signed SHA256SUMS);
#   the rest move to their latest releases through update_agents.py: GitHub
#   ones with each file's checksum from GitHub's own SHA-256 digest (opencode
#   too, from its GitHub releases), and Grok Build when x.ai and its Cloud
#   Storage bucket serve the same bytes.
# On Windows (win32-x64) each agent's .exe comes through win_install, pinned
# the same way.
platform() {
    case "$(uname -s)/$(uname -m)" in
        Darwin/arm64) echo darwin-arm64 ;;
        Darwin/x86_64) echo darwin-x64 ;;
        Linux/aarch64 | Linux/arm64) echo linux-arm64 ;;
        Linux/x86_64) echo linux-x64 ;;
        # Git Bash on Windows (the reproduce workflow's Windows runner).
        MINGW*/x86_64 | MSYS*/x86_64) echo win32-x64 ;;
        *) echo "error: no pinned binaries for $(uname -s)/$(uname -m)" >&2; exit 1 ;;
    esac
}

bin_setup() {
    need curl
    need tar
    plat=$(platform)
    # Windows Python is `python`; `python3` there can be a Store placeholder.
    py=python3
    [ "$plat" = win32-x64 ] && py=python
    dl="$PREFIX/downloads"
    mkdir -p "$dl" "$PREFIX/bin"
}

CHANTO_VERSION=0.1.28

install_chanto() {
    [ "$plat" = win32-x64 ] && { win_install chanto "https://github.com/chanto-sh/chanto/releases/download/v$CHANTO_VERSION/chanto-v$CHANTO_VERSION-x86_64-pc-windows-msvc.zip" 2050b5fc9cc7001a1baec396987aa856d73837cd56917cefd28363a4253be7bd chanto.exe; return; }
    case "$plat" in
        darwin-arm64) t=aarch64-apple-darwin; sha=f792126a93239560799cebbffabcb4f6f150b1dc34d3ad7d7a54cb1974e2ca07 ;;
        darwin-x64) t=x86_64-apple-darwin; sha=ad019fc5cedddcae38ec8f1dbb3ebe035c7f5ba17e4b9c5dbf39994308f04a45 ;;
        linux-arm64) t=aarch64-unknown-linux-musl; sha=8bdd772b4cbcc6d7c63d2095e625cd2368b085d4df66eeed6702871ffeeb462e ;;
        linux-x64) t=x86_64-unknown-linux-musl; sha=33588ae176fe252128f3759a35fbd6c4e0eb8f1fe510ac5a554b59852606673d ;;
    esac
    f=chanto-v$CHANTO_VERSION-$t.tar.gz
    fetch "https://github.com/chanto-sh/chanto/releases/download/v$CHANTO_VERSION/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$dl" "chanto-v$CHANTO_VERSION-$t/chanto"
    rm -f "$PREFIX/bin/chanto"
    cat "$dl/chanto-v$CHANTO_VERSION-$t/chanto" > "$PREFIX/bin/chanto"
    rm -rf "$dl/$f" "$dl/chanto-v$CHANTO_VERSION-$t"
    chmod +x "$PREFIX/bin/chanto"
}

install_goose() {
    [ "$plat" = win32-x64 ] && { win_install goose https://github.com/block/goose/releases/download/v1.61.1/goose-x86_64-pc-windows-msvc.zip 960d884257d107fafb5dd46170ade1dc07cfd9d0e5562949e9b1d8a31cf14055 goose.exe; return; }
    case "$plat" in
        darwin-arm64) f=goose-aarch64-apple-darwin.tar.gz; sha=e9e697504fbf0df389ebff883fd12cc675da654239b1d2d9825addcfa373f6c8 ;;
        darwin-x64) f=goose-x86_64-apple-darwin.tar.gz; sha=9e8b22ed662464357f7af6c1cf88863eb4543fe9c68ed1a61194aa48105427c2 ;;
        linux-arm64) f=goose-aarch64-unknown-linux-gnu.tar.gz; sha=f1ce19c3358df0b0270c844908bb08f5ca246f64692c5b95aeecbaa783dd925f ;;
        linux-x64) f=goose-x86_64-unknown-linux-gnu.tar.gz; sha=f578c76447adf07f561201f1984318accc8f907f53e8bc07c350fe31b9c4264b ;;
    esac
    fetch "https://github.com/block/goose/releases/download/v1.61.1/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" ./goose
    chmod +x "$PREFIX/bin/goose"
}

install_opencode() {
    [ "$plat" = win32-x64 ] && { win_install opencode https://github.com/sst/opencode/releases/download/v2.4.3/opencode-windows-x64-baseline.zip a065b729123d395d0d25816bc950e90b09008a2ed48cbce397f019b2711a1a53 opencode.exe; return; }
    case "$plat" in
        darwin-arm64) f=opencode-darwin-arm64.zip; sha=81a7abcf4587e2d48ff814206a41ae9ff3937efec155eb4e74d4ba034e678233 ;;
        darwin-x64) f=opencode-darwin-x64-baseline.zip; sha=ca22a1deb848ed90fd2bed5536f9ad0257c7273313132f7e3a40bb4461fec098 ;;
        linux-arm64) f=opencode-linux-arm64.tar.gz; sha=6c7390a391917b0c241a1530b2efb40ac7255d9a2c49dd363f5c7dc8178adaeb ;;
        linux-x64) f=opencode-linux-x64-baseline.tar.gz; sha=1bf509e8055b00693bf14d1623fd74712a7c6c107565e2acf38044944e7535d7 ;;
    esac
    fetch "https://github.com/sst/opencode/releases/download/v2.4.3/$f" "$dl/$f" "$sha"
    case "$f" in
        *.zip) need unzip; unzip -o -q "$dl/$f" opencode -d "$PREFIX/bin" ;;
        *) tar -xzf "$dl/$f" -C "$PREFIX/bin" opencode ;;
    esac
    chmod +x "$PREFIX/bin/opencode"
}

# Windows: agent $1's .exe from $2, checked against SHA-256 $3. The download is
# either the .exe itself or a zip holding it as $4 (found wherever it sits;
# Git Bash's tar can't read zips).
win_install() {
    f=${2##*/}
    fetch "$2" "$dl/$f" "$3"
    case "$f" in
        *.exe) cat "$dl/$f" > "$PREFIX/bin/$1.exe" ;;
        *) "$py" - "$dl/$f" "$4" "$PREFIX/bin/$1.exe" <<'PY'
import shutil, sys, zipfile
archive, member, out = sys.argv[1:]
with zipfile.ZipFile(archive) as z:
    names = [n for n in z.namelist() if n.rsplit("/", 1)[-1] == member]
    if not names:
        sys.exit(f"error: {archive} has no {member}")
    with z.open(names[0]) as src, open(out, "wb") as dst:
        shutil.copyfileobj(src, dst)
PY
            ;;
    esac
    rm -f "$dl/$f"
}

# A bare executable, not an archive (the release's `codew` is the same file).
# Copied out of the download rather than kept where curl wrote it: on APFS a
# streamed download can hold ~15% more disk than its size, which size.py
# would count.
install_codewhale() {
    [ "$plat" = win32-x64 ] && { win_install codewhale https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.4/codewhale-windows-x64.exe 9b779506b8600ed8fe05c661e2769bcce5166fa6a59179c07dcdb34fad053a93; return; }
    case "$plat" in
        darwin-arm64) f=codewhale-macos-arm64; sha=1c4e654b4574f82504cb233e96501e7b4aaec0a82dfff07490f7472cb14e8891 ;;
        darwin-x64) f=codewhale-macos-x64; sha=6a56fc354d2dd3a853a8eb768ccbac086b591796e33b673522ffa94c6434aa36 ;;
        linux-arm64) f=codewhale-linux-arm64; sha=4e809350514e7eb161e121227eca4a3ef6c753d4685d697b66d0819a2a3844a2 ;;
        linux-x64) f=codewhale-linux-x64; sha=81d82a15cec265ea72f76515f991ced07aa3fbe377aa3dfb53b70fe4ea30ce60 ;;
    esac
    fetch "https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.4/$f" "$dl/$f" "$sha"
    rm -f "$PREFIX/bin/codewhale"
    cat "$dl/$f" > "$PREFIX/bin/codewhale"
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/codewhale"
}

# The standard build (the release also has a smaller `zerostack-lite`).
install_zerostack() {
    case "$plat" in
        darwin-arm64) f=zerostack-aarch64-apple-darwin.tar.gz; sha=c327c4015bb7469ab96519a1377a26f50529c2ec3d6a7d11aa512c40770d29b0 ;;
        darwin-x64) f=zerostack-x86_64-apple-darwin.tar.gz; sha=09493ff6f1f274fe89f2371e80f6878ae4d87fdc19d37b3ab7978a9c2611bac7 ;;
        linux-arm64) f=zerostack-aarch64-unknown-linux-gnu.tar.gz; sha=a46b8637fa9445063bbeafcb341172660157fbe96c29847de12bffa5b3b68524 ;;
        linux-x64) f=zerostack-x86_64-unknown-linux-gnu.tar.gz; sha=e8503e6dfc62a8d20aae269427987f3c164d65c023e7b070371b80344cfa89eb ;;
    esac
    fetch "https://github.com/gi-dellav/zerostack/releases/download/v1.8.5/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" zerostack
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/zerostack"
}

install_hax() {
    case "$plat" in
        darwin-arm64) f=hax-0.7.0-macos-arm64.tar.gz; sha=98ae064d6d518992df0ad01eba1315bfaab8a7e3245cd5e312aa49b979159cc9 ;;
        linux-arm64) f=hax-0.7.0-linux-aarch64.tar.gz; sha=57714f4ac1df31232e3e77bea97ccd6c9149ea19a3ea69270f24ef4f5d22b122 ;;
        linux-x64) f=hax-0.7.0-linux-x86_64.tar.gz; sha=970183b80f1e7e8d2d4f8d9905234f415deb21cc80f111fbb5cc85bb9575fa3e ;;
        *) echo "warning: hax 0.7.0 has no $plat build; skipping it" >&2; return 0 ;;
    esac
    fetch "https://github.com/OleksandrChekhovskyi/hax/releases/download/v0.7.0/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" hax
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/hax"
}

install_jcode() {
    [ "$plat" = win32-x64 ] && { win_install jcode https://github.com/1jehuang/jcode/releases/download/v1.0.3/jcode-windows-x86_64.exe 3c929e46b2facc14a21032f845d26c0e2a80a7a9d008cb64c4845fa4434d30dd; return; }
    case "$plat" in
        darwin-arm64) f=jcode-macos-aarch64.tar.gz; sha=274396799d2c60600ce3e4890abe78439c1882017eedfc272ce30b1730c5b74b ;;
        darwin-x64) f=jcode-macos-x86_64.tar.gz; sha=1e9833027eeac661662c15d4d7cd568ea394a399470e131f7ad40dd4dda5198e ;;
        linux-arm64) f=jcode-linux-aarch64.tar.gz; sha=c76cec0b9b98458aca9d1a0bcfa92d330459b7cfef12700c19f130881129ce8f ;;
        linux-x64) f=jcode-linux-x86_64.tar.gz; sha=7283a4417fed877229fd89049173a3bb469368a3dec37ca2cc31c4895fb3a6ad ;;
    esac
    fetch "https://github.com/1jehuang/jcode/releases/download/v1.0.3/$f" "$dl/$f" "$sha"
    mkdir -p "$dl/jcode" && tar -xzf "$dl/$f" -C "$dl/jcode"
    # On Linux the plain name is a launcher script for the .bin next to it (it
    # only adds its own folder to LD_LIBRARY_PATH; the archive has no libraries).
    src="$dl/jcode/$(basename "$f" .tar.gz)"
    [ -f "$src.bin" ] && src="$src.bin"
    rm -f "$PREFIX/bin/jcode"
    cat "$src" > "$PREFIX/bin/jcode"
    rm -rf "$dl/$f" "$dl/jcode"
    chmod +x "$PREFIX/bin/jcode"
}

install_reasonix() {
    [ "$plat" = win32-x64 ] && { win_install reasonix https://github.com/esengine/DeepSeek-Reasonix/releases/download/studio-v2.61.0/reasonix-windows-amd64.zip 50062ac360a5d2351f0568b700cab90eda6d57b2329c43809e37c5bbb02284ac reasonix.exe; return; }
    case "$plat" in
        darwin-arm64) f=reasonix-darwin-arm64.tar.gz; sha=7318b46b28c2a05d53ea06b5f3346aa7ee86428e6ee76024ea728f1a47714d0d ;;
        darwin-x64) f=reasonix-darwin-amd64.tar.gz; sha=8320aefaceb2685102fb0fff532661e9ea5f6acfffe005db778fc617598f68f1 ;;
        linux-arm64) f=reasonix-linux-arm64.tar.gz; sha=08ce828507427f3f0e475e2b0bf5e71944e30e49b197fc8bd2ab8dc25983f174 ;;
        linux-x64) f=reasonix-linux-amd64.tar.gz; sha=ceb15ec2f5509325a9f2f314b28758286a88492064a40f12d1ced1440f45fa0b ;;
    esac
    fetch "https://github.com/esengine/DeepSeek-Reasonix/releases/download/studio-v2.61.0/$f" "$dl/$f" "$sha"
    mkdir -p "$dl/reasonix" && tar -xzf "$dl/$f" -C "$dl/reasonix" reasonix
    rm -f "$PREFIX/bin/reasonix"
    cat "$dl/reasonix/reasonix" > "$PREFIX/bin/reasonix"
    rm -rf "$dl/$f" "$dl/reasonix"
    chmod +x "$PREFIX/bin/reasonix"
}

# oh-my-pi ships bare executables (a Bun single-file build).
install_omp() {
    [ "$plat" = win32-x64 ] && { win_install omp https://github.com/can1357/oh-my-pi/releases/download/v19.4.0/omp-windows-x64.exe 844fab3ddbb4666d7a4b69d778f4bc7f268267102738ee2030561561815ac23f; return; }
    case "$plat" in
        darwin-arm64) f=omp-darwin-arm64; sha=67b2cce774bd353c4d402a6ea1710ca3050603feeec60c2ac54ad453514bea62 ;;
        darwin-x64) f=omp-darwin-x64; sha=90ae7c792429986fa153ecaa77549f89585862d27cf33c2feb3f63b0d58a0be6 ;;
        linux-arm64) f=omp-linux-arm64; sha=3a4a9be722fcec4831627c53afa1fc69ab18cbe8f3a98b1f3a8b5122425ddec4 ;;
        linux-x64) f=omp-linux-x64; sha=2f1c455f5c29d349608971fbb0f2b188e94868924fd447ef5107ac43209463f5 ;;
    esac
    fetch "https://github.com/can1357/oh-my-pi/releases/download/v19.4.0/$f" "$dl/$f" "$sha"
    rm -f "$PREFIX/bin/omp"
    cat "$dl/$f" > "$PREFIX/bin/omp"
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/omp"
}

# Open Interpreter is a Codex fork and keeps Codex's asset names.
install_interpreter() {
    [ "$plat" = win32-x64 ] && { win_install interpreter https://github.com/openinterpreter/openinterpreter/releases/download/rust-v0.0.65/codex-x86_64-pc-windows-msvc.exe ae6aeee4c97d914faa63d52be15e9ba36d15cdc730f99aef540231f40e562b9c; return; }
    case "$plat" in
        darwin-arm64) t=aarch64-apple-darwin; sha=95f15cdcd5df37218e1dc6223010b35814e094344d368382830dee7d238d5fd6 ;;
        darwin-x64) t=x86_64-apple-darwin; sha=312a7c48a6cf787a13b86978576d924f47648c757c3bc8978203e5188d02355c ;;
        linux-arm64) t=aarch64-unknown-linux-musl; sha=6a6775906fdf7e6ed9f29bb8be29ff80e8388f82fae84296eeb02860cc9628aa ;;
        linux-x64) t=x86_64-unknown-linux-musl; sha=a971a0638b0ab355de57a18da63e77a60cf5b463248ed2c712f6c5c16d2ce095 ;;
    esac
    f=codex-$t.tar.gz
    fetch "https://github.com/openinterpreter/openinterpreter/releases/download/rust-v0.0.65/$f" "$dl/$f" "$sha"
    mkdir -p "$dl/interpreter" && tar -xzf "$dl/$f" -C "$dl/interpreter"
    rm -f "$PREFIX/bin/interpreter"
    cat "$dl/interpreter/codex-$t" > "$PREFIX/bin/interpreter"
    rm -rf "$dl/$f" "$dl/interpreter"
    chmod +x "$PREFIX/bin/interpreter"
}

# fx ships a tarball per platform with its own .sha256 next to it.
install_fx() {
    case "$plat" in
        darwin-arm64) f=fx-macos-aarch64.tar.gz; sha=f37eea7eaf248f7a75765fc3f71be77bcfbc43eaef5cbe76d721dadb97479cfe ;;
        darwin-x64) f=fx-macos-x86_64.tar.gz; sha=becc6f68d42ff20606cd783b72630287ab92bc6eef2d700ed39de17d52b7dd3e ;;
        linux-arm64) f=fx-linux-aarch64.tar.gz; sha=432a343b7d0fb15dce454ab1e100401df1ee4f01fb1e689a64557e6b9a57ece5 ;;
        linux-x64) f=fx-linux-x86_64.tar.gz; sha=e4912040c1fb2a1cda4162fd8f40fc66aa80a1a0a306af6332b5426bdcac99b6 ;;
    esac
    fetch "https://github.com/vercel-labs/fx/releases/download/v0.0.18/$f" "$dl/$f" "$sha"
    mkdir -p "$dl/fx" && tar -xzf "$dl/$f" -C "$dl/fx" fx
    rm -f "$PREFIX/bin/fx"
    cat "$dl/fx/fx" > "$PREFIX/bin/fx"
    rm -rf "$dl/$f" "$dl/fx"
    chmod +x "$PREFIX/bin/fx"
}

# Grok Build ships bare executables from x.ai with no published checksums (its
# own installer checks none). They're pinned only when the same bytes come from
# both of its origins, x.ai and its Google Cloud Storage bucket; the macOS
# build is also signed by xAI (team 5Y6N3AJ54S).
install_grok() {
    [ "$plat" = win32-x64 ] && { win_install grok https://x.ai/cli/grok-1.0.96-windows-x86_64.exe d2cc52def419b6b97ad4c68109dede2d0b187f879429eb37b432effe0711163e; return; }
    case "$plat" in
        darwin-arm64) p=macos-aarch64; sha=09f783e9e5e3049ffd177493e3ba89e7c9686dfac47bdc5000bdf205d6880531 ;;
        darwin-x64) p=macos-x86_64; sha=8e338716666246545118ada68cfa4ead57c6b446b4164e0d6e7380f835322b8e ;;
        linux-arm64) p=linux-aarch64; sha=e44b17079643f56ea424c2f9f54c51f89a767d02769ee1b6a23571177e72a4ea ;;
        linux-x64) p=linux-x86_64; sha=1b4b99dd057eed06065988c046f3045bb3da27f698cc9a2e5d1f934b08f5ea1f ;;
    esac
    fetch "https://x.ai/cli/grok-1.0.96-$p" "$dl/grok" "$sha"
    rm -f "$PREFIX/bin/grok"
    cat "$dl/grok" > "$PREFIX/bin/grok"
    rm -f "$dl/grok"
    chmod +x "$PREFIX/bin/grok"
}

bin_agents="chanto goose opencode codewhale zerostack hax jcode reasonix omp interpreter grok fx"

# Those with a Windows build pinned (the rest are below the published bar).
win_agents="chanto goose opencode codewhale jcode reasonix omp interpreter grok"

install_bin() {
    bin_setup
    agents=$bin_agents
    [ "$plat" = win32-x64 ] && agents=$win_agents
    for a in $agents; do "install_$a"; done
}

case "$only" in
    all) install_npm; install_uv; install_bin ;;
    npm) install_npm ;;
    uv) install_uv ;;
    bin) install_bin ;;
    *)
        # One binary agent by name, e.g. `./install-agents.sh hax`.
        case " $bin_agents " in
            *" $only "*)
                bin_setup
                if [ "$plat" = win32-x64 ] && ! case " $win_agents " in *" $only "*) true ;; *) false ;; esac; then
                    echo "error: no Windows build of $only is pinned" >&2; exit 1
                fi
                "install_$only" ;;
            *) echo "usage: $0 [npm|uv|bin|<binary agent>]" >&2; exit 2 ;;
        esac ;;
esac

echo "Installed into $PREFIX (uv tools in ~/.local/share/uv/tools)."
echo "Check what a run will use: python3 run.py --estimate --agents <names>"
