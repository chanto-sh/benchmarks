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
    uv tool install --force --python 3.12 mini-swe-agent==3.1.0 --with litellm==1.115.1
    uv tool install --force --python 3.12 mistral-vibe==3.2.9
}

# Standalone binaries, each pinned by version and SHA-256:
#   Chanto 0.1.30 (checksums from the release's signed SHA256SUMS);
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

CHANTO_VERSION=0.1.30

install_chanto() {
    [ "$plat" = win32-x64 ] && { win_install chanto "https://github.com/chanto-sh/chanto/releases/download/v$CHANTO_VERSION/chanto-v$CHANTO_VERSION-x86_64-pc-windows-msvc.zip" df24d18c432e15b7087a1c71097cfb470c0ab34a9788175c34e27ac6da8305e3 chanto.exe; return; }
    case "$plat" in
        darwin-arm64) t=aarch64-apple-darwin; sha=bb55ee8f5bbe23b3b1e5f4fc133b51c3979aeaf02bada9c9a4578bb2454ce3e8 ;;
        darwin-x64) t=x86_64-apple-darwin; sha=beb48c5fc0abfa070f5c2ac8fb9c006d6354f7bd34e609c0c08754ac0e4ba925 ;;
        linux-arm64) t=aarch64-unknown-linux-musl; sha=96c20190707d410161a65e32f9180bfbd59284c181a136c66a04980a028f1fd0 ;;
        linux-x64) t=x86_64-unknown-linux-musl; sha=47845db5aea559bad619a7062f17a18409d8ad80d12e0d3a60c09d742d96c14b ;;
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
    [ "$plat" = win32-x64 ] && { win_install opencode https://github.com/sst/opencode/releases/download/v2.6.7/opencode-windows-x64-baseline.zip 3c983d26dba540fd984ba5c49af219ac5dc59067ee45ed3b293e500b6dbd3ea6 opencode.exe; return; }
    case "$plat" in
        darwin-arm64) f=opencode-darwin-arm64.zip; sha=d9e33dc8611784f98bfdf290a43fa3cd08c6c3da81e241bea583fe09c728ce51 ;;
        darwin-x64) f=opencode-darwin-x64-baseline.zip; sha=f903b6fc3554c1531b8425da925681b14f29a489ca35858851731ed85d7754f1 ;;
        linux-arm64) f=opencode-linux-arm64.tar.gz; sha=0dfa90d9c80b232d017b6d14432306e47ed491eb9e99efdf2a8c2b4e261ee184 ;;
        linux-x64) f=opencode-linux-x64-baseline.tar.gz; sha=528ca8f31e1260ac12e3a1898227637fec5254fd0286f0b56dbe740b8ba87217 ;;
    esac
    fetch "https://github.com/sst/opencode/releases/download/v2.6.7/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install codewhale https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.5/codewhale-windows-x64.exe 61045c29b3d73ae6be5d847c37bdfef1ab995eb96544016cbb312892563440bc; return; }
    case "$plat" in
        darwin-arm64) f=codewhale-macos-arm64; sha=1cc7c95ba05125a487394830fcfa1d201da273142446a49b8c87be1ce6be0da3 ;;
        darwin-x64) f=codewhale-macos-x64; sha=9156a82aa0077d9a898f403daa8fef62afe731c6eea4f7370a1129ead88a6e7d ;;
        linux-arm64) f=codewhale-linux-arm64; sha=3b65f6dd57e415ce2b5afffde5e9deecbe5954f81fc99465d4b4992241717844 ;;
        linux-x64) f=codewhale-linux-x64; sha=a9ae6909ae9535b9b90352375f63967db8e82d135fc1f45b94d8d93d7425af5d ;;
    esac
    fetch "https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.5/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install omp https://github.com/can1357/oh-my-pi/releases/download/v19.8.15/omp-windows-x64.exe 4103503674124de00921c4c003d446497a62d29d1c918a4d4cdb55012ae43723; return; }
    case "$plat" in
        darwin-arm64) f=omp-darwin-arm64; sha=248c61b5bb3945ded2bfaff37756dbcbd454532b5ccd2150d0c9248c5fe1a19f ;;
        darwin-x64) f=omp-darwin-x64; sha=29d9432bb19aabbf037247552894248057bd0da875f2a98190a38832f34b17ce ;;
        linux-arm64) f=omp-linux-arm64; sha=e5138fbdd53e5c2a2111fe041ee80d3ab764aa31f79322c5c3f5caf97c2cc933 ;;
        linux-x64) f=omp-linux-x64; sha=22128f20eaf1b28b6970877548485120ce33061d40ef842622f4d532785d0b4e ;;
    esac
    fetch "https://github.com/can1357/oh-my-pi/releases/download/v19.8.15/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install grok https://x.ai/cli/grok-1.0.116-windows-x86_64.exe e99f48bc783ee5e0e1f07bb8be2b2501b95f51a877d8b62f21669f4a05940310; return; }
    case "$plat" in
        darwin-arm64) p=macos-aarch64; sha=f9a61bb280d4f9995055986ff31d7f802fd4877d65fd4082e12a98c87d6e080f ;;
        darwin-x64) p=macos-x86_64; sha=c45c677101be90cc6880560342a3bd8de07d7b4672ca94e06f07e08665d8c946 ;;
        linux-arm64) p=linux-aarch64; sha=a6ca2d0d93579b4f035037e791e0c2079929a4c905ce61a6fe037ce82636f07c ;;
        linux-x64) p=linux-x86_64; sha=96b7d436d7405eb8b4da5ad5fd9f97c900b8d63175682aa41db119a5ec1c29c0 ;;
    esac
    fetch "https://x.ai/cli/grok-1.0.116-$p" "$dl/grok" "$sha"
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
