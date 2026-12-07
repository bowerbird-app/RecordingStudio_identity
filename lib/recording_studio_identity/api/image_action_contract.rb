# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    module ImageActionContract
      SET_IMAGE = {
        reject_unknown: false,
        fields: {
          signed_blob_id: {
            type: :string, required: false, allow_blank: true, description: ImageActionCopy::SIGNED_BLOB_ID
          },
          url: {
            type: :string, required: false, allow_blank: true, description: ImageActionCopy::IMAGE_URL
          },
          rights_confirmed: RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload.fetch(:rights_confirmed)
        }
      }.freeze
    end
  end
end
