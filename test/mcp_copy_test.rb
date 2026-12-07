# frozen_string_literal: true

require "test_helper"

class McpCopyTest < Minitest::Test
  CREATE_UPLOAD_RECORD_LIMIT =
    "It must match this record type's allowed content types and size and count limits, " \
    "as shown in the action description."
  CREATE_UPLOAD_FIELD_DESCRIPTIONS = {
    "filename" => {
      description: "File name to store, such as cover.jpg. Send it with data. A direct upload needs it too. " \
                   "Optional when you send file."
    },
    "byte_size" => {
      description: "The file size in bytes. Required for a direct upload. Omit it when you send data or file. " \
                   "Use zero or more. #{CREATE_UPLOAD_RECORD_LIMIT}"
    },
    "checksum" => {
      description: "MD5 checksum of the file bytes, Base64-encoded, as Active Storage expects. " \
                   "Required for a direct upload. Omit it when you send data or file."
    },
    "content_type" => {
      description: "The file's content type. Required for a direct upload. Omit it when you send data or file. " \
                   "#{CREATE_UPLOAD_RECORD_LIMIT} " \
                   "image/* does not include image/svg+xml unless that exact type is named in the allow list."
    },
    "data" => {
      description: "Base64 file bytes, or a base64 data URI. Send this with filename when the client " \
                   "can send the bytes. Data uploads can be up to 2 MB. For a file attached in ChatGPT, send file. " \
                   "For a public web image, call import_attachment."
    },
    "file" => {
      description: "A file the user attached in ChatGPT. Send download_url and file_id. " \
                   "mime_type is only a hint. The bytes decide the stored type. file_name is the name to store. " \
                   "If attaching the file fails for any reason, including a ChatGPT " \
                   "UNREGISTERED_FILE_REFERENCE error, " \
                   "ask the user for a public web link (URL) to the image or file and call import_attachment."
    },
    "rights_confirmed" => {
      description: "Ask the user this exact question and send true only if they say yes: " \
                   '"Do you confirm you have the right to upload this image or file?"'
    }
  }.freeze

  FROZEN_TOOL_NAMES = %w[
    create_workspace
    list_workspaces
    show_current_workspace
    show_workspace
    update_current_workspace
    update_workspace
    workspace_create_upload
    workspace_remove_image
    workspace_set_image
  ].freeze

  def test_tool_names_are_the_named_identity_set
    names = RecordingStudioIdentity::McpCopy.tool_names

    assert_equal FROZEN_TOOL_NAMES, names.sort
    assert_equal "workspace_create_upload", RecordingStudioIdentity::McpCopy.tool_name(:create_upload)
    assert_equal "workspace_set_image", RecordingStudioIdentity::McpCopy.tool_name(:identity_set_image)
    assert_equal "workspace_remove_image", RecordingStudioIdentity::McpCopy.tool_name(:identity_remove_image)
    assert_equal "list_workspaces", RecordingStudioIdentity::McpCopy.tool_name(:list)
    assert_equal "show_workspace", RecordingStudioIdentity::McpCopy.tool_name(:show)
    assert_equal "create_workspace", RecordingStudioIdentity::McpCopy.tool_name(:create)
    assert_equal "update_workspace", RecordingStudioIdentity::McpCopy.tool_name(:update)
    refute_includes names, "identity_set_image"
    refute_includes names, "identity_remove_image"
    refute_includes names, "list_identities"
    refute_includes names, "show_identity"
    refute_includes names, "create_identity"
    refute_includes names, "update_identity"
    refute_includes names, "create_upload"
    refute_includes names, "identity_create_upload"
    refute_includes names, "delete_identity"
    refute_includes names, "destroy_identity"
  end

  def test_update_copy_includes_kind_and_omits_delete
    update = RecordingStudioIdentity::McpCopy::CRUD_COPY.fetch(:update)
    create = RecordingStudioIdentity::McpCopy::CRUD_COPY.fetch(:create)

    assert_equal "List workspaces", RecordingStudioIdentity::McpCopy::CRUD_COPY.fetch(:list).fetch(:title)
    assert_equal "Show workspace", RecordingStudioIdentity::McpCopy::CRUD_COPY.fetch(:show).fetch(:title)
    assert_equal "Create workspace", create.fetch(:title)
    assert_equal "Update workspace", update.fetch(:title)
    assert_equal "The workspaces under that parent.",
                 RecordingStudioIdentity::McpCopy::CRUD_COPY.fetch(:list).fetch(:output)
    assert_equal "The workspace for that id.", RecordingStudioIdentity::McpCopy::CRUD_COPY.fetch(:show).fetch(:output)
    assert_equal "The created workspace.", create.fetch(:output)
    assert_equal "The workspace after the change.", update.fetch(:output)
    assert_equal "Display name for this workspace.", create.fetch(:input).fetch("name").fetch(:description)
    assert_equal %w[description kind name website_url], update.fetch(:input).keys.sort
    assert_includes update.fetch(:description), "configured category"
    refute_includes update.fetch(:description), "cannot change"
    assert_includes create.fetch(:input).keys, "kind"
    refute_includes create.fetch(:description), "cannot change"
    refute_includes update.fetch(:description), "Access"
    refute_includes update.fetch(:description), "Accessible"
    refute_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "Access"
    assert_includes create.fetch(:description), "allow: :one"
    assert_includes create.fetch(:description), "allow: :many"
    refute_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "signup"
    refute_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "invited"
    refute_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "stays in sync"
    assert_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "parent_id"
    assert_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "allow: :one"
    assert_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "for example a press center"
    refute_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "or workspace"
    assert_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "allow: :many"
    assert_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "workspace_create_upload"
    assert_includes RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION, "workspace_set_image"
    refute_match(/\bcreate_upload\b/, RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION)
  end

  def test_current_identity_copy_takes_no_id_and_accepts_kind
    show = RecordingStudioIdentity::McpCopy::CurrentCopy::CURRENT_COPY.fetch(:show_current_identity)
    update = RecordingStudioIdentity::McpCopy::CurrentCopy::CURRENT_COPY.fetch(:update_current_identity)

    assert_equal "show_current_workspace", RecordingStudioIdentity::McpCopy.tool_name(:show_current_identity)
    assert_equal "update_current_workspace", RecordingStudioIdentity::McpCopy.tool_name(:update_current_identity)
    assert_equal "Show current workspace", show.fetch(:title)
    assert_equal "Update current workspace", update.fetch(:title)
    refute_includes RecordingStudioIdentity::McpCopy.tool_names, "show_current_identity"
    refute_includes RecordingStudioIdentity::McpCopy.tool_names, "update_current_identity"
    assert_empty show.fetch(:input)
    assert_equal %w[description kind name website_url], update.fetch(:input).keys.sort
    assert_includes show.fetch(:description), "no id"
    assert_includes show.fetch(:description), "no parent_id"
    assert_includes show.fetch(:description), "allow: :many"
    assert_includes show.fetch(:description), "where the host offers it"
    refute_includes show.fetch(:description), "show_workspace"
    refute_includes show.fetch(:description), "show_identity"
    refute_includes update.fetch(:description), "update_workspace"
    refute_includes update.fetch(:description), "update_identity"
    assert_includes update.fetch(:description), "configured category"
    refute_includes update.fetch(:description), "cannot change"
    assert_includes update.fetch(:description), "at the root"
    assert_equal "The workspace on this root.", show.fetch(:output)
    assert_equal "The workspace after the change.", update.fetch(:output)
    refute_includes show.fetch(:description), "Access"
    refute_includes update.fetch(:description), "Access"
  end

  def test_register_does_not_raise_when_mcp_is_missing
    skip if defined?(::RecordingStudioMcp)

    RecordingStudioIdentity::McpCopy.register!
  end

  def test_engine_registers_mcp_after_api
    names = RecordingStudioIdentity::Engine.initializers.map(&:name)

    assert_includes names, "recording_studio_identity.mcp"
    api_index = names.index("recording_studio_identity.api")
    mcp_index = names.index("recording_studio_identity.mcp")
    assert api_index < mcp_index
  end

  def test_create_upload_copy_loads_against_pinned_attachable
    source = File.read(File.expand_path("../lib/recording_studio_identity/mcp_copy/action_copy.rb", __dir__))

    refute_includes source, "CREATE_UPLOAD_FIELDS"
    assert_includes source, "RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload"
    assert RecordingStudioAttachable::Api::AttachmentCopy::Fields.respond_to?(:create_upload)
    refute RecordingStudioAttachable::Api::AttachmentContracts.const_defined?(:CREATE_UPLOAD_FIELDS)

    path = File.expand_path("../lib/recording_studio_identity/mcp_copy/action_copy.rb", __dir__)
    silence_warnings { load path }

    inputs = RecordingStudioIdentity::McpCopy::ActionCopy::CREATE_UPLOAD_INPUTS
    attachable = RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload

    %w[filename byte_size checksum content_type rights_confirmed].each do |field|
      assert_includes inputs.keys, field
      assert inputs.fetch(field).fetch(:description).present?
      assert_equal attachable.fetch(field.to_sym).fetch(:description), inputs.fetch(field).fetch(:description)
    end
  end

  def test_image_copy_reuses_openapi_fragments_without_edit_access
    set = RecordingStudioIdentity::McpCopy::ACTION_COPY.fetch(:identity_set_image)
    remove = RecordingStudioIdentity::McpCopy::ACTION_COPY.fetch(:identity_remove_image)
    upload = RecordingStudioIdentity::McpCopy::ACTION_COPY.fetch(:create_upload)
    openapi_set = RecordingStudioIdentity::Api::ImageActionCopy::SET_IMAGE_DESCRIPTION
    openapi_remove = RecordingStudioIdentity::Api::ImageActionCopy::REMOVE_IMAGE_DESCRIPTION

    assert_includes set.fetch(:input).keys, "url"
    assert_includes set.fetch(:input).keys, "signed_blob_id"
    assert_includes set.fetch(:input).keys, "rights_confirmed"
    assert_equal(
      RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload.fetch(:rights_confirmed).fetch(:description),
      set.fetch(:input).fetch("rights_confirmed").fetch(:description)
    )
    assert_includes set.fetch(:description), "workspace_create_upload"
    refute_match(/\bCall create_upload first\./, set.fetch(:description))
    assert_includes set.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::PUT_THEN_PASS_SIGNED_BLOB
    assert_includes set.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::SIGNED_ID_REJECTED
    assert_includes set.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::TRASHED_IDENTITY_REJECTED
    refute_includes set.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::NEEDS_EDIT_ACCESS
    assert_includes remove.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::REMOVE_KEEPS_FIELDS
    assert_includes remove.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::REMOVE_NO_PICTURE
    refute_includes remove.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::NEEDS_EDIT_ACCESS
    assert_equal "Upload workspace picture", upload.fetch(:title)
    refute_includes upload.fetch(:description), RecordingStudioIdentity::Api::ImageActionCopy::NEEDS_EDIT_ACCESS
    assert_equal CREATE_UPLOAD_FIELD_DESCRIPTIONS, upload.fetch(:input)
    assert_equal(
      "Prepares a direct upload for this workspace's one picture. This step does not attach the file. " \
      "The path id is the recording id. Create, list, and show return it as id. " \
      "For a direct upload, send filename, byte_size, checksum, and content_type. " \
      "checksum is the file's MD5, Base64-encoded. " \
      "content_type must be an image type (image/*). byte_size must be at most 10 MB. " \
      "When you cannot PUT the bytes, send data with filename, or send file. " \
      "Send rights_confirmed true only after the user confirms they have the right to upload. " \
      "Returns signed_blob_id, upload.url, upload.headers, and expires_at. " \
      "PUT the file bytes to upload.url with upload.headers, then call workspace_set_image with signed_blob_id. " \
      "The upload URL and the signed id expire. The default lifetime is 5 minutes. " \
      "The signed id only works for this workspace and the same actor.",
      upload.fetch(:description)
    )
    assert_equal(
      "#{upload.fetch(:description)} #{RecordingStudioIdentity::Api::ImageActionCopy::NEEDS_EDIT_ACCESS}",
      RecordingStudioIdentity::Api::ImageActionCopy::CREATE_UPLOAD_DESCRIPTION
    )
    assert_equal(
      CREATE_UPLOAD_FIELD_DESCRIPTIONS,
      RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload.to_h do |field, meta|
        [field.to_s, { description: meta.fetch(:description) }]
      end
    )
    assert_includes openapi_set, RecordingStudioIdentity::Api::ImageActionCopy::NEEDS_EDIT_ACCESS
    assert_includes openapi_remove, RecordingStudioIdentity::Api::ImageActionCopy::NEEDS_EDIT_ACCESS
    assert_equal(
      "The picture is the one Attachable image on this workspace, stored under the name image. " \
      "Use this to store the first picture or replace the current one. " \
      "Pass signed_blob_id from workspace_create_upload, or pass a public HTTPS url of the picture. " \
      "The url must be public HTTPS. Do not send both. " \
      "When you send url, send rights_confirmed. That field is Attachable's create_upload rights_confirmed. " \
      "Call workspace_create_upload on this workspace first when you send signed_blob_id. " \
      "It returns signed_blob_id, upload.url, and upload.headers. " \
      "PUT the file bytes to upload.url with upload.headers, then pass signed_blob_id here. " \
      "A signed id from another recording or another actor is rejected. " \
      "Needs edit access. A trashed workspace is rejected. " \
      "Allowed files are image types (image/*), up to 10 MB. This workspace holds one picture. " \
      "Replacing revises that attachment recording and restores it when it was trashed.",
      openapi_set
    )
    assert_equal(
      "Removes the picture from this workspace. The name, kind, description, and website URL stay. " \
      "Needs edit access. A trashed workspace is rejected. " \
      "If there is no picture, or that picture is already trashed, the call succeeds and changes nothing. " \
      "Otherwise the attachment is trashed. This API does not restore it. " \
      "A later set image revises that same attachment.",
      openapi_remove
    )
  end

  def test_visible_copy_keeps_identity_only_in_tool_names
    allowed = %w[
      create_workspace
      list_workspaces
      show_current_workspace
      show_workspace
      update_current_workspace
      update_workspace
      workspace_create_upload
      workspace_remove_image
      workspace_set_image
    ]
    strings = [
      RecordingStudioIdentity::McpCopy::TYPE_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::LIST_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::SHOW_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::CREATE_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::UPDATE_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::CurrentCopy::SHOW_CURRENT_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::CurrentCopy::UPDATE_CURRENT_DESCRIPTION,
      RecordingStudioIdentity::Api::ImageActionCopy::SET_IMAGE_DESCRIPTION,
      RecordingStudioIdentity::McpCopy::CREATE_UPLOAD_MCP_DESCRIPTION,
      RecordingStudioIdentity::Api::ImageActionCopy::CREATE_UPLOAD_DESCRIPTION,
      RecordingStudioIdentity::Api::ImageActionCopy::REMOVE_IMAGE_DESCRIPTION,
      RecordingStudioIdentity::Api::ImageActionCopy::IDENTITY_JSON,
      RecordingStudioIdentity::Api::ImageActionCopy::SIGNED_BLOB_ID,
      RecordingStudioIdentity::Api::ImageActionCopy::IMAGE_URL,
      RecordingStudioIdentity::Api::ImageActionCopy::CREATE_UPLOAD_SUMMARY,
      RecordingStudioIdentity::McpCopy::SET_IMAGE_DESCRIPTION
    ]
    strings.each do |text|
      remainder = allowed.reduce(text) { |memo, name| memo.gsub(name, "") }
      refute_match(/\bidentity\b/i, remainder, text)
      refute_match(/\bprofile\b/i, remainder, text)
    end
  end

  def test_create_upload_reads_attachable_fields_create_upload
    source = File.read(File.expand_path("../lib/recording_studio_identity/mcp_copy/action_copy.rb", __dir__))

    assert_includes source, "RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload"
    refute_includes source, "CREATE_UPLOAD_FIELDS"
    refute_includes source, "AttachmentContracts::CREATE_UPLOAD_FIELDS"
  end

  def test_create_tool_does_not_bypass_identity_create
    resource = File.read(File.expand_path("../lib/recording_studio_identity/api/identity_resource.rb", __dir__))
    mcp = File.read(File.expand_path("../lib/recording_studio_identity/mcp_copy.rb", __dir__))

    assert_includes resource, "RecordingStudioIdentity.create("
    refute_includes mcp, "RecordingStudio.record!"
    refute_includes mcp, "Identity.new"
  end
end
