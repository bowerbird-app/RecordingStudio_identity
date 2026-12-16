# frozen_string_literal: true

return unless defined?(RecordingStudioApi)

RecordingStudioApi.configure do |config|
  config.documentation_enabled = true
  config.documentation_access = :public
  config.openapi_title = "Identity API"
  config.rate_limit_oauth_enabled = false
  config.rate_limit_api_pre_auth_enabled = false
  config.rate_limit_api_enabled = false
  config.rate_limit_fail_closed = false
  # No admin root in this dummy. Default ["AdminRoot"] would make AdminApi
  # declare an unregistered parent when CI eager-loads the model.
  config.admin_root_recordable_type_names = []
  config.root_type = "Workspace"

  config.api :operations do |api|
    api.openapi_title = "Operations API"
    api.api_versions = %w[v1]
    api.root_type = "Agency"
  end
end
