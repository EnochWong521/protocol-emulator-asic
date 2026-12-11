#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
for command in iverilog vvp; do
    if ! command -v "$command" >/dev/null; then
        printf 'Missing %s. Install Icarus Verilog to run the RTL regression.\n' "$command" >&2
        exit 1
    fi
done

build_dir=$(mktemp -d "${TMPDIR:-/tmp}/protocol-tests-XXXXXX")
trap 'rm -rf -- "$build_dir"' EXIT
cd -- "$repo_dir"

sources=(rtl/isa_pkg.sv rtl/pc.sv rtl/inst_fetch.sv rtl/control_unit.sv
         rtl/register_file.sv rtl/shift_datapath.sv rtl/cmp_datapath.sv
         rtl/wait_timer.sv rtl/protocol_core.sv)
tops=(tb_pc tb_wait_timer tb_control_unit_fetch tb_control_unit tb_cmp_datapath
      tb_register_file tb_shift_datapath tb_gpio_sync_startup tb_protocol_core
      tb_uart_tx tb_uart_rx tb_pin_mode tb_i2c tb_spi)
programs=("+program=$repo_dir/examples/pin_pulse.hex"
          "+uart_program=$repo_dir/examples/uart_tx_8n1.hex"
          "+rx_program=$repo_dir/examples/uart_rx_8n1.hex"
          "+i2c_program=$repo_dir/examples/i2c_write_read.hex"
          "+spi_program=$repo_dir/examples/spi_mode0.hex")

for top in "${tops[@]}"; do
    printf '\nRunning %s\n' "$top"
    if ! iverilog -g2012 -s "$top" -o "$build_dir/$top.vvp" \
        "${sources[@]}" "tb/$top.sv" >"$build_dir/compile.log" 2>&1; then
        cat "$build_dir/compile.log" >&2
        printf '%s failed to compile.\n' "$top" >&2
        exit 1
    fi
    if ! (cd -- "$build_dir" && vvp "./$top.vvp" "${programs[@]}"); then
        printf '%s failed in simulation.\n' "$top" >&2
        exit 1
    fi
done

printf '\nPassed all %d RTL suites.\n' "${#tops[@]}"
