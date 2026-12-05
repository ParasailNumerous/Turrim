# Turrim

VendroidEnhanced with patches and updates. Unstable, and possibly abandonware.

## Install

Download from [GitHub Releases].

## Build

Prerequisites

- [Git]
- [just]
- [Node.js]
- [pnpm]
- [JDK 21]
- [Android CLI]

Install Android 17 SDK and build tools:
```shell
android sdk install platforms/android-37.0 build-tools/37.0.0
```

Then build:

```shell
just
```

## Rebase patches

Run the `rebase` command using just, passing the component name and commit SHA from upstream. For example:

```shell
just rebase materialYou 0f419e9943a148de2ef20b676331827cf5ac0132
```

If the command reports a conflict, navigate into the mentioned directory and resolve them using rebase commands.

After the rebase is finished, run to update the component pin and patches.

```shell
just export-patches <component>
```

To cancel a rebase, run `git am --abort`. You can clean up the artifacts under `.work/` if wanted.

## Versioning

APK version is the upstream version followed by a revision, matching [Vanadium's versioning approach]. 

The versionCode is `upstream versionCode * 100 + revision`.

## License

Licensed under [GPL-3.0]

[GitHub Releases]: https://github.com/ParasailNumerous/Turrim/releases
[Git]: https://git-scm.com/downloads/
[Node.js]: https://nodejs.org/en/download
[pnpm]: https://pnpm.io/installation
[JDK 21]: https://adoptium.net/temurin/releases/?version=21
[Android CLI]: https://developer.android.com/tools/agents/android-cli/install
[just]: https://github.com/casey/just
[upstream pins]: scripts/sources.sh
[Material You patches]: patches/materialYou/
[Vanadium's versioning approach]: https://github.com/GrapheneOS/Vanadium/blob/5e0db42336624b5bd95c3f1985c9dc722c528543/patches/0016-Support-for-extended-version-name-and-increments.patch
[GPL-3.0]: LICENSE
[VendroidEnhanced]: https://git.nin0.dev/nin0/VendroidEnhanced
