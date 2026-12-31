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
    uv tool install --force --python 3.12 mini-swe-agent==3.1.0 --with litellm==1.116.0
    uv tool install --force --python 3.12 mistral-vibe==3.2.10
}

# Standalone binaries, each pinned by version and SHA-256:
#   Chanto 0.1.31 (checksums from the release's signed SHA256SUMS);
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

CHANTO_VERSION=0.1.31

install_chanto() {
    [ "$plat" = win32-x64 ] && { win_install chanto "https://github.com/chanto-sh/chanto/releases/download/v$CHANTO_VERSION/chanto-v$CHANTO_VERSION-x86_64-pc-windows-msvc.zip" e2ee6d0c1163d4ef5129c4691057ef8f8c7152803066857d4b096a1267429dc1 chanto.exe; return; }
    case "$plat" in
        darwin-arm64) t=aarch64-apple-darwin; sha=cf75ae35b5447b857843f63eaa6280cc98a9538175b04767f1df75031fca772e ;;
        darwin-x64) t=x86_64-apple-darwin; sha=cdba5f75a01474ff2ae3b133db32b5dfaf18f049d99973302e34c16ddcdf7a6c ;;
        linux-arm64) t=aarch64-unknown-linux-musl; sha=0b6c6316356dca485d52fe5fc6fa125a2d118d61ae094e42d35dca7ce653e3c4 ;;
        linux-x64) t=x86_64-unknown-linux-musl; sha=c59fb4f1b30c4fb7ebb081508b720d71b359de2864bc24e469570b92a139bb21 ;;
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
    [ "$plat" = win32-x64 ] && { win_install goose https://github.com/block/goose/releases/download/v1.64.0/goose-x86_64-pc-windows-msvc.zip a02da1200886369806c601bc0772acfdd8da6814d20b936a6ff3928b6537ba60 goose.exe; return; }
    case "$plat" in
        darwin-arm64) f=goose-aarch64-apple-darwin.tar.gz; sha=ac65eeffd92a30e0efe35bcf49455ca62335d3e3b4c0e599ed985c4ee1889568 ;;
        darwin-x64) f=goose-x86_64-apple-darwin.tar.gz; sha=431ab2fd814a02ea1d238618689edf884691c5e781766d627e5695f0f7bb8312 ;;
        linux-arm64) f=goose-aarch64-unknown-linux-gnu.tar.gz; sha=a07eded07570c758fa02942dadbdb86a2496c9361fad800a51eeae352fe657e3 ;;
        linux-x64) f=goose-x86_64-unknown-linux-gnu.tar.gz; sha=a0a1f491f9adf74ed78ba81c0b75465aac3d7ff41dade4ff38c818336ad36b00 ;;
    esac
    fetch "https://github.com/block/goose/releases/download/v1.64.0/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" ./goose
    chmod +x "$PREFIX/bin/goose"
}

install_opencode() {
    [ "$plat" = win32-x64 ] && { win_install opencode https://github.com/sst/opencode/releases/download/v2.7.0/opencode-windows-x64-baseline.zip 1f908035437f885563af1c1613b9f23d6bb88b10ce758acf3b1bc6666700b469 opencode.exe; return; }
    case "$plat" in
        darwin-arm64) f=opencode-darwin-arm64.zip; sha=241b846a3008c6b5ca091f50d9cedcfcebd21b298d51e9b83c451bb2821a055c ;;
        darwin-x64) f=opencode-darwin-x64-baseline.zip; sha=9bcce90660ab5f1e95e255d6f4fb7c4eaabfbd521fedd701e72d24b6bfa5c2bd ;;
        linux-arm64) f=opencode-linux-arm64.tar.gz; sha=15ed34ebf68256a86b808ccbd99d32e9ab654186487c06d8199acb662edb498a ;;
        linux-x64) f=opencode-linux-x64-baseline.tar.gz; sha=da3079ad0a80fa2c4c751ac5a14e1d6f7877f2529cbc417a039fe563e7171c60 ;;
    esac
    fetch "https://github.com/sst/opencode/releases/download/v2.7.0/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install codewhale https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.6/codewhale-windows-x64.exe 4ac36d357a3d1eea2f6aff76c82ebcc131f41332b8775e82dec4ea3f9d5efa1e; return; }
    case "$plat" in
        darwin-arm64) f=codewhale-macos-arm64; sha=b685da59cb9c5619e5f2c339e3c76ea2500f42db1943b1329d8892c71fc12795 ;;
        darwin-x64) f=codewhale-macos-x64; sha=3d6fc863553bc08e2ee498187be651c0b44a897458bedb7f39d8bfcdc57da720 ;;
        linux-arm64) f=codewhale-linux-arm64; sha=ad7e19e1668f8953dea1b8ea4aeec811b823a1d3d2136aa1cab9e30919b10ff1 ;;
        linux-x64) f=codewhale-linux-x64; sha=f36d4e2d3812c89e74634754a62f173df7cbbfda19a88aea21d6d58ce006d3fd ;;
    esac
    fetch "https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.6/$f" "$dl/$f" "$sha"
    rm -f "$PREFIX/bin/codewhale"
    cat "$dl/$f" > "$PREFIX/bin/codewhale"
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/codewhale"
}

