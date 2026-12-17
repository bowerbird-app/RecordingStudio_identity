# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    module ImageActionCopy
      IDENTITY_ID_PARAMETER = {
        name: "id", in: "path", required: true,
        description: "The recording id. Create, list, and show return it as id.",
        schema: { type: "string" }
      }.freeze

      IDENTITY_JSON = "The workspace JSON from show. It includes id, type, parent_id, root_id, " \
                      "created_at, updated_at, name, kind, description, website_url, image_url, " \
                      "and background_image_url. " \
                      "image_url is the picture URL, or null when there is no picture or that picture is trashed. " \
                      "background_image_url is the cover URL, or null when there is no cover or that cover is trashed."

      SIGNED_BLOB_ID = "Signed id from create_upload on this workspace. " \
                       "PUT the file bytes to upload.url with upload.headers, then pass this id."

      CREATE_UPLOAD_RETURNS = "It returns signed_blob_id, upload.url, and upload.headers."
      PUT_THEN_PASS_SIGNED_BLOB =
        "PUT the file bytes to upload.url with upload.headers, then pass signed_blob_id here."
      SIGNED_ID_REJECTED = "A signed id from another recording or another actor is rejected."
      TRASHED_IDENTITY_REJECTED = "A trashed workspace is rejected."
      ALLOWED_IMAGE_FILES = "Allowed files are image types (image/*), up to 10 MB."
      NEEDS_EDIT_ACCESS = "Needs edit access."
      REMOVE_KEEPS_FIELDS =
        "Removes the picture from this workspace. The name, kind, description, and website URL stay."
      REMOVE_NO_PICTURE =
        "If there is no picture, or that picture is already trashed, the call succeeds and changes nothing."

      SET_IMAGE_DESCRIPTION = [
        "The picture is the image slot on this workspace.",
        "Use this to store the first picture or replace the current one.",
        "Call create_upload on this workspace first. Omit slot, or send slot image.",
        CREATE_UPLOAD_RETURNS,
        PUT_THEN_PASS_SIGNED_BLOB,
        SIGNED_ID_REJECTED,
        NEEDS_EDIT_ACCESS,
        TRASHED_IDENTITY_REJECTED,
        "#{ALLOWED_IMAGE_FILES} This slot holds one picture.",
        "Replacing revises that attachment recording."
      ].join(" ")

      SET_BACKGROUND_DESCRIPTION = [
        "The cover is the background slot on this workspace.",
        "Use this to store the first cover or replace the current one.",
        "Call create_upload on this workspace first and send slot background.",
        CREATE_UPLOAD_RETURNS,
        PUT_THEN_PASS_SIGNED_BLOB,
        SIGNED_ID_REJECTED,
        NEEDS_EDIT_ACCESS,
        TRASHED_IDENTITY_REJECTED,
        "#{ALLOWED_IMAGE_FILES} This slot holds one cover.",
        "Replacing revises that attachment recording."
      ].join(" ")

      CREATE_UPLOAD_SUMMARY = "Prepare an upload for this workspace's picture or cover."

      CREATE_UPLOAD_DESCRIPTION = [
        "Prepares a direct upload for this workspace's picture or cover. This step does not attach the file.",
        "The path id is the recording id. Create, list, and show return it as id.",
        "Omit slot to upload the picture. Send slot background for the cover.",
        "For a direct upload, send filename, byte_size, checksum, and content_type.",
        "checksum is the file's MD5, Base64-encoded.",
        "content_type must be an image type (image/*). byte_size must be at most 10 MB.",
        "When you cannot PUT the bytes, send data with filename, or send file.",
        "Send rights_confirmed true only after the user confirms they have the right to upload.",
        "Returns signed_blob_id, upload.url, upload.headers, and expires_at.",
        "PUT the file bytes to upload.url with upload.headers, then call workspace_set_image " \
        "or workspace_set_background_image with signed_blob_id.",
        "The upload URL and the signed id expire. The default lifetime is 5 minutes.",
        "The signed id only works for this workspace, the same actor, and the slot it was issued for.",
        "Needs edit access."
      ].join(" ")

      REMOVE_IMAGE_DESCRIPTION = [
        REMOVE_KEEPS_FIELDS,
        NEEDS_EDIT_ACCESS,
        TRASHED_IDENTITY_REJECTED,
        REMOVE_NO_PICTURE,
        "Otherwise the attachment is trashed. This API does not restore it.",
        "A later set image stores a new picture in that slot."
      ].join(" ")

      REMOVE_BACKGROUND_KEEPS =
        "Removes the cover from this workspace. The name, kind, description, website URL, and picture stay."
      REMOVE_NO_BACKGROUND =
        "If there is no cover, or that cover is already trashed, the call succeeds and changes nothing."

      REMOVE_BACKGROUND_DESCRIPTION = [
        REMOVE_BACKGROUND_KEEPS,
        NEEDS_EDIT_ACCESS,
        TRASHED_IDENTITY_REJECTED,
        REMOVE_NO_BACKGROUND,
        "Otherwise the attachment is trashed. This API does not restore it.",
        "A later set background stores a new cover in that slot."
      ].join(" ")

      def self.documented_set(api)
        {
          title: "Set image",
          summary: "Store or replace the one picture on this workspace.",
          description: SET_IMAGE_DESCRIPTION,
          parameters: [IDENTITY_ID_PARAMETER],
          responses: IdentityRecordSchema.response(IDENTITY_JSON, api: api)
        }
      end

      def self.documented_remove(api)
        {
          title: "Remove image",
          summary: "Remove the picture from this workspace.",
          description: REMOVE_IMAGE_DESCRIPTION,
          parameters: [IDENTITY_ID_PARAMETER],
          responses: IdentityRecordSchema.response(IDENTITY_JSON, api: api)
        }
      end

      def self.documented_set_background(api)
        {
          title: "Set background",
          summary: "Store or replace the cover on this workspace.",
          description: SET_BACKGROUND_DESCRIPTION,
          parameters: [IDENTITY_ID_PARAMETER],
          responses: IdentityRecordSchema.response(IDENTITY_JSON, api: api)
        }
      end

      def self.documented_remove_background(api)
        {
          title: "Remove background",
          summary: "Remove the cover from this workspace.",
          description: REMOVE_BACKGROUND_DESCRIPTION,
          parameters: [IDENTITY_ID_PARAMETER],
          responses: IdentityRecordSchema.response(IDENTITY_JSON, api: api)
        }
      end

      def self.document_create_upload
        return unless defined?(::RecordingStudioAttachable::Api)

        RecordingStudioAttachable::Api.override_openapi(
          type: TYPE,
          action: :create_upload,
          title: "Upload workspace picture",
          summary: CREATE_UPLOAD_SUMMARY,
          description: CREATE_UPLOAD_DESCRIPTION
        )
      end

      def self.signed_blob_contract
        {
          reject_unknown: false,
          fields: {
            signed_blob_id: {
              type: :string, required: true, allow_blank: false, description: SIGNED_BLOB_ID
            }
          }
        }
      end
    end
  end
end
