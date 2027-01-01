######################################################################
#<
#
# Function: stream  = p6_aws_svc_organizations_accounts_list()
#
#  Returns:
#	stream - 
#
#>
######################################################################
p6_aws_svc_organizations_accounts_list() {

  p6_aws_cli_cmd organizations list-accounts \
    --output text \
    --query "'Accounts[].[Id, Status, JoinedMethod, Arn, Name, Email]'" |
    p6_filter_sort

  p6_return_stream
}

######################################################################
#<
#
# Function: stream  = p6_aws_svc_organizations_accounts_list_active()
#
#  Returns:
#	stream - 
#
#>
######################################################################
p6_aws_svc_organizations_accounts_list_active() {

  p6_aws_svc_organizations_accounts_list | p6_filter_row_select "ACTIVE"

  p6_return_stream
}

######################################################################
#<
#
# Function: words account_ids = p6_aws_svc_organizations_accounts_list_active_ids()
#
#  Returns:
#	words - account_ids
#
#>
######################################################################
p6_aws_svc_organizations_accounts_list_active_ids() {

  local account_ids=$(p6_aws_svc_organizations_accounts_list_active | p6_filter_column_pluck 1)

  p6_return_words "$account_ids"
}

######################################################################
#<
#
# Function: words account_ids = p6_aws_svc_organizations_accounts_list_active_ids_as_list()
#
#  Returns:
#	words - account_ids
#
#>
######################################################################
p6_aws_svc_organizations_accounts_list_active_ids_as_list() {

  local account_ids=$(p6_aws_svc_organizations_accounts_list_active_ids | p6_filter_join_words)

  p6_return_words "$account_ids"
}

######################################################################
#<
#
# Function: words account_ids = p6_aws_svc_organizations_account_list_active_ids_without_management()
#
#  Returns:
#	words - account_ids
#
#>
######################################################################
p6_aws_svc_organizations_account_list_active_ids_without_management() {

  local management_account_id=$(p6_aws_svc_organization_management_account_id_get)
  local account_ids=$(p6_aws_svc_organizations_accounts_list_active_ids | p6_filter_row_exclude "$management_account_id" | p6_filter_join_words)

  p6_return_words "$account_ids"
}

######################################################################
#<
#
# Function: words account_ids_and_names = p6_aws_svc_organizations_accounts_list_active_ids_and_names()
#
#  Returns:
#	words - account_ids_and_names
#
#>
######################################################################
p6_aws_svc_organizations_accounts_list_active_ids_and_names() {

    local account_ids_and_names=$(p6_aws_svc_organizations_accounts_list_active | p6_filter_column_pair_to_kv 5 1)

    p6_return_words "$account_ids_and_names"
}

######################################################################
#<
#
# Function: aws_account_id account_id = p6_aws_svc_organization_management_account_id_get()
#
#  Returns:
#	aws_account_id - account_id
#
#>
######################################################################
p6_aws_svc_organization_management_account_id_get() {

  local account_id=$(p6_aws_cli_cmd organizations describe-organization --query "Organization.MasterAccountId" --output text)

  p6_return_aws_account_id "$account_id"
}

######################################################################
#<
#
# Function: str account_name = p6_aws_svc_organization_management_account_name_get()
#
#  Returns:
#	str - account_name
#
#>
######################################################################
p6_aws_svc_organization_management_account_name_get() {

  local management_account_id=$(p6_aws_svc_organization_management_account_id_get)
  local account_name=$(p6_aws_svc_organizations_account_name_from_account_id $management_account_id)

  p6_return_str "$account_name"
}

######################################################################
#<
#
# Function: aws_account_id new_account_id = p6_aws_svc_organizations_account_id_from_account_name(account_name)
#
#  Args:
#	account_name -
#
#  Returns:
#	aws_account_id - new_account_id
#
#>
######################################################################
p6_aws_svc_organizations_account_id_from_account_name() {
  local account_name="$1"

  account_name=$(p6_echo "$account_name" | p6_filter_strip_double_quote)

  local new_account_id
  # list columns (tab separated): Id Status JoinedMethod Arn Name Email; match Name (column 5) exactly
  new_account_id=$(p6_aws_svc_organizations_accounts_list_active | awk -F'\t' -v name="$account_name" '$5 == name { print $1; exit }')

  p6_return_aws_account_id "$new_account_id"
}

######################################################################
#<
#
# Function: str account_name = p6_aws_svc_organizations_account_name_from_account_id(account_id)
#
#  Args:
#	account_id -
#
#  Returns:
#	str - account_name
#
#>
######################################################################
p6_aws_svc_organizations_account_name_from_account_id() {
  local account_id="$1"

  # list columns (tab separated): Id Status JoinedMethod Arn Name Email; match Id (column 1), return Name (column 5)
  local account_name
  account_name=$(p6_aws_svc_organizations_accounts_list_active | awk -F'\t' -v id="$account_id" '$1 == id { print $5; exit }')

  p6_return_str "$account_name"
}
