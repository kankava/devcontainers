
# C and C++ (cpp)

GCC and Clang with clangd, clang-format, clang-tidy, CMake, Ninja, gdb, lldb and valgrind.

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

Debian's default versions: GCC, Clang/LLVM (with clangd, clang-format, clang-tidy, lld, lldb and the sanitizer runtimes), CMake, Ninja, Make, pkg-config, ccache, bear, gdb, valgrind, and the C library and system call man pages (`man 3 printf`).

## clangd and compile_commands.json

clangd needs the project's compile flags:

- CMake: configure with `-DCMAKE_EXPORT_COMPILE_COMMANDS=ON`. clangd finds `build/compile_commands.json` on its own.
- Make or other build systems: run the build once through bear, e.g. `bear -- make`.

## Debugging inside a container

The feature adds two container settings:

- `seccomp=unconfined`: lldb can't launch programs under Docker's default seccomp profile, and gdb can't turn off address randomization.
- `SYS_PTRACE`: needed to attach a debugger to an already running process (`gdb -p`). When the host restricts ptrace (`/proc/sys/kernel/yama/ptrace_scope` is 1, a common default), attaching also needs `sudo`.

Devcontainer tools apply these from the image metadata. With plain `docker run`, pass `--security-opt seccomp=unconfined --cap-add SYS_PTRACE` yourself.

## VS Code

The feature installs the open-source clangd and CodeLLDB extensions rather than Microsoft's C/C++ extension. Other editors use the same clangd and debuggers from the image.


---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/cpp/devcontainer-feature.json).  Add additional notes to a `NOTES.md`._
