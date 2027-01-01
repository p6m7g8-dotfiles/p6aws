#!/bin/sh

main() {

    . "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common/lib/_bootstrap.sh"
    p6_bootstrap "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common"

    # Run from a temp dotfiles dir with p6aws/p6common links so the library's
    # $P6_DFZ_SRC_P6M7G8_DOTFILES_DIR/p6aws convention works in any clone folder
    ROOT=$PWD
    DOTFILES_DIR=$(mktemp -d)
    ln -s "$ROOT" "$DOTFILES_DIR/p6aws"
    ln -s "$(cd "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common" && pwd -P)" "$DOTFILES_DIR/p6common"
    export P6_DFZ_SRC_P6M7G8_DOTFILES_DIR="$DOTFILES_DIR"

    . lib/util/template.sh

    p6_test_setup "2"

    p6_test_start "p6_aws_template_process"
    (
        out=$(p6_aws_template_process "cfg/accessor.tmpl" "FUNC=foo" "VAR=BAR")
        echo "$out" | grep -q "p6_aws_env_foo" >/dev/null
        p6_test_assert_eq "$?" "0" "template replaces FUNC"
        echo "$out" | grep -q "BAR" >/dev/null
        p6_test_assert_eq "$?" "0" "template replaces VAR"
    )
    p6_test_finish

    rm -f "$DOTFILES_DIR/p6aws" "$DOTFILES_DIR/p6common"
    rmdir "$DOTFILES_DIR"

    p6_test_teardown
}

main "$@"
