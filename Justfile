set positional-arguments

app_url := 'https://git.nin0.dev/nin0/VendroidEnhanced.git'
app_revision := '824895387f3d6b916fd056d4d854a52e8471c24d'
enhancements_url := 'https://git.nin0.dev/VendroidEnhanced/vendroidEnhancements.git'
enhancements_revision := 'c523a41b3fa160b00c0680a7aacf77ea10b0eb7f'
material_url := 'https://git.nin0.dev/VendroidEnhanced/materialYou.git'
material_revision := '0f419e9943a148de2ef20b676331827cf5ac0132'
assembly := 'https://git.nin0.dev/VendroidEnhanced/plugin.git 3741bd8c7e19b3940cf3709271115bfc6d48c853'
vencord := 'https://github.com/Vendicated/Vencord.git 5ef41e5ad6b2a43dd0e29f5a7bc9e2e6cf83bde2'

default: debug
debug: (build "debug")
release: (build "release") sign

[private]
checkout directory url revision series="":
    #!/usr/bin/env bash
    set -eu
    shopt -s nullglob
    git init -q "$1"
    git -C "$1" remote add origin "$2"
    git -C "$1" fetch -q --depth=1 origin "$3"
    git -C "$1" checkout -q --detach FETCH_HEAD
    if [[ -n $4 ]]; then
      patches=("$PWD/patches/$4/"*.patch)
      if (( ${#patches[@]} )); then
        git -C "$1" -c user.name=Turrim -c user.email=patches@turrim.invalid -c commit.gpgsign=false am "${patches[@]}"
      fi
    fi

build variant:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s nullglob
    [[ $1 == debug || $1 == release ]]
    unset TURRIM_KEYSTORE TURRIM_KEY_ALIAS TURRIM_STORE_PASSWORD TURRIM_KEY_PASSWORD TURRIM_KEYSTORE_BASE64
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    just checkout "$work/app" {{app_url}} {{app_revision}} VendroidEnhanced
    just checkout "$work/assembly" {{assembly}}
    git -C "$work/assembly" submodule update --init --depth=1 -- plugins/vendroidSheets
    just checkout "$work/vencord" {{vencord}}

    plugins="$work/vencord/src/plugins"
    just checkout "$plugins/materialYou" {{material_url}} {{material_revision}} materialYou
    just checkout "$plugins/vendroidEnhancements" {{enhancements_url}} {{enhancements_revision}} vendroidEnhancements
    mkdir "$plugins/vendroidSheets"
    git -C "$work/assembly/plugins/vendroidSheets" archive HEAD | tar -x -C "$plugins/vendroidSheets"
    awk 'NF && $1 !~ /^#/ { print $1 }' "$work/assembly/blacklisted-plugins.txt" > "$work/excluded"
    while read -r plugin; do
      [[ $plugin =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]]
      rm -rf -- "$plugins/$plugin"
    done < "$work/excluded"
    (cd "$work/vencord" && pnpm install --frozen-lockfile && pnpm buildWeb --skip-extension)

    bundle=assets/vendroid-bundles/vencord
    mkdir -p "$work/$bundle" build
    cp "$work/vencord/dist/"browser.{js,css,js.LEGAL.txt} "$work/$bundle/"
    android build "$work/app?:app@$1" -- "-PvendroidBundlesDir=$work/assets"
    apks=("$work/app/app/build/outputs/apk/$1/"*.apk)
    [[ ${#apks[@]} == 1 ]]
    unzip -Z1 "${apks[0]}" | awk '/^lib\/|^assets\/vendroid-bundles\/equicord\// { bad = 1 } END { exit bad }'
    for asset in "$work/$bundle/"*; do
      unzip -p "${apks[0]}" "$bundle/${asset##*/}" | cmp "$asset"
    done
    mv -- "${apks[0]}" "build/turrim-${apks[0]##*/app-}"

sign:
    #!/usr/bin/env bash
    set -euo pipefail
    work=$(mktemp -d build/.sign.XXXXXX)
    trap 'rm -rf -- "$work"' EXIT
    if [[ -n ${TURRIM_KEYSTORE_BASE64:-} ]]; then
      (umask 077; printf '%s' "$TURRIM_KEYSTORE_BASE64" | base64 --decode > "$work/key")
      TURRIM_KEYSTORE="$work/key"
      unset TURRIM_KEYSTORE_BASE64
    fi
    sdk=${ANDROID_HOME:-$(android info sdk)}
    signer=$(find "$sdk/build-tools" -name apksigner | sort -V | tail -1)
    args=()
    [[ ! -v TURRIM_STORE_PASSWORD ]] || args+=(--ks-pass env:TURRIM_STORE_PASSWORD)
    [[ ! -v TURRIM_KEY_PASSWORD ]] || args+=(--key-pass env:TURRIM_KEY_PASSWORD)
    "$signer" sign --ks "${TURRIM_KEYSTORE:?}" --ks-key-alias "${TURRIM_KEY_ALIAS:?}" "${args[@]}" --out "$work/signed.apk" build/turrim-release-unsigned.apk
    "$signer" verify "$work/signed.apk"
    mv -- "$work/signed.apk" build/turrim-release.apk

rebase series revision:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s nullglob
    case "$1" in
      VendroidEnhanced) url={{app_url}}; base={{app_revision}}; pin=app_revision ;;
      vendroidEnhancements) url={{enhancements_url}}; base={{enhancements_revision}}; pin=enhancements_revision ;;
      materialYou) url={{material_url}}; base={{material_revision}}; pin=material_revision ;;
      *) exit 2 ;;
    esac
    revision=${2,,}
    [[ $revision =~ ^[a-fA-F0-9]{40}$ ]]
    mkdir -p .work
    checkout=.work/rebase-$1
    mkdir "$checkout"
    just checkout "$checkout" "$url" "$base" "$1"
    git -C "$checkout" fetch -q --depth=1 origin "$revision"
    git -C "$checkout" checkout -q --detach FETCH_HEAD
    git -C "$checkout" config user.name "$(git config user.name || printf Turrim)"
    git -C "$checkout" config user.email "$(git config user.email || printf patches@turrim.invalid)"
    printf '%s\n' "$base" "$revision" "$pin" > "$checkout/.git/turrim-replay"
    mkdir "$checkout/.git/turrim-patches"
    patches=("$PWD"/patches/$1/*.patch)
    if (( ${#patches[@]} )); then cp "${patches[@]}" "$checkout/.git/turrim-patches"; fi
    if (( ${#patches[@]} )) && ! git -C "$checkout" am --3way "${patches[@]}"; then
      printf 'Finish the Git replay in %s\n' "$checkout" >&2
      exit 1
    fi
    touch "$checkout/.git/turrim-replayed"
    just export-patches "$1"

export-patches series:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ $1 =~ ^[A-Za-z]+$ ]]
    exec 9>.work/export.lock
    flock 9
    checkout=.work/rebase-$1
    [[ ! -d "$checkout/.git/rebase-apply" && -z $(git -C "$checkout" status --porcelain) ]]
    mapfile -t revisions < "$checkout/.git/turrim-replay"
    pin=${revisions[2]}
    git -C "$checkout" merge-base --is-ancestor "${revisions[1]}" HEAD
    [[ -f "$checkout/.git/turrim-replayed" || $(git -C "$checkout" rev-parse HEAD) != "${revisions[1]}" ]]
    grep -Fxq "$pin := '${revisions[0]}'" Justfile
    if [[ -d patches/$1 ]]; then diff -qr "$checkout/.git/turrim-patches" "patches/$1"; fi
    staged=$(mktemp -d .work/export.XXXXXX)
    git -C "$checkout" format-patch --no-signature -o "$PWD/$staged/patches" "${revisions[1]}..HEAD"
    mkdir -p "$staged/patches"
    sed "s/^$pin := '${revisions[0]}'$/$pin := '${revisions[1]}'/" Justfile > "$staged/Justfile"
    [[ ! -d patches/$1 ]] || mv "patches/$1" "$staged/original"
    if ! mv "$staged/patches" patches/$1 || ! mv "$staged/Justfile" Justfile; then
      [[ ! -d patches/$1 ]] || mv "patches/$1" "$staged/patches"
      [[ ! -d "$staged/original" ]] || mv "$staged/original" "patches/$1"
      exit 1
    fi
    rm -rf -- "$staged" "$checkout"
