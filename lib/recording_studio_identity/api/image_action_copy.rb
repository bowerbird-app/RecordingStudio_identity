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
                      "created_at, updated_at, name, kind, description, website_url, and image_url. " \
                      "image_url is the absolute picture URL, or null when there is no picture " \
                      "or that picture is trashed."

      SIGNED_BLOB_ID = "Signed id from workspace_create_upload on this workspace. " \
                       "PUT the file bytes to upload.url with upload.headers, then pass this id."
      IMAGE_URL = "Public HTTPS address of the picture. The url must be public HTTPS. " \
                  "Send this or signed_blob_id, not both."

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
        "The picture is the one Attachable image on this workspace, stored under the name image.",
        "Use this to store the first picture or replace the current one.",
        "Pass signed_blob_id from workspace_create_upload, or pass a public HTTPS url of the picture.",
        "The url must be public HTTPS. Do not send both.",
        "When you send url, send rights_confirmed. That field is Attachable's create_upload rights_confirmed.",
        "Call workspace_create_upload on this workspace first when you send signed_blob_id.",
        CREATE_UPLOAD_RETURNS,
        PUT_THEN_PASS_SIGNED_BLOB,
        SIGNED_ID_REJECTED,
        NEEDS_EDIT_ACCESS,
        TRASHED_IDENTITY_REJECTED,
        "#{ALLOWED_IMAGE_FILES} This workspace holds one picture.",
        "Replacing revises that attachment recording and restores it when it was trashed."
      ].join(" ")

      CREATE_UPLOAD_SUMMARY = "Prepare an upload for this workspace's picture."

      CREATE_UPLOAD_DESCRIPTION = [
        "Prepares a direct upload for this workspace's one picture. This step does not attach the file.",
        "The path id is the recording id. Create, list, and show return it as id.",
        "For a direct upload, send filename, byte_size, checksum, and content_type.",
        "checksum is the file's MD5, Base64-encoded.",
        "content_type must be an image type (image/*). byte_size must be at most 10 MB.",
        "When you cannot PUT the bytes, send data with filename, or send file.",
        "Send rights_confirmed true only after the user confirms they have the right to upload.",
        "Returns signed_blob_id, upload.url, upload.headers, and expires_at.",
        "PUT the file bytes to upload.url with upload.headers, then call workspace_set_image with signed_blob_id.",
        "The upload URL and the signed id expire. The default lifetime is 5 minutes.",
        "The signed id only works for this workspace and the same actor.",
        "Needs edit access."
      ].join(" ")

      REMOVE_IMAGE_DESCRIPTION = [
        REMOVE_KEEPS_FIELDS,
        NEEDS_EDIT_ACCESS,
        TRASHED_IDENTITY_REJECTED,
        REMOVE_NO_PICTURE,
        "Otherwise the attachment is trashed. This API does not restore it.",
        "A later set image revises that same attachment."
      ].join(" ")

      def self.set_image
        {
          title: "Set image",
          summary: "Store or replace the one picture on this workspace.",
          description: SET_IMAGE_DESCRIPTION,
          parameters: [IDENTITY_ID_PARAMETER],
          responses: { "200" => { description: IDENTITY_JSON } }
        }
      end

      def self.remove_image
        {
          title: "Remove image",
          summary: "Remove the picture from this workspace.",
          description: REMOVE_IMAGE_DESCRIPTION,
          parameters: [IDENTITY_ID_PARAMETER],
          responses: { "200" => { description: IDENTITY_JSON } }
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

      SET_IMAGE_CONTRACT = {
        reject_unknown: false,
        fields: {
          signed_blob_id: {
            type: :string, required: false, allow_blank: true, description: SIGNED_BLOB_ID
          },
          url: {
            type: :string, required: false, allow_blank: true, description: IMAGE_URL
          },
          rights_confirmed: RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload.fetch(:rights_confirmed)
        }
      }.freeze
    end
  end
end
