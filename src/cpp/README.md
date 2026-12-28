# C and C++ (cpp)

GCC and Clang with clangd, clang-format, clang-tidy, CMake, Ninja, gdb, lldb, valgrind, TBB and OpenMP.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/cpp:1": {}
}
```

## Customizations

### VS Code Extensions

- `llvm-vs-code-extensions.vscode-clangd`
- `vadimcn.vscode-lldb`

## What's installed

Debian's packages, in the versions of its current release (Debian 13):

- GCC 14 (`build-essential`) and Clang 19, with lld (a faster linker) and Clang's sanitizer runtimes
- clangd (language server), clang-format and clang-tidy
- CMake 3.31, Ninja, Make, pkg-config, ccache, and bear (writes `compile_commands.json` for Make projects)
- gdb 16, lldb 19 and valgrind
- TBB, and OpenMP for both compilers, see [Parallel programs](#parallel-programs)
- the C library and system call man pages (`man 3 printf`), and `man` to read them

## Versions

There's no version option: the feature installs Debian's own packages, one default version of each per Debian release. An image's patch releases bring Debian's fixes and security updates; newer default compilers come with the next Debian release, in a new major version of the image.

Debian also packages other versions, which install next to the defaults. After `sudo apt-get update`, `apt-cache pkgnames | grep -Ex '(gcc|clang)-[0-9]+'` lists them (on Debian 13: GCC 12 to 14, and Clang 17, 18, 19 and 22). Install one, e.g. `sudo apt-get install clang-22`, and pick it per build: `CC=clang-22 CXX=clang++-22`, or `-DCMAKE_C_COMPILER=clang-22 -DCMAKE_CXX_COMPILER=clang++-22` for CMake. Like any package installed in a running container, it's gone when the container is recreated: see [Libraries](#libraries).

## Libraries

Debian packages most C and C++ libraries, e.g. `sudo apt-get update && sudo apt-get install libfmt-dev`; pkg-config and CMake's `find_package` find them. A package installed in a running container is lost when the container is recreated, so install what a project needs when the container is built:

- in `postCreateCommand`: `"postCreateCommand": "sudo apt-get update && sudo apt-get install -y libfmt-dev"`
- or in the project's own Dockerfile, `FROM` this image, used through `build.dockerfile` in `devcontainer.json`

CMake's `FetchContent` works as usual, for libraries built from source with the project.

## Parallel programs

- C++'s parallel algorithms (`std::execution::par`) run on TBB: link with `-ltbb`, or in CMake `find_package(TBB)` and `TBB::tbb`. The same library has TBB's own API (`tbb::parallel_for`, …).
- OpenMP: compile with `-fopenmp`, with GCC or Clang, or in CMake `find_package(OpenMP)` and `OpenMP::OpenMP_CXX`. `OMP_NUM_THREADS` sets the number of threads.

## clangd and compile_commands.json

clangd needs the project's compile flags:

- CMake: configure with `-DCMAKE_EXPORT_COMPILE_COMMANDS=ON`. clangd finds `build/compile_commands.json` on its own.
- Make or other build systems: run the build once through bear, e.g. `bear -- make`.

## Debugging inside a container

The feature adds two container settings:

- `seccomp=unconfined`: lldb can't launch programs under Docker's default seccomp profile, and gdb can't turn off address randomization.
- `SYS_PTRACE`: needed to attach a debugger to an already running process (`gdb -p`). When the host restricts ptrace (`/proc/sys/kernel/yama/ptrace_scope` is 1, a common default), attaching also needs `sudo`.

Devcontainer tools apply these from the image metadata. With plain `docker run`, pass `--security-opt seccomp=unconfined --cap-add SYS_PTRACE` yourself.

## Editors

clangd, clang-format and clang-tidy are on `PATH`, so any editor's language server client finds them. clangd follows the project's `.clang-format` and `.clang-tidy`.

Editors debug through the Debug Adapter Protocol: gdb has an adapter built in (`gdb -i dap`), and lldb's is `lldb-dap`, the name editors expect (Debian names it after its LLVM version, `lldb-dap-19`, and the feature adds the plain name).

In VS Code, the feature installs the open-source clangd and CodeLLDB extensions rather than Microsoft's C/C++ extension. CodeLLDB brings its own lldb.

## Not included

- package managers (vcpkg, Conan): use Debian's packages or CMake's `FetchContent`, see [Libraries](#libraries)
- compilers newer than Debian's, and cross-compilers
- analyzers other than clang-tidy, such as cppcheck and include-what-you-use (`sudo apt-get install cppcheck iwyu`)
- Microsoft's C/C++ extension for VS Code

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/cpp/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
