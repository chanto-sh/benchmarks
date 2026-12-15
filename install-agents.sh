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
    uv tool install --force --python 3.12 mini-swe-agent==2.4.6 --with litellm==1.113.4
    uv tool install --force --python 3.12 mistral-vibe==3.2.3
}

# Standalone binaries, each pinned by version and SHA-256:
#   Chanto 0.1.29 (checksums from the release's signed SHA256SUMS);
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

CHANTO_VERSION=0.1.29

install_chanto() {
    [ "$plat" = win32-x64 ] && { win_install chanto "https://github.com/chanto-sh/chanto/releases/download/v$CHANTO_VERSION/chanto-v$CHANTO_VERSION-x86_64-pc-windows-msvc.zip" d51004b7ce5280ee813a598e213bfcd96933643ad698e2fdca2ffdc5e9b21002 chanto.exe; return; }
    case "$plat" in
        darwin-arm64) t=aarch64-apple-darwin; sha=e91077226053b8b797066254ac0ea434efed0f1de373e309980599b6cd894599 ;;
        darwin-x64) t=x86_64-apple-darwin; sha=da4dddc920fe829284f59caa438d33c83bc37321a72ac1e85515595a29cccc40 ;;
        linux-arm64) t=aarch64-unknown-linux-musl; sha=75b4c46b984f50502ebc53d0593aae549d5b6e7d79e7e6e0aee99124a8775c0e ;;
        linux-x64) t=x86_64-unknown-linux-musl; sha=4f8cdd9c872f9857619fb4a76396bdf2740d412af189725b1697ffb24169a37c ;;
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
    [ "$plat" = win32-x64 ] && { win_install goose https://github.com/block/goose/releases/download/v1.63.0/goose-x86_64-pc-windows-msvc.zip 240be9523efb0ff7464435117fe97d96858ef52731aa6b96e81c50bb61809a3f goose.exe; return; }
    case "$plat" in
        darwin-arm64) f=goose-aarch64-apple-darwin.tar.gz; sha=853313024acb9430620321b9df012bb4de7fd11d62614e1b95012a86fe5563ca ;;
        darwin-x64) f=goose-x86_64-apple-darwin.tar.gz; sha=6219342e264140578505d8d7e4758ed310bb1a2dcd4fea8023e445ac242a05f5 ;;
        linux-arm64) f=goose-aarch64-unknown-linux-gnu.tar.gz; sha=7b86555205552bd91c17d5e27c57adff5b4202b88194a177500ab57c5d363958 ;;
        linux-x64) f=goose-x86_64-unknown-linux-gnu.tar.gz; sha=8d193e48ebb5deb9fe8f1f151b49127d04c7cfa8d174beb9084ab0c7e7f0842e ;;
    esac
    fetch "https://github.com/block/goose/releases/download/v1.63.0/$f" "$dl/$f" "$sha"
    tar -xzf "$dl/$f" -C "$PREFIX/bin" ./goose
    chmod +x "$PREFIX/bin/goose"
}