# The standard build (the release also has a smaller `zerostack-lite`).
install_zerostack() {
    case "$plat" in
        darwin-arm64) f=zerostack-aarch64-apple-darwin.tar.gz; sha=3e4a88573d5a2202ff0a01555e9088c0fa6efe349b6c72c4b1378c0d16426551 ;;
        darwin-x64) f=zerostack-x86_64-apple-darwin.tar.gz; sha=716d6ebc406dc2e0599e05acf9a2dced6367940eaec05b1b1b7612af2bb962ff ;;
        linux-arm64) f=zerostack-aarch64-unknown-linux-gnu.tar.gz; sha=7745a97739960b0bce72379a5a016fa5447863c240574c2a7dff83cfa88c076f ;;
        linux-x64) f=zerostack-x86_64-unknown-linux-gnu.tar.gz; sha=6cf357984ae5b42d05ef991814e31c31b93b4f8fadda76a511a0a3ee30e7560a ;;
    esac
    fetch "https://github.com/gi-dellav/zerostack/releases/download/v1.8.7/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" zerostack
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/zerostack"
}

install_hax() {
    case "$plat" in
        darwin-arm64) f=hax-0.8.0-macos-arm64.tar.gz; sha=46b3850d4390e4533991c5dd1a6c9c9b0f9a0c56be9c626bd0d4556e953f9ecc ;;
        linux-arm64) f=hax-0.8.0-linux-aarch64.tar.gz; sha=423b7cf91f7ec82dc41d44bde0778a62aad182bce6b634b3f60d474586f0a087 ;;
        linux-x64) f=hax-0.8.0-linux-x86_64.tar.gz; sha=fd8a2f234a92715f872e977abfc5a17bfc9a7b07c7125bd3aa7d7c6208f012e4 ;;
        *) echo "warning: hax 0.8.0 has no $plat build; skipping it" >&2; return 0 ;;
    esac
    fetch "https://github.com/OleksandrChekhovskyi/hax/releases/download/v0.8.0/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" hax
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/hax"
}

install_jcode() {
    [ "$plat" = win32-x64 ] && { win_install jcode https://github.com/1jehuang/jcode/releases/download/v1.12.0/jcode-windows-x86_64.exe 720f537ff0061a99f62a7ffe744adeb71f1dff0ff98c0bf1462b0bc4562780c9; return; }
    case "$plat" in
        darwin-arm64) f=jcode-macos-aarch64.tar.gz; sha=0ee295170a89f360545a2f9a1739d998ee15b961e8194d2cdc9c26e25c53f72f ;;
        darwin-x64) f=jcode-macos-x86_64.tar.gz; sha=8ced039416761bf68ae978d6331644d9c591cec2066b16be73e9f7119dc71723 ;;
        linux-arm64) f=jcode-linux-aarch64.tar.gz; sha=d0d1c5ad8aaac87e3827af256b274660895ebfa22010d01f45d39e151528bf19 ;;
        linux-x64) f=jcode-linux-x86_64.tar.gz; sha=eef849b09705cf414eb81b6ebda7458caa5500c48113cda91393c6e053f4dc3c ;;
    esac
    fetch "https://github.com/1jehuang/jcode/releases/download/v1.12.0/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install omp https://github.com/can1357/oh-my-pi/releases/download/v19.9.1/omp-windows-x64.exe 5321ed6bc0b3b83a5ee5bbc5fe780cfdbad949507b4f4561856731db1f6e8877; return; }
    case "$plat" in
        darwin-arm64) f=omp-darwin-arm64; sha=a4653c878286426d75613f17f7892c5012c99b59ff10eed4fb3712443b6a0a7f ;;
        darwin-x64) f=omp-darwin-x64; sha=bf664885052c0990e4ef745e8f2a754915c9f39a47ed46c7bff77cbc8f2b50b3 ;;
        linux-arm64) f=omp-linux-arm64; sha=6ad67c90cc729bf432d5d9242c2d217c026f56b1929c85dedddc5e66221ebb86 ;;
        linux-x64) f=omp-linux-x64; sha=5a6c34dd6c44b823592db6e1d01814e6faa1350ca3789dbe800abf4ff6ea6e46 ;;
    esac
    fetch "https://github.com/can1357/oh-my-pi/releases/download/v19.9.1/$f" "$dl/$f" "$sha"
    rm -f "$PREFIX/bin/omp"
    cat "$dl/$f" > "$PREFIX/bin/omp"
    rm -f "$dl/$f"
    chmod +x "$PREFIX/bin/omp"
}

