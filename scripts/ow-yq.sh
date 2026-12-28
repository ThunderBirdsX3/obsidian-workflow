#!/usr/bin/env bash
# Source it (`. scripts/ow-yq.sh`) to get a mikefarah yq on PATH. None installed ⇒
# downloads the pinned release into the user cache and verifies its sha256.
# No prompt, no sudo. Returns 1 (never exits) when it cannot provide yq.
# Works in bash and zsh. Bumping the version means bumping all six checksums
# (asset "digest" from api.github.com/repos/mikefarah/yq/releases).

OW_YQ_VERSION=v4.55.1

ow_yq() {
  local os arch ext="" sha dir bin tmp got url
  # Debian/Ubuntu `apt install yq` is a different tool (a jq wrapper), so check the flavor.
  case "$(yq --version 2>/dev/null)" in *mikefarah*) return 0 ;; esac

  case "$(uname -s)" in
    Darwin) os=darwin ;;
    Linux) os=linux ;;
    MINGW*|MSYS*|CYGWIN*) os=windows; ext=.exe ;;
    *) os=unknown ;;
  esac
  case "$(uname -m)" in
    x86_64|amd64) arch=amd64 ;;
    arm64|aarch64) arch=arm64 ;;
    *) arch=unknown ;;
  esac
  case "${os}_${arch}" in
    darwin_amd64)  sha=112156510d0b78a31ed1a6dc7277bf6c7e7b8914a5792e6df3864614e2947a4d ;;
    darwin_arm64)  sha=62907c8dd0e5b1679716271c7f9b1e21f09678f0a2d3b02cbad27d86b3189c13 ;;
    linux_amd64)   sha=6e92be74575f4a03255b0aff9f7fcba37071a26c955387d4f62ca21ed4e190e9 ;;
    linux_arm64)   sha=69d0349df0e6b6bcedc7261d4672c09169505fbbbce277e4a20dcec8ee7580e9 ;;
    windows_amd64) sha=a9d709afb70d6ac5dc1a4e710560158c856b62041ca2759aa7fdb2b1f8929878 ;;
    windows_arm64) sha=61df85a6fb61fbd44fd3f73032463ebbdbe9ba630e46ab46bd0820b82ef6d1a7 ;;
    *) echo "ow: no yq build for $(uname -s)/$(uname -m) — install mikefarah/yq by hand" >&2; return 1 ;;
  esac

  dir="${XDG_CACHE_HOME:-${HOME:-}/.cache}/ow/yq-$OW_YQ_VERSION"
  bin="$dir/yq$ext"
  if [ ! -x "$bin" ]; then
    url="https://github.com/mikefarah/yq/releases/download/$OW_YQ_VERSION/yq_${os}_${arch}${ext}"
    echo "ow: yq not found — downloading $OW_YQ_VERSION to $bin" >&2
    mkdir -p "$dir" && tmp="$(mktemp "$dir/dl.XXXXXX")" || return 1
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL --retry 2 -o "$tmp" "$url"
    else
      wget -qO "$tmp" "$url"
    fi || { rm -f "$tmp"; echo "ow: download failed: $url" >&2; return 1; }
    if command -v sha256sum >/dev/null 2>&1; then got="$(sha256sum "$tmp")"; else got="$(shasum -a 256 "$tmp")"; fi
    [ "${got%% *}" = "$sha" ] || { rm -f "$tmp"; echo "ow: yq checksum mismatch — not installed: $url" >&2; return 1; }
    chmod +x "$tmp" && mv -f "$tmp" "$bin" || return 1
  fi
  PATH="$dir:$PATH"
  export PATH
}

ow_yq
