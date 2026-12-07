# frozen_string_literal: true

require_relative "copy"

module RecordingStudioIdentity
  module McpCopy
    module CurrentCopy
      SHOW_CURRENT_DESCRIPTION =
        "Show the workspace on the root this client is signed in to. Send no id and no parent_id. " \
        "That call reads only this client's root. " \
        "A root with no workspace is an error. " \
        "A root that allows many workspaces (allow: :many) is an error here; " \
        "workspaces on such a root are read and updated by id where the host offers it."

      UPDATE_CURRENT_DESCRIPTION =
        "Update the workspace on the root this client is signed in to. Send no id and no parent_id. " \
        "Send name, kind, description, and website_url at the root, not nested under attributes. " \
        "A new kind must be a configured category. The stored kind can stay when that category was removed. " \
        "That call writes only this client's root. " \
        "A root with no workspace is an error. " \
        "A root that allows many workspaces (allow: :many) is an error here; " \
        "workspaces on such a root are read and updated by id where the host offers it."

      CURRENT_COPY = {
        show_current_identity: {
          title: "Show current workspace",
          description: SHOW_CURRENT_DESCRIPTION,
          input: {},
          output: "The workspace on this root."
        },
        update_current_identity: {
          title: "Update current workspace",
          description: UPDATE_CURRENT_DESCRIPTION,
          input: Copy::UPDATE_INPUTS,
          output: "The workspace after the change."
        }
      }.freeze
    end
  end
end
