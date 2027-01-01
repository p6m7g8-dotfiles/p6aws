#!/bin/sh

main() {

    # The harness runs from the repo root; CI checks p6common out at ./p6common
    local p6common_dir
    p6common_dir="$(pwd)/p6common"
    [ -d "$p6common_dir" ] || p6common_dir="$(pwd)/../p6common"

    . "$p6common_dir/lib/_bootstrap.sh"
    p6_bootstrap "$p6common_dir"

    ROOT=$(cd "$(dirname "$0")/.." && pwd)

    . "$ROOT/init.zsh"

    p6_test_setup "2"

    p6_test_start "p6df::modules::p6aws::deps"
    (
        p6df::modules::p6aws::deps
        echo "$ModuleDeps" | grep -q "p6m7g8-dotfiles/p6common" >/dev/null
        p6_test_assert_eq "$?" "0" "deps includes p6common"
    )
    p6_test_finish

    p6_test_start "p6df::modules::p6aws::init"
    (
        p6df::modules::p6aws::init "p6aws" "$ROOT"
        p6_test_assert_eq "$?" "1" "init returns non-zero"
    )
    p6_test_finish

    p6_test_teardown
}

main "$@"
