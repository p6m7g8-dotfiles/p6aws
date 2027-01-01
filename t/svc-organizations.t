#!/bin/sh

main() {

    . "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common/lib/_bootstrap.sh"
    p6_bootstrap "${P6_DFZ_SRC_P6M7G8_DOTFILES_DIR:-..}/p6common"

    . lib/util/p6_return.sh
    . lib/cli/cli.sh
    . lib/svc/organizations/account.sh
    . lib/svc/organizations/sts.sh
    . lib/svc/sts/role.sh

    p6_test_setup "22"

    # A stub `aws` on PATH stands in for the real CLI: no AWS call is ever made.
    # Account ids and names below are made up.
    # Columns (tab separated): Id Status JoinedMethod Arn Name Email
    stub_dir=$(mktemp -d)
    cat >"$stub_dir/aws" <<'STUB'
#!/bin/sh
tab=$(printf '\t')
case "$1 $2" in
"organizations list-accounts")
    printf '111111111111%sACTIVE%sCREATED%sarn:aws:organizations::999999999999:account/o-example/111111111111%sprod%sops@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    printf '222222222222%sACTIVE%sCREATED%sarn:aws:organizations::999999999999:account/o-example/222222222222%sData Lake%slake@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    printf '333333333333%sSUSPENDED%sCREATED%sarn:aws:organizations::999999999999:account/o-example/333333333333%sold%sold@example.com\n' "$tab" "$tab" "$tab" "$tab" "$tab"
    ;;
"sts assume-role")
    if [ "$STUB_AWS_ASSUME" = "fail" ]; then
        echo "An error occurred (AccessDenied) when calling the AssumeRole operation" >&2
        exit 255
    fi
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

    p6_test_start "p6_aws_svc_organizations_account_id_from_account_name"
    (
        p6_test_assert_eq "$(p6_aws_svc_organizations_account_id_from_account_name "prod")" "111111111111" "name matches the Name column"
        p6_test_assert_eq "$(p6_aws_svc_organizations_account_id_from_account_name "Data Lake")" "222222222222" "name with a space matches"
        p6_test_assert_eq "$(p6_aws_svc_organizations_account_id_from_account_name '"prod"')" "111111111111" "surrounding double quotes are stripped"
        p6_test_assert_blank "$(p6_aws_svc_organizations_account_id_from_account_name "ops@example.com")" "email column does not match"
        p6_test_assert_blank "$(p6_aws_svc_organizations_account_id_from_account_name "pro")" "partial name does not match"
        p6_test_assert_blank "$(p6_aws_svc_organizations_account_id_from_account_name "old")" "non active account does not match"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_account_name_from_account_id"
    (
        p6_test_assert_eq "$(p6_aws_svc_organizations_account_name_from_account_id "222222222222")" "Data Lake" "id returns the Name column"
        p6_test_assert_blank "$(p6_aws_svc_organizations_account_name_from_account_id "999999999999")" "unknown id is blank"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_sts_github_su assume-role failure"
    (
        export STUB_AWS_ASSUME="fail"
        export AWS_ACCESS_KEY_ID="CURR"
        export AWS_SECRET_ACCESS_KEY="CURR_SECRET" # pragma: allowlist secret
        export AWS_SESSION_TOKEN="CURR_TOKEN"

        p6_aws_svc_organizations_sts_github_su "111111111111" >/dev/null 2>&1
        rc=$?
        p6_test_assert_not_eq "$rc" "0" "failed assume-role returns non zero"
        p6_test_assert_eq "$AWS_ACCESS_KEY_ID" "CURR" "credentials are not replaced"
        p6_test_assert_blank "$PRIOR_AWS_ACCESS_KEY_ID" "prior credentials are not saved"
        p6_test_assert_contains "$(p6_aws_svc_organizations_sts_github_su "111111111111" 2>&1 >/dev/null)" "assume-role failed" "error is reported"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_sts_github_su success"
    (
        export STUB_AWS_ASSUME="ok"
        export AWS_ACCESS_KEY_ID="CURR"
        export AWS_SECRET_ACCESS_KEY="CURR_SECRET" # pragma: allowlist secret
        export AWS_SESSION_TOKEN="CURR_TOKEN"

        p6_aws_svc_organizations_sts_github_su "prod" >/dev/null 2>&1
        p6_test_assert_eq "$?" "0" "assume-role by name returns zero"
        p6_test_assert_eq "$AWS_ACCESS_KEY_ID" "AKIASTUB" "access key is set"
        p6_test_assert_eq "$PRIOR_AWS_ACCESS_KEY_ID" "CURR" "prior access key is saved"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_sts_su unknown account"
    (
        export GITHUB_ACTIONS="true"
        export STUB_AWS_ASSUME="ok"
        export AWS_ACCESS_KEY_ID="CURR"

        p6_aws_svc_organizations_sts_su "no-such-account" >/dev/null 2>&1
        p6_test_assert_not_eq "$?" "0" "github: unknown name returns non zero"
        p6_test_assert_eq "$AWS_ACCESS_KEY_ID" "CURR" "github: credentials are not replaced"

        export GITHUB_ACTIONS="false"
        p6_aws_svc_organizations_sts_su "no-such-account" >/dev/null 2>&1
        p6_test_assert_not_eq "$?" "0" "local: unknown name returns non zero"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_sts_role_assume failure"
    (
        export HOME="$PWD"
        mkdir -p "$HOME/.aws"
        export STUB_AWS_ASSUME="fail"

        p6_aws_svc_sts_role_assume "arn:aws:iam::111111111111:role/Example" "session" >/dev/null 2>&1
        p6_test_assert_not_eq "$?" "0" "failed assume-role returns non zero"
        p6_test_assert_blank "$(ls "$HOME/.aws")" "no credentials are written"
    )
    p6_test_finish

    p6_test_start "p6_aws_svc_organizations_sts_run_as"
    (
        export GITHUB_ACTIONS="true"
        export STUB_AWS_ASSUME="fail"
        export AWS_ACCESS_KEY_ID="CURR"

        ran=no
        p6_aws_svc_organizations_sts_run_as "111111111111" 'ran=yes' >/dev/null 2>&1
        p6_test_assert_not_eq "$?" "0" "run_as returns non zero when su fails"
        p6_test_assert_eq "$ran" "no" "command is not run with the wrong credentials"
    )
    p6_test_finish

    rm -rf "$stub_dir"

    p6_test_teardown
}

main "$@"
