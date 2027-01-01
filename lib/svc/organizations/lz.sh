# shellcheck shell=bash
######################################################################
#<
#
# Function: p6_aws_svc_organizations_lz_do(...)
#
#  Args:
#	... - 
#
#>
######################################################################
p6_aws_svc_organizations_lz_do() {
    shift 0

    local account_id
    for account_id in $(p6_aws_svc_organizations_accounts_list_active | p6_filter_row_exclude "Admin" | p6_filter_column_pluck 1); do
        {
            # the command's own noise is dropped; run_as only fails when the assume role fails
            p6_aws_svc_organizations_sts_run_as "$account_id" "$*" 2>/dev/null || p6_aws_svc_organizations_lz_assume_failed "$account_id"
        } | p6_filter_translate_start_to_arg "$account_id\t"
    done | p6_filter_row_exclude_regex '^\['

    p6_return_void
}

######################################################################
#<
#
# Function: p6_aws_svc_organizations_lz_assume_failed(account_id)
#
#  Args:
#	account_id -
#
#>
######################################################################
p6_aws_svc_organizations_lz_assume_failed() {
    local account_id="$1"

    local account_name
    account_name=$(p6_aws_svc_organizations_account_name_from_account_id "$account_id" 2>/dev/null)

    p6_error "${account_name:-$account_id}: assume role failed"

    p6_return_void
}