install_opencode() {
    [ "$plat" = win32-x64 ] && { win_install opencode https://github.com/sst/opencode/releases/download/v2.5.1/opencode-windows-x64-baseline.zip 7549fd91f1acc23178238ff41863ebfd9f6d749f970cba26344e85271d4fd4f9 opencode.exe; return; }
    case "$plat" in
        darwin-arm64) f=opencode-darwin-arm64.zip; sha=f24bb17c7176a9064827b5098d953583aed4df89b01432ae99abfe3e6068e5ca ;;
        darwin-x64) f=opencode-darwin-x64-baseline.zip; sha=7229c7d222331360dd647ec8adb158866a53f7ee8918dfecff12e72f1ca4b437 ;;
        linux-arm64) f=opencode-linux-arm64.tar.gz; sha=6afc1b953127381518082622e338aec53d4f11f4840d99c3123e3b8845f23372 ;;
        linux-x64) f=opencode-linux-x64-baseline.tar.gz; sha=44fb9fb3de611c98ea42a1f5b5fc016952044f69afafd392b86f867b64291def ;;
    esac
    fetch "https://github.com/sst/opencode/releases/download/v2.5.1/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install jcode https://github.com/1jehuang/jcode/releases/download/v1.8.0/jcode-windows-x86_64.exe 281edb48ed564b2a2552664e6899c8393ed49b46420bc4046c71bde52eaccd79; return; }
    case "$plat" in
        darwin-arm64) f=jcode-macos-aarch64.tar.gz; sha=d68b6567605e5cd00991ba5368185fccabcf9b1674ccaac0d51f7753b843f6a8 ;;
        darwin-x64) f=jcode-macos-x86_64.tar.gz; sha=4a505a0eea5810cd27558b24df078df7078ffbed8885d3cd0e99ab4262a09a6b ;;
        linux-arm64) f=jcode-linux-aarch64.tar.gz; sha=e5ba173da29a2c0994d6a785363b84810975ac65480962e173ad9d983bc39332 ;;
        linux-x64) f=jcode-linux-x86_64.tar.gz; sha=ae331d2f071e08ec1fc00423756c6523cf7c85a9c57f022025e7a813e2954042 ;;
    esac
    fetch "https://github.com/1jehuang/jcode/releases/download/v1.8.0/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install omp https://github.com/can1357/oh-my-pi/releases/download/v19.6.1/omp-windows-x64.exe 1404178962e67a778da5cbb4d83a4cae92e1e5cd56214caac8cd853fc1435107; return; }
    case "$plat" in
        darwin-arm64) f=omp-darwin-arm64; sha=3c29857a594fd5ebbc56520ca95e6d3ee6f2265733b3d557706e7f19e047a190 ;;
        darwin-x64) f=omp-darwin-x64; sha=208a6abe1962e86157afaf136c40056ae4053bbe8b7231c316eee1552c3c6f3e ;;
        linux-arm64) f=omp-linux-arm64; sha=c0c5c4c24bbfb9134e600f4514e52ed91bd5e86d2f45cb225aeac5272dc544a7 ;;
        linux-x64) f=omp-linux-x64; sha=ce184ced5af38482d20be7ae5dabe8080ef175e30c1befe7cd6667887bd255a3 ;;
    esac
    fetch "https://github.com/can1357/oh-my-pi/releases/download/v19.6.1/$f" "$dl/$f" "$sha"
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
        darwin-arm64) f=fx-macos-aarch64.tar.gz; sha=b0a2a869349ddbbefd6d1002e2a80f14ee89ab9e9d4c310a400fbd6a23260b65 ;;
        darwin-x64) f=fx-macos-x86_64.tar.gz; sha=d79075bcc168e15dcb79463dd4b067e1202809f927507f36f980a57962f76ec6 ;;
        linux-arm64) f=fx-linux-aarch64.tar.gz; sha=cbe0e41a57e031d841f333a83ca18acc3dd0a33943ecbe91a428420a6adb72c8 ;;
        linux-x64) f=fx-linux-x86_64.tar.gz; sha=20bd61ac3d0558344d540f114d05088fc9f9f4cfeacfed394e785c9ac5af684a ;;
    esac
    fetch "https://github.com/vercel-labs/fx/releases/download/v0.0.20/$f" "$dl/$f" "$sha"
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
    [ "$plat" = win32-x64 ] && { win_install grok https://x.ai/cli/grok-1.0.112-windows-x86_64.exe 9cd389579967435c9275ce39557fdd8d90bb297cc80e994468b01b5b3f0acb3f; return; }
    case "$plat" in
        darwin-arm64) p=macos-aarch64; sha=ac589c5944722f099731e54e6e8ed13964c87a84440efc97fe7a73105c04dbd0 ;;
        darwin-x64) p=macos-x86_64; sha=7216ae4fbdde3ed0aac383c7857e672d4b2e1e2425b1b41038967cfe5b45d75b ;;
        linux-arm64) p=linux-aarch64; sha=9c6df4f65f27989298260b52bc206404472b2b878b803cf094115fbac07b9d27 ;;
        linux-x64) p=linux-x86_64; sha=ceafd11e39f97a608b7ff467bc7830a4f2102ae5ca2465445f032c12e2233145 ;;
    esac
    fetch "https://x.ai/cli/grok-1.0.112-$p" "$dl/grok" "$sha"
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
