#!/usr/bin/env bash
# Run with: devcontainer features test --features rust --base-image <image>
set -e

source dev-container-features-test-lib

for tool in rustup rustc cargo rustfmt rust-analyzer gdb lldb rust-gdb rust-lldb; do
    check "${tool}" "${tool}" --version
done
check "clippy" cargo clippy --version
check "lldb-dap" bash -c 'lldb-dap --help | grep -qi "usage"'
check "default toolchain is a version" bash -c 'rustup default | grep -Eq "^[0-9]+\.[0-9]+\.[0-9]+-"'
check "rust-src" bash -c 'test -d "$(rustc --print sysroot)/lib/rustlib/src/rust/library"'
check "rustup dir writable" test -w /usr/local/rustup/toolchains
check "cargo dir writable" test -w /usr/local/cargo/bin
# With the container's environment (bash -l), and without it (su -, ssh)
check "login shell" bash -lc 'cargo --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'cargo --version && test "${CARGO_HOME}" = /usr/local/cargo'

cd "$(mktemp -d)"
cargo new -q hello
cd hello
cat > src/main.rs << 'EOF'
fn main() {
    let mut buf = itoa::Buffer::new();
    let primes = vec![2, 3, 5];
    println!("hello {} {:?}", buf.format(42), primes);
}

#[cfg(test)]
mod tests {
    #[test]
    fn adds() {
        assert_eq!(2 + 2, 4);
    }
}
EOF

check "dependency from crates.io" cargo add -q itoa@1
check "cargo run" bash -c 'cargo run -q | grep -qx "hello 42 \[2, 3, 5\]"'
check "cargo test" cargo test -q
check "rust-analyzer clean project" rust-analyzer diagnostics .
check "rustfmt" bash -c 'printf "fn main(){let x=1;println!(\"{}\",x);}\n" > /tmp/fmt.rs && rustfmt --emit stdout /tmp/fmt.rs | grep -q "    let x = 1;"'
# Rust's pretty printers show the Vec's elements rather than its raw fields: in rust-gdb and
# rust-lldb, and for editors in plain gdb (the system init script) and in lldb with the script
# lldb-dap's initCommands import
check "rust-gdb pretty-prints" bash -c 'rust-gdb -batch -ex "break main.rs:4" -ex run -ex "print primes" target/debug/hello 2>&1 | grep -q "Vec(size=3) = {2, 3, 5}"'
check "gdb pretty-prints" bash -c 'gdb -batch -ex "break main.rs:4" -ex run -ex "print primes" target/debug/hello 2>&1 | grep -q "Vec(size=3) = {2, 3, 5}"'
check "rust-lldb pretty-prints" bash -c 'rust-lldb --batch -o "breakpoint set -f main.rs -l 4" -o run -o "frame variable primes" target/debug/hello 2>&1 | grep -q "primes = size=3"'
check "lldb pretty-prints with lldb_rust.py" bash -c 'lldb --batch -o "command script import /usr/local/share/rust/lldb_rust.py" -o "breakpoint set -f main.rs -l 4" -o run -o "frame variable primes" target/debug/hello 2>&1 | grep -q "primes = size=3"'
# The init script asks rustc without letting rustup install a toolchain the project names
check "gdb starts where the project's toolchain is missing" bash -c 'cd "$(mktemp -d)" && printf "[toolchain]\nchannel = \"1.1.0\"\n" > rust-toolchain.toml && timeout 30 gdb -batch -ex "show version" > /dev/null && ! ls -d "${RUSTUP_HOME}"/toolchains/1.1.0-* 2> /dev/null'

cd ..
cargo new -q broken
cd broken
printf 'fn main() {\n    let x = 3.14;\n    println!("{x}");\n}\n' > src/main.rs
check "clippy lints" bash -c 'cargo clippy 2>&1 | grep -q approx_constant'
printf 'fn main() {\n    let x: i32 = "no";\n}\n' > src/main.rs
check "rust-analyzer reports errors" bash -c 'rust-analyzer diagnostics . 2>&1 | grep -q E0308'

reportResults
