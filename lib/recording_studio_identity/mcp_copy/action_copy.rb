# frozen_string_literal: true

require_relative "copy"

module RecordingStudioIdentity
  module McpCopy
    module ActionCopy
      SLOT_FIELD = ::RecordingStudioAttachable::Api::AttachmentCopy::Fields::SLOT
      CREATE_UPLOAD_INPUTS =
        ::RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload
                                                                .merge(SLOT_FIELD)
                                                                .to_h do |field, meta|
          [field.to_s, { description: meta.fetch(:description) }]
        end.freeze

      CREATE_UPLOAD_MCP_DESCRIPTION =
        Api::ImageActionCopy::CREATE_UPLOAD_DESCRIPTION.delete_suffix(
          " #{Api::ImageActionCopy::NEEDS_EDIT_ACCESS}"
        ).freeze

      CREATE_UPLOAD_OUTPUT = ::RecordingStudioAttachable::Api::AttachmentActions::CREATE_UPLOAD_OPENAPI.dig(
        :responses, "200", :description
      ).freeze

      ACTION_COPY = {
        create_upload: {
          title: "Upload workspace picture",
          description: CREATE_UPLOAD_MCP_DESCRIPTION,
          input: CREATE_UPLOAD_INPUTS,
          output: CREATE_UPLOAD_OUTPUT
        },
        identity_set_image: {
          title: "Set image",
          description: Copy::SET_IMAGE_DESCRIPTION,
          input: Copy::SET_IMAGE_INPUTS,
          output: Api::ImageActionCopy::IDENTITY_JSON
        },
        identity_remove_image: {
          title: "Remove image",
          description: Copy::REMOVE_IMAGE_DESCRIPTION,
          input: {},
          output: Api::ImageActionCopy::IDENTITY_JSON
        },
        identity_set_background_image: {
          title: "Set background",
          description: Copy::SET_BACKGROUND_DESCRIPTION,
          input: Copy::SET_IMAGE_INPUTS,
          output: Api::ImageActionCopy::IDENTITY_JSON
        },
        identity_remove_background_image: {
          title: "Remove background",
          description: Copy::REMOVE_BACKGROUND_DESCRIPTION,
          input: {},
          output: Api::ImageActionCopy::IDENTITY_JSON
        }
      }.freeze
    end
  end
end
