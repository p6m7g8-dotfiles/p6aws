#!/bin/sh

main() {

    . "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common/lib/_bootstrap.sh"
    p6_bootstrap "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common"

    . lib/util/p6_return.sh
    . lib/cli/cli.sh
    . lib/svc/organizations/account.sh
    . lib/svc/organizations/sts.sh
    . lib/svc/organizations/lz.sh
    . lib/svc/sts/role.sh

    p6_test_setup "7"

    # A stub `aws` on PATH stands in for the real CLI: no AWS call is ever made.
    # Account ids and names below are made up.
    # Columns (tab separated): Id Status JoinedMethod Arn Name Email
    # assume-role fails for the account ids listed in STUB_AWS_FAIL_IDS.
    stub_dir=$(mktemp -d)
    cat >"$stub_dir/aws" <<'STUB'
#!/bin/sh
tab=$(printf '\t')
case "$1 $2" in
"organizations list-accounts")
    printf '111111111111%sACTIVE%sCREATED%sarn:aws:organizations::999999999999:account/o-example/111111111111%sprod%sops@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    printf '222222222222%sACTIVE%sCREATED%sarn:aws:organizations::999999999999:account/o-example/222222222222%sData Lake%slake@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    printf '333333333333%sACTIVE%sCREATED%sarn:aws:organizations::999999999999:account/o-example/333333333333%stools%stools@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    printf '444444444444%sACTIVE%sCREATED%sarn:aws:organizations::999999999999:account/o-example/444444444444%s%snoname@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    ;;
"sts assume-role")
    for id in $STUB_AWS_FAIL_IDS; do
        case "$*" in
        *":${id}:role/"*)
            echo "An error occurred (AccessDenied) when calling the AssumeRole operation" >&2
            exit 255
            ;;
        esac
    done
    echo '{"Credentials":{"AccessKeyId":"AKIASTUB","SecretAccessKey":"STUBSECRET","SessionToken":"STUBTOKEN","Expiration":"2030-01-01T00:00:00Z"}}' # pragma: allowlist secret
    ;;
*)
    echo "stub aws: unexpected call: $*" >&2
    exit 2
    ;;
esac
STUB
    chmod +x "$stub_dir/aws"
    export PATH="$stub_dir:$PATH"

    p6_test_start "p6_aws_svc_organizations_lz_do one failed account"
    (
        export GITHUB_ACTIONS="true"
        export STUB_AWS_FAIL_IDS="222222222222"
        export AWS_ACCESS_KEY_ID="CURR"

        p6_aws_svc_organizations_lz_do "echo hello" >"$stub_dir/out" 2>"$stub_dir/err"
        p6_test_assert_eq "$(cat "$stub_dir/out" | sort | tr '\t' ':' | tr '\n' ' ')" "111111111111:hello 333333333333:hello 444444444444:hello " "stdout keeps the other accounts lines"
        p6_test_assert_eq "$(cat "$stub_dir/err")" "Data Lake: assume role failed" "stderr has exactly the one failure line"
        p6_test_assert_eq "$AWS_ACCESS_KEY_ID" "CURR" "caller credentials are untouched"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_lz_do failed account without a name"
    (
        export GITHUB_ACTIONS="true"
        export STUB_AWS_FAIL_IDS="444444444444"

        p6_aws_svc_organizations_lz_do "echo hello" >"$stub_dir/out" 2>"$stub_dir/err"
        p6_test_assert_eq "$(cat "$stub_dir/err")" "444444444444: assume role failed" "stderr names the account id when no name resolves"
        p6_test_assert_eq "$(wc -l <"$stub_dir/out" | tr -d ' ')" "3" "stdout keeps the other accounts lines"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_lz_do no failure"
    (
        export GITHUB_ACTIONS="true"
        export STUB_AWS_FAIL_IDS=""

        p6_aws_svc_organizations_lz_do "echo hello" >"$stub_dir/out" 2>"$stub_dir/err"
        p6_test_assert_eq "$(wc -l <"$stub_dir/out" | tr -d ' ')" "4" "stdout has every account"
        p6_test_assert_blank "$(cat "$stub_dir/err")" "stderr is empty"
    )
    p6_test_finish

    rm -rf "$stub_dir"

    p6_test_teardown
}

main "$@"
