# frozen_string_literal: true

require_relative "copy"

module RecordingStudioIdentity
  module McpCopy
    module CurrentCopy
      SHOW_CURRENT_DESCRIPTION =
        "Show the public profile on the root this client is signed in to. Send no id and no parent_id. " \
        "That call reads only this client's root. " \
        "A root with no profile is an error. " \
        "A root that allows many profiles (allow: :many) is an error. Use show_identity and pass an id."

      UPDATE_CURRENT_DESCRIPTION =
        "Update the public profile on the root this client is signed in to. Send no id and no parent_id. " \
        "Send name, kind, description, and website_url at the root, not nested under attributes. " \
        "A new kind must be a configured category. The stored kind can stay when that category was removed. " \
        "That call writes only this client's root. " \
        "A root with no profile is an error. " \
        "A root that allows many profiles (allow: :many) is an error. Use update_identity and pass an id."

      CURRENT_COPY = {
        show_current_identity: {
          title: "Show the current workspace",
          description: SHOW_CURRENT_DESCRIPTION,
          input: {},
          output: "The public profile on this root."
        },
        update_current_identity: {
          title: "Update the current workspace",
          description: UPDATE_CURRENT_DESCRIPTION,
          input: Copy::UPDATE_INPUTS,
          output: "The record after the change."
        }
      }.freeze
    end
  end
end
