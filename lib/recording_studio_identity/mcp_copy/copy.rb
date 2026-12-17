# frozen_string_literal: true

module RecordingStudioIdentity
  module McpCopy
    module Copy
      TYPE_DESCRIPTION =
        "A public workspace holds the name, kind, about text, website, and optional picture for a person, " \
        "company, brand, or organisation. Pass that parent's recording id as parent_id. " \
        "It can live under the workspace, or under the press center. " \
        "Create it before you set its picture or cover. Prepare the file with workspace_create_upload. " \
        "Omit slot for the picture. Send slot background for the cover. Then call workspace_set_image " \
        "for the picture and workspace_set_background_image for the cover. " \
        "A one-slot parent (allow: :one, for example a press center) " \
        "that already has one rejects a second create. A parent that allows many (allow: :many, " \
        "for example Agency or Project) can hold several."

      LIST_DESCRIPTION =
        "#{TYPE_DESCRIPTION} List workspaces under a parent. Pass that parent's recording id as parent_id. " \
        "The same type can live under the workspace, or under the press center. Tell them apart by parent_id.".freeze

      SHOW_DESCRIPTION =
        "#{TYPE_DESCRIPTION} Show one workspace by recording id. Use list or a create result to get ids.".freeze

      CREATE_DESCRIPTION =
        "#{TYPE_DESCRIPTION} Create a workspace under a parent. Pass that parent's recording id as parent_id. " \
        "Send name, kind, description, and website_url at the root, not nested under attributes. name and kind " \
        "are required. kind must be a configured category. description and website_url " \
        "are optional. A one-slot parent that already has one rejects a second create. " \
        "A parent that allows many can hold several.".freeze

      UPDATE_DESCRIPTION =
        "#{TYPE_DESCRIPTION} Update this workspace. Pass its recording id as id. It must already exist. " \
        "Send name, kind, description, and website_url at the root, not nested under attributes. " \
        "A new kind must be a configured category. The stored kind can stay when that category was removed.".freeze

      SET_IMAGE_DESCRIPTION = [
        "Sets or replaces the picture on this workspace.",
        TYPE_DESCRIPTION,
        "Pass the recording id as id.",
        "Call create_upload first. Omit slot, or send slot image.",
        Api::ImageActionCopy::CREATE_UPLOAD_RETURNS,
        Api::ImageActionCopy::PUT_THEN_PASS_SIGNED_BLOB,
        Api::ImageActionCopy::SIGNED_ID_REJECTED,
        Api::ImageActionCopy::TRASHED_IDENTITY_REJECTED,
        Api::ImageActionCopy::ALLOWED_IMAGE_FILES
      ].join(" ")

      SET_BACKGROUND_DESCRIPTION = [
        "Sets or replaces the cover on this workspace.",
        TYPE_DESCRIPTION,
        "Pass the recording id as id.",
        "Call create_upload first and send slot background.",
        Api::ImageActionCopy::CREATE_UPLOAD_RETURNS,
        Api::ImageActionCopy::PUT_THEN_PASS_SIGNED_BLOB,
        Api::ImageActionCopy::SIGNED_ID_REJECTED,
        Api::ImageActionCopy::TRASHED_IDENTITY_REJECTED,
        Api::ImageActionCopy::ALLOWED_IMAGE_FILES
      ].join(" ")

      REMOVE_IMAGE_DESCRIPTION = [
        Api::ImageActionCopy::REMOVE_KEEPS_FIELDS,
        TYPE_DESCRIPTION,
        "Pass the recording id as id.",
        Api::ImageActionCopy::TRASHED_IDENTITY_REJECTED,
        Api::ImageActionCopy::REMOVE_NO_PICTURE
      ].join(" ")

      REMOVE_BACKGROUND_DESCRIPTION = [
        Api::ImageActionCopy::REMOVE_BACKGROUND_KEEPS,
        TYPE_DESCRIPTION,
        "Pass the recording id as id.",
        Api::ImageActionCopy::TRASHED_IDENTITY_REJECTED,
        Api::ImageActionCopy::REMOVE_NO_BACKGROUND
      ].join(" ")

      NAME_FIELD = "Display name for this workspace."
      KIND_FIELD =
        "Category for this workspace. A new kind must be a configured category. " \
        "The stored kind can stay when that category was removed."
      DESCRIPTION_FIELD = "About text for this workspace. Leave blank to omit it."
      WEBSITE_FIELD = "HTTP or HTTPS website for this workspace. Leave blank to omit it."
      SIGNED_BLOB_FIELD = Api::ImageActionCopy::SIGNED_BLOB_ID

      CREATE_INPUTS = {
        "name" => { description: NAME_FIELD },
        "kind" => { description: KIND_FIELD },
        "description" => { description: DESCRIPTION_FIELD },
        "website_url" => { description: WEBSITE_FIELD }
      }.freeze

      UPDATE_INPUTS = CREATE_INPUTS

      SET_IMAGE_INPUTS = {
        "signed_blob_id" => { description: SIGNED_BLOB_FIELD }
      }.freeze

      CRUD_COPY = {
        list: {
          title: "List workspaces",
          description: LIST_DESCRIPTION,
          input: {},
          output: "The workspaces under that parent."
        },
        show: {
          title: "Show workspace",
          description: SHOW_DESCRIPTION,
          input: {},
          output: "The workspace for that id."
        },
        create: {
          title: "Create workspace",
          description: CREATE_DESCRIPTION,
          input: CREATE_INPUTS,
          output: "The created workspace."
        },
        update: {
          title: "Update workspace",
          description: UPDATE_DESCRIPTION,
          input: UPDATE_INPUTS,
          output: "The workspace after the change."
        }
      }.freeze
    end
  end
end
