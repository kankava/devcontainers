#!/usr/bin/env bash
# Run with: devcontainer features test --features cpp --base-image <image>
set -e

source dev-container-features-test-lib

for tool in gcc g++ clang clang++ clangd clang-format clang-tidy ld.lld gdb lldb cmake ninja make pkg-config bear ccache valgrind; do
    check "${tool}" "${tool}" --version
done
check "man pages" man -w 3 printf
check "lldb-dap" bash -c 'lldb-dap --help | grep -qi "usage"'

cd "$(mktemp -d)"
cat > hello.c << 'EOF'
#include <stdio.h>

int main(void) {
    printf("hello\n");
    return 0;
}
EOF
mkdir proj
cat > proj/hello.cpp << 'EOF'
#include <format>
#include <iostream>
#include <ranges>
#include <vector>

int main() {
    std::vector<int> v{1, 2, 3};
    int sum = 0;
    for (int x : v | std::views::transform([](int x) { return x * x; })) {
        sum += x;
    }
    std::cout << std::format("hello {}\n", sum);
}
EOF
cat > proj/CMakeLists.txt << 'EOF'
cmake_minimum_required(VERSION 3.20)
project(hello CXX)
set(CMAKE_CXX_STANDARD 20)
add_executable(hello hello.cpp)
EOF

check "gcc builds C" bash -c 'gcc -std=c17 -Wall -Werror hello.c -o c-gcc && ./c-gcc | grep -qx hello'
check "clang builds C" bash -c 'clang -std=c17 -Wall -Werror hello.c -o c-clang && ./c-clang | grep -qx hello'
check "g++ builds C++20" bash -c 'g++ -std=c++20 proj/hello.cpp -o cpp-gcc && ./cpp-gcc | grep -qx "hello 14"'
check "clang++ builds C++20" bash -c 'clang++ -std=c++20 proj/hello.cpp -o cpp-clang && ./cpp-clang | grep -qx "hello 14"'
check "lld links" bash -c 'clang -fuse-ld=lld hello.c -o c-lld && ./c-lld | grep -qx hello'
check "cmake + ninja" bash -c 'cmake -S proj -B build -G Ninja -DCMAKE_EXPORT_COMPILE_COMMANDS=ON > /dev/null && cmake --build build > /dev/null && ./build/hello | grep -qx "hello 14"'
check "clangd loads file" clangd --check=proj/hello.cpp --compile-commands-dir=build
check "clang-format" bash -c 'echo "int  main( ){return 0;}" | clang-format | grep -qx "int main() { return 0; }"'
check "clang-tidy" clang-tidy hello.c -- -std=c17
check "bear" bash -c 'bear -- gcc -c hello.c -o hello.o && grep -q hello.c compile_commands.json'
check "address sanitizer" bash -c 'printf "#include <stdlib.h>\nint main(void) { int *p = malloc(4); p[1] = 0; free(p); return 0; }\n" > oob.c && clang -fsanitize=address,undefined -g oob.c -o oob && { ./oob 2> oob.err || true; } && grep -q heap-buffer-overflow oob.err'
check "leak sanitizer (needs ptrace)" bash -c 'printf "#include <stdlib.h>\nvoid *p;\nint main(void) { p = malloc(16); p = 0; return 0; }\n" > leak.c && clang -fsanitize=address -g leak.c -o leak && { ./leak 2> leak.err || true; } && grep -q "detected memory leaks" leak.err'
check "gdb runs program" bash -c 'gdb -batch -ex run ./c-gcc 2>&1 | grep -qx hello'
check "lldb runs program" bash -c 'lldb --batch -o run ./c-gcc 2>&1 | grep -q "exited with status = 0"'
cat > par.cpp << 'EOF'
#include <algorithm>
#include <atomic>
#include <execution>
#include <thread>
#include <vector>

// Succeeds only if std::execution::par uses more than one thread
int main() {
    std::vector<int> v(64);
    std::atomic<bool> other{false};
    auto main_thread = std::this_thread::get_id();
    std::for_each(std::execution::par, v.begin(), v.end(), [&](int &) {
        std::this_thread::sleep_for(std::chrono::milliseconds(5));
        if (std::this_thread::get_id() != main_thread) other = true;
    });
    return other ? 0 : 1;
}
EOF
cat > omp.c << 'EOF'
#include <omp.h>

int main(void) {
    int sum = 0;
    int threads = 0;
#pragma omp parallel num_threads(4) reduction(+ : sum)
    {
#pragma omp single
        threads = omp_get_num_threads();
        sum += 1;
    }
    return threads == 4 && sum == 4 ? 0 : 1;
}
EOF
for cxx in g++ clang++; do
    check "parallel algorithms on TBB with ${cxx}" bash -c "${cxx} -std=c++20 par.cpp -ltbb -o par && ./par"
done
for cc in gcc clang; do
    check "OpenMP with ${cc}" bash -c "${cc} -fopenmp omp.c -o omp && ./omp"
done
check "valgrind" valgrind --error-exitcode=1 --leak-check=full -q ./c-gcc

# The container settings from devcontainer-feature.json, which devcontainer tools apply
check "seccomp=unconfined" grep -qE '^Seccomp:\s+0$' /proc/self/status
check "SYS_PTRACE capability" bash -c '(( 0x$(sed -n "s/^CapBnd:\s*//p" /proc/self/status) >> 19 & 1 ))' # CAP_SYS_PTRACE is bit 19
# Attaching to a process that isn't the debugger's child needs SYS_PTRACE when the host restricts
# ptrace (ptrace_scope 1, a common default), and root for the capability to apply
check "gdb attaches to a running process" bash -c '
    sleep 60 &
    pid=$!
    root=()
    [[ "$(id -u)" == 0 ]] || root=(sudo -n)
    out="$("${root[@]}" gdb -batch -p "${pid}" -ex "info inferiors" 2>&1)"
    kill "${pid}"
    grep -qE "^\* +1 +process ${pid} " <<< "${out}"' # info inferiors shows <null> when attaching failed

reportResults