# Open Interpreter is a Codex fork and keeps Codex's asset names.
install_interpreter() {
    [ "$plat" = win32-x64 ] && { win_install interpreter https://github.com/openinterpreter/openinterpreter/releases/download/rust-v0.0.71/codex-x86_64-pc-windows-msvc.exe f08c3c07a7217d6eb6192b9d8f215401e9de2a47323dba2c97e8a685db219411; return; }
    case "$plat" in
        darwin-arm64) t=aarch64-apple-darwin; sha=1c5dcc6fc5cf5296f8629ddc3b40daa1b5c39aab5e09f5df5e6116930ad83327 ;;
        darwin-x64) t=x86_64-apple-darwin; sha=bbc6171934733df014faf936e261666d1b8e265e0f428eb13fdf1fd805cca60e ;;
        linux-arm64) t=aarch64-unknown-linux-musl; sha=a2b00022cefa5bc38d89f1659c7c0d6367060bf7ca8ef69ea958a02101ff987a ;;
        linux-x64) t=x86_64-unknown-linux-musl; sha=f62b13602af408ae45f244552ee1038001fc14c25e6cb81851c13bd86f372224 ;;
    esac
    f=codex-$t.tar.gz
    fetch "https://github.com/openinterpreter/openinterpreter/releases/download/rust-v0.0.71/$f" "$dl/$f" "$sha"
    mkdir -p "$dl/interpreter" && tar -xzf "$dl/$f" -C "$dl/interpreter"
    rm -f "$PREFIX/bin/interpreter"
    cat "$dl/interpreter/codex-$t" > "$PREFIX/bin/interpreter"
    rm -rf "$dl/$f" "$dl/interpreter"
    chmod +x "$PREFIX/bin/interpreter"
}

# fx ships a tarball per platform with its own .sha256 next to it.
install_fx() {
    case "$plat" in
        darwin-arm64) f=fx-macos-aarch64.tar.gz; sha=a1f799cb78d43198de20aa1eca492fdbcc9a291dbfa24b2a183a2f80fa81d3eb ;;
        darwin-x64) f=fx-macos-x86_64.tar.gz; sha=5b839e25648152e8d434f834e93652a48e1c6ab0dd8be6ee838b6212f7097997 ;;
        linux-arm64) f=fx-linux-aarch64.tar.gz; sha=4577b9ee7bdd052a4ff77301b7205ddf39fad1ad7060a1535e9a9b18ef015bfa ;;
        linux-x64) f=fx-linux-x86_64.tar.gz; sha=60aed37d851e524c262187e4b7a3403ed6a85581f0dbf735a1f71b01467a22b1 ;;
    esac
    fetch "https://github.com/vercel-labs/fx/releases/download/v0.0.21/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install grok https://x.ai/cli/grok-1.0.122-windows-x86_64.exe 6f6a4f4ecf60f426ebfdc92591b5dbdcb252430b3a52455b986bcfdc29b58d93; return; }
    case "$plat" in
        darwin-arm64) p=macos-aarch64; sha=0a819a8818d0fa17c3bba861eb733e4d92998730af2c786bd9e616bd8501fd39 ;;
        darwin-x64) p=macos-x86_64; sha=0453c9648c78f7a2086efa285fe753661580801bbd5cf315abc6647baf565285 ;;
        linux-arm64) p=linux-aarch64; sha=2c57d898e74b9fb4628ed68cae197c8d7bf791414f3b3e541bb082f454167296 ;;
        linux-x64) p=linux-x86_64; sha=a13cf78925562bfd98517f272675d735f6881b4983ca40862bc89dee8f9e87f3 ;;
    esac
    fetch "https://x.ai/cli/grok-1.0.122-$p" "$dl/grok" "$sha"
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
