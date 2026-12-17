# frozen_string_literal: true

require "test_helper"
require "base64"
require "digest"
require "stringio"

class IdentitiesRecordingStudioApiTest < ActionDispatch::IntegrationTest
  BASE = "/recording_studio_api/api/v1"

  setup do
    @previous_actor = Current.actor
    @owner = user("owner")
    @editor = user("editor")
    @viewer = user("viewer")
    Current.actor = @owner
    @workspace = owned_root(Workspace.create!(name: "API Workspace #{SecureRandom.hex(4)}"))
    @agency = owned_root(Agency.create!(name: "API Agency #{SecureRandom.hex(4)}"))
    @stranger = user("stranger")
    @other = owned_root(Workspace.create!(name: "Other workspace #{SecureRandom.hex(4)}"), actor: @stranger)
    @editor_access = grant!(@workspace, @editor, :edit)
    @viewer_access = grant!(@workspace, @viewer, :view)
    @agency_editor_access = grant!(@agency, @editor, :edit)
    @editor_token, @editor_client = token_for(@editor_access)
    @viewer_token, = token_for(@viewer_access)
  end

  teardown { Current.actor = @previous_actor }

  test "index show create and update go through identity reads and writes" do
    listed = call(:get, "/identities", @editor_token, parent_id: @workspace.id)
    assert_response :success, response.body
    assert_equal [], listed.fetch("records")

    created = call(
      :post, "/identities", @editor_token,
      parent_id: @workspace.id, kind: "person", name: "Ada Lovelace"
    )
    assert_response :created, response.body
    assert_equal "Ada Lovelace", created.fetch("name")
    assert_equal "person", created.fetch("kind")
    assert_equal @workspace.id, created.fetch("parent_id")
    identity_id = created.fetch("id")
    assert_equal identity_id, RecordingStudioIdentity.identities(@workspace).sole.id

    shown = call(:get, "/identities/#{identity_id}", @editor_token)
    assert_response :success, response.body
    assert_equal "Ada Lovelace", shown.fetch("name")
    assert_equal identity_id, RecordingStudioIdentity.find(identity_id).id

    updated = call(:patch, "/identities/#{identity_id}", @editor_token, description: "Mathematician")
    assert_response :success, response.body
    assert_equal "Mathematician", updated.fetch("description")
    assert_equal "Mathematician", RecordingStudioIdentity.find(identity_id).recordable.description
  end

  test "identity_set_image and identity_remove_image are edit capability actions" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    blob_id = signed_png_id(identity)

    set = call(:post, "/identities/#{identity.id}/actions/identity_set_image", @editor_token, signed_blob_id: blob_id)
    assert_response :success, response.body
    assert RecordingStudioIdentity.image(identity.reload)

    removed = call(:post, "/identities/#{identity.id}/actions/identity_remove_image", @editor_token)
    assert_response :success, response.body
    assert_nil RecordingStudioIdentity.image(identity.reload)
    assert_equal identity.id, removed.fetch("id")
    assert_nil removed.fetch("image_url")
  end

  test "show returns image_url when the identity has a picture" do
    identity = identity_with_picture
    shown = call(:get, "/identities/#{identity.id}", @editor_token)

    assert_response :success, response.body
    assert_equal attachment_file_path(identity), shown.fetch("image_url")
  end

  test "show returns null image_url when the identity has no picture" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    shown = call(:get, "/identities/#{identity.id}", @editor_token)

    assert_response :success, response.body
    assert_nil shown.fetch("image_url")
  end

  test "identity_set_image returns image_url" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    set = call(
      :post, "/identities/#{identity.id}/actions/identity_set_image", @editor_token,
      signed_blob_id: signed_png_id(identity)
    )

    assert_response :success, response.body
    assert_equal attachment_file_path(identity.reload), set.fetch("image_url")
  end

  test "identity_set_background_image and identity_remove_background_image round trip the cover" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    bytes = TINY_PNG
    ticket = call(
      :post, "/identities/#{identity.id}/actions/create_upload", @editor_token,
      upload_fields(bytes, slot: "background")
    )
    assert_response :success, response.body
    put_bytes(ticket.fetch("upload").fetch("url"), bytes, ticket.fetch("upload").fetch("headers"))

    set = call(
      :post, "/identities/#{identity.id}/actions/identity_set_background_image", @editor_token,
      signed_blob_id: ticket.fetch("signed_blob_id")
    )
    assert_response :success, response.body
    assert set.fetch("background_image_url").present?
    assert_nil set.fetch("image_url")
    assert_equal "background", RecordingStudioIdentity.background_image(identity.reload).recordable.slot

    shown = call(:get, "/identities/#{identity.id}", @editor_token)
    assert_equal set.fetch("background_image_url"), shown.fetch("background_image_url")

    removed = call(:post, "/identities/#{identity.id}/actions/identity_remove_background_image", @editor_token)
    assert_response :success, response.body
    assert_nil removed.fetch("background_image_url")
    assert_nil RecordingStudioIdentity.background_image(identity.reload)
  end

  test "identity_remove_image returns null image_url" do
    identity = identity_with_picture
    removed = call(:post, "/identities/#{identity.id}/actions/identity_remove_image", @editor_token)

    assert_response :success, response.body
    assert_nil removed.fetch("image_url")
    assert_nil RecordingStudioIdentity.image(identity.reload)

    shown = call(:get, "/identities/#{identity.id}", @editor_token)
    assert_response :success, response.body
    assert_nil shown.fetch("image_url")
  end

  test "show image_url does not raise when direct_url_host is unset" do
    configuration = RecordingStudioAttachable.configuration
    previous_mode = configuration.url_mode
    previous_host = configuration.direct_url_host
    configuration.url_mode = :rails
    configuration.direct_url_host = nil

    identity = identity_with_picture
    shown = call(:get, "/identities/#{identity.id}", @editor_token)

    assert_nil configuration.direct_url_host
    assert_response :success, response.body
    assert_equal attachment_file_path(identity), shown.fetch("image_url")
  ensure
    configuration.url_mode = previous_mode
    configuration.direct_url_host = previous_host
  end

  test "show image_url uses a configured direct url mode" do
    configuration = RecordingStudioAttachable.configuration
    previous_mode = configuration.url_mode
    previous_host = configuration.direct_url_host
    configuration.url_mode = :direct
    configuration.direct_url_host = "images.example.com"

    identity = identity_with_picture
    shown = call(:get, "/identities/#{identity.id}", @editor_token)
    key = RecordingStudioIdentity.image(identity).recordable.file.blob.key

    assert_response :success, response.body
    assert_equal "https://images.example.com/#{key}", shown.fetch("image_url")
  ensure
    configuration.url_mode = previous_mode
    configuration.direct_url_host = previous_host
  end

  test "index paginates identities with limit and pagination_token" do
    first = RecordingStudioIdentity.create(@agency, actor: @owner, kind: "person", name: "Ada")
    second = RecordingStudioIdentity.create(@agency, actor: @owner, kind: "brand", name: "Acme")
    expected_ids = [first.id, second.id].sort
    agency_token, = token_for(@agency_editor_access)

    page = call(:get, "/identities", agency_token, parent_id: @agency.id, limit: 1, api: :operations)
    assert_response :success, response.body
    seen = page.fetch("records").map { |record| record.fetch("id") }
    assert_equal 1, seen.size
    token = page.fetch("meta").fetch("next_pagination_token")
    assert token.present?

    while token.present?
      page = call(:get, "/identities", agency_token, parent_id: @agency.id, limit: 1, pagination_token: token, api: :operations)
      assert_response :success, response.body
      seen.concat(page.fetch("records").map { |record| record.fetch("id") })
      token = page.fetch("meta")["next_pagination_token"]
    end

    assert_equal expected_ids, seen.sort
    assert_equal expected_ids.size, seen.size
  end

  test "view can read and is forbidden from writes" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")

    call(:get, "/identities", @viewer_token, parent_id: @workspace.id)
    assert_response :success, response.body

    call(:get, "/identities/#{identity.id}", @viewer_token)
    assert_response :success, response.body

    call(:post, "/identities", @viewer_token, parent_id: @workspace.id, kind: "brand", name: "Other")
    assert_response :forbidden, response.body

    call(:patch, "/identities/#{identity.id}", @viewer_token, description: "Nope")
    assert_response :forbidden, response.body

    call(
      :post, "/identities/#{identity.id}/actions/identity_set_image", @viewer_token,
      signed_blob_id: signed_png_id(identity)
    )
    assert_response :forbidden, response.body

    call(:post, "/identities/#{identity.id}/actions/identity_remove_image", @viewer_token)
    assert_response :forbidden, response.body

    call(:post, "/identities/#{identity.id}/actions/create_upload", @viewer_token, upload_fields(TINY_PNG))
    assert_response :forbidden, response.body
  end

  test "an identity in another workspace is not found" do
    stranger_identity = RecordingStudioIdentity.create(@other, actor: @stranger, kind: "person", name: "Elsewhere")

    call(:get, "/identities/#{stranger_identity.id}", @editor_token)
    assert_response :not_found, response.body

    call(:patch, "/identities/#{stranger_identity.id}", @editor_token, description: "Nope")
    assert_response :not_found, response.body

    call(:get, "/identities", @editor_token, parent_id: @other.id)
    assert_response :not_found, response.body
  end

  test "json trash paths refuse a workspace identity and update still works" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")

    call(:post, "/identities/#{identity.id}/actions/trashable_trash", @editor_token)
    assert_response :unprocessable_entity, response.body
    assert_nil identity.reload.trashed_at

    call(:delete, "/identities/#{identity.id}", @editor_token)
    assert_response :unprocessable_entity, response.body
    assert_nil identity.reload.trashed_at

    updated = call(:patch, "/identities/#{identity.id}", @editor_token, description: "Still here")
    assert_response :success, response.body
    assert_equal "Still here", updated.fetch("description")
    assert_nil identity.reload.trashed_at
  end

  test "a second create on a one-slot parent is refused" do
    created = call(
      :post, "/identities", @editor_token,
      parent_id: @workspace.id, kind: "person", name: "Ada Lovelace"
    )
    assert_response :created, response.body

    call(
      :post, "/identities", @editor_token,
      parent_id: @workspace.id, kind: "brand", name: "Other"
    )
    assert_response :unprocessable_entity, response.body
    assert_includes response.body, "already the identity here"
    assert_equal created.fetch("id"), RecordingStudioIdentity.identities(@workspace).sole.id
  end

  test "kind can change on update and a retired kind can stay" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    recordable_id = identity.recordable_id
    events = RecordingStudio::Event.where(recording_id: identity.id).count

    updated = call(:patch, "/identities/#{identity.id}", @editor_token, kind: "brand")
    assert_response :success, response.body
    assert_equal identity.id, updated.fetch("id")
    assert_equal "brand", updated.fetch("kind")
    identity.reload
    assert_equal "brand", identity.recordable.kind
    assert_equal "Ada", identity.recordable.name
    assert_not_equal recordable_id, identity.recordable_id
    assert_equal events + 1, RecordingStudio::Event.where(recording_id: identity.id).count

    call(:patch, "/identities/#{identity.id}", @editor_token, kind: "mascot")
    assert_response :unprocessable_entity, response.body
    assert_includes response.body, "not a configured identity category"
    assert_equal "brand", identity.reload.recordable.kind

    with_categories(company: { label: "Company" }) do
      kept = call(:patch, "/identities/#{identity.id}", @editor_token, kind: "brand", name: "Ada Brand")
      assert_response :success, response.body
      assert_equal "brand", kept.fetch("kind")
      assert_equal "Ada Brand", kept.fetch("name")

      omitted = call(:patch, "/identities/#{identity.id}", @editor_token, description: "Still a brand")
      assert_response :success, response.body
      assert_equal "brand", omitted.fetch("kind")
    end
    assert_equal "brand", identity.reload.recordable.kind
    assert_equal "Still a brand", identity.recordable.description
  end

  test "identity api registration matches ui roles and skips trash attach helpers" do
    registration = RecordingStudioApi.recordable_registration_for("RecordingStudioIdentity::Identity")
    assert_equal %i[create index show update], registration.operations
    assert_equal %w[
      create_upload identity_remove_background_image identity_remove_image
      identity_set_background_image identity_set_image
    ], registration.capability_actions
    assert_equal false, registration.auto_capability_actions
    refute_includes registration.immutable_fields, "kind"
    document = RecordingStudioApi::Services::OpenapiDocument.call
    patch = document[:paths]["/recording_studio_api/api/v1/identities/{id}"]["patch"]
    kind = request_property(patch, "kind")
    assert_equal %w[brand company organisation person], Array(kind[:enum] || kind["enum"]).sort
    assert_includes patch[:description], "configured category"
    refute_includes patch[:description], "kind cannot"

    set_image = RecordingStudioApi.capability_action(:identity_set_image)
    remove_image = RecordingStudioApi.capability_action(:identity_remove_image)
    assert_equal :edit, set_image.required_role
    assert_equal :edit, remove_image.required_role
    assert_equal :identity_image, set_image.capability
    assert_equal :identity_image, remove_image.capability
    assert_equal RecordingStudioIdentity::Api::IdentityResource::Index,
                 RecordingStudioApi.resource_handler("RecordingStudioIdentity::Identity", :index)
    assert_equal RecordingStudioIdentity::Identity::CREATE_FIELDS, RecordingStudioIdentity::Api::FIELDS
  end

  test "image and current identity outputs document the identity record" do
    identity = RecordingStudioIdentity.create(
      @workspace, actor: @owner, kind: "person", name: "Ada",
      description: "Mathematician", website_url: "https://ada.example"
    )
    shown = call(:get, "/identities/#{identity.id}", @editor_token)
    set = call(
      :post, "/identities/#{identity.id}/actions/identity_set_image", @editor_token,
      signed_blob_id: signed_png_id(identity)
    )
    removed = call(:post, "/identities/#{identity.id}/actions/identity_remove_image", @editor_token)
    current = call(:get, "/current_identity", @editor_token)
    updated = call(:patch, "/current_identity", @editor_token, name: "Ada Lovelace")
    record_keys = shown.keys.sort

    assert_response :success, response.body
    [set, removed, current, updated].each do |body|
      assert_equal record_keys, body.keys.sort
    end

    %i[public operations].each do |api|
      document = RecordingStudioApi::Services::OpenapiDocument.call(api: api)
      show = document[:paths].find { |path, _verbs| path.end_with?("/identities/{id}") }.last.fetch("get")
      documented = {
        identity_set_image: image_operation(document, "identity_set_image"),
        identity_remove_image: image_operation(document, "identity_remove_image"),
        identity_set_background_image: image_operation(document, "identity_set_background_image"),
        identity_remove_background_image: image_operation(document, "identity_remove_background_image"),
        show_current_identity: current_identity_operation(document, "get"),
        update_current_identity: current_identity_operation(document, "patch")
      }
      show_properties = response_properties(show)

      documented.each do |name, operation|
        assert_equal show_properties, response_properties(operation), "#{api} #{name}"
        assert_equal record_keys, response_properties(operation).keys.sort, "#{api} #{name}"
      end

      {
        identity_set_image: "workspace_set_image",
        identity_remove_image: "workspace_remove_image",
        identity_set_background_image: "workspace_set_background_image",
        identity_remove_background_image: "workspace_remove_background_image",
        show_current_identity: "show_current_identity",
        update_current_identity: "update_current_identity"
      }.each do |name, tool_name|
        assert_equal show_properties, mcp_output_properties(api, tool_name), "#{api} #{name}"
      end
    end
  end

  test "identity image docs name the upload, the recording id, and the Workspace group" do
    document = RecordingStudioApi::Services::OpenapiDocument.call
    set_image = image_operation(document, "identity_set_image")
    remove_image = image_operation(document, "identity_remove_image")
    stored_set = RecordingStudioApi.capability_action(:identity_set_image).openapi
    stored_remove = RecordingStudioApi.capability_action(:identity_remove_image).openapi

    assert_equal "Set image", stored_set[:title]
    assert_equal "Store or replace the one picture on this workspace.", stored_set[:summary]
    assert_equal "The recording id. Create, list, and show return it as id.",
                 stored_set[:parameters].first[:description]
    assert_includes stored_set.dig(:responses, :"200", :description), "image_url is the picture URL"
    assert_equal "Set image", set_image[:title]
    assert_equal "Store or replace the one picture on this workspace.", set_image[:summary]
    assert_includes set_image[:description], "Call create_upload on this workspace first. Omit slot, or send slot image."
    assert_includes set_image[:description], "PUT the file bytes to upload.url with upload.headers"
    assert_includes set_image[:description], "image/*"
    assert_includes set_image[:description], "10 MB"
    assert_includes set_image[:description], "trashed workspace is rejected"
    refute_includes set_image[:title], "Identity"
    refute_includes set_image[:summary], "Identity -"
    assert_equal ["Identity"], set_image[:tags]

    id_param = set_image[:parameters].find { |param| param["name"] == "id" }
    assert_equal "The recording id. Create, list, and show return it as id.", id_param["description"]
    refute_equal "Path parameter id.", id_param["description"]
    refute_equal "Resource identifier.", id_param["description"]

    blob = set_image.dig(:requestBody, :content, "application/json", :schema, :properties, "signed_blob_id")
    assert_includes blob[:description], "create_upload on this workspace"
    assert_includes set_image.dig(:responses, "200", "description"), "image_url is the picture URL"
    assert_equal({ "type" => "string", "nullable" => true }, response_property(set_image, "image_url"))
    assert_equal({ "type" => "string", "nullable" => true }, response_property(remove_image, "image_url"))

    assert_equal "Remove image", stored_remove[:title]
    assert_equal "Remove the picture from this workspace.", stored_remove[:summary]
    assert_equal "Remove image", remove_image[:title]
    assert_equal "Remove the picture from this workspace.", remove_image[:summary]
    assert_includes remove_image[:description], "changes nothing"
    assert_includes remove_image[:description], "already trashed"
    refute_includes remove_image[:title], "Identity"
    refute_includes remove_image[:summary], "Identity -"

    identity_group = document[:"x-tagGroups"].find { |group| group[:name] == "Workspace" }
    assert_includes identity_group[:tags], "Identity"
    identity_tag = document[:tags].find { |tag| tag[:name] == "Identity" }
    assert_equal "A public workspace for a person, company, brand, or organisation. The id is the recording id.",
                 identity_tag[:description]
    registration = RecordingStudioApi.recordable_registration_for("RecordingStudioIdentity::Identity")
    assert_equal ["Workspace"], registration.openapi[:tags]
    assert_equal "Workspace", registration.openapi.dig(:tag, :group)
    assert_equal "List workspaces", registration.openapi.dig(:index, :summary)
    assert_equal "Show workspace", registration.openapi.dig(:show, :summary)
    assert_equal "Create workspace", registration.openapi.dig(:create, :summary)
    assert_equal "Update workspace", registration.openapi.dig(:update, :summary)
    assert_includes registration.openapi.dig(:index, :description), "Lists workspaces under a parent."
    assert_includes registration.openapi.dig(:show, :description), "Returns one workspace."
    assert_includes registration.openapi.dig(:create, :description), "Adds a workspace under a parent."
    assert_includes registration.openapi.dig(:update, :description), "Revises this workspace."
    show = document[:paths]["/recording_studio_api/api/v1/identities/{id}"]["get"]
    assert_equal "Show workspace", show[:summary]
    assert_includes show[:description], "image_url is the picture URL"
    assert_includes show[:description], "background_image_url is the cover URL"
    assert_equal({ "type" => "string", "nullable" => true }, response_property(show, "image_url"))
    assert_equal({ "type" => "string", "nullable" => true }, response_property(show, "background_image_url"))
    refute_includes registration.writable_attributes, "image_url"
    refute_includes registration.writable_attributes, "background_image_url"
    assert_includes registration.output_keys, "image_url"
    assert_includes registration.output_keys, "background_image_url"

    upload = image_operation(document, "create_upload")
    stored_upload = RecordingStudioApi.capability_action(:create_upload).openapi_for(
      type: "RecordingStudioIdentity::Identity"
    )
    assert_equal "Upload workspace picture", stored_upload[:title]
    assert_equal "Prepare an upload for this workspace's picture or cover.", stored_upload[:summary]
    assert_equal "Upload workspace picture", upload[:title]
    assert_equal "Prepare an upload for this workspace's picture or cover.", upload[:summary]
    assert_includes upload[:description], "The path id is the recording id"
    assert_includes upload[:description], "filename, byte_size, checksum, and content_type"
    assert_includes upload[:description], "MD5, Base64-encoded"
    assert_includes upload[:description], "send data with filename, or send file"
    assert_includes upload[:description], "rights_confirmed"
    assert_includes upload[:description], "signed_blob_id, upload.url, upload.headers, and expires_at"
    assert_includes upload[:description], "image/*"
    assert_includes upload[:description], "10 MB"
    assert_includes upload[:description], "5 minutes"
    assert_includes upload[:description], "same actor"
    assert_includes upload[:description], "workspace_set_image"
    refute_includes upload[:description], "then call identity_set_image"
    assert_equal(
      RecordingStudioIdentity::Api::ImageActionCopy::CREATE_UPLOAD_DESCRIPTION,
      stored_upload[:description]
    )
    assert_equal(
      RecordingStudioIdentity::Api::ImageActionCopy::CREATE_UPLOAD_DESCRIPTION,
      upload[:description]
    )
    assert_equal CREATE_UPLOAD_FIELD_DESCRIPTIONS, create_upload_openapi_field_descriptions(upload)
    refute_includes upload[:title], "Identity"
    assert_equal ["Identity"], upload[:tags]
    upload_id = upload[:parameters].find { |param| param["name"] == "id" }
    assert upload_id["description"].present?
    refute_equal "Path parameter id.", upload_id["description"]
  end

  test "create_upload without a slot still sets the picture and a blob with no slot cannot set the cover" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    bytes = TINY_PNG
    ticket = call(
      :post, "/identities/#{identity.id}/actions/create_upload", @editor_token, upload_fields(bytes, slot: nil)
    )
    assert_response :success, response.body
    put_bytes(ticket.fetch("upload").fetch("url"), bytes, ticket.fetch("upload").fetch("headers"))
    assert_includes [200, 204], response.status

    set = call(
      :post, "/identities/#{identity.id}/actions/identity_set_image", @editor_token,
      signed_blob_id: ticket.fetch("signed_blob_id")
    )
    assert_response :success, response.body
    image = RecordingStudioIdentity.image(identity.reload)
    assert image
    assert_equal "image", image.recordable.slot

    unsigned = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(bytes), filename: "plain.png", content_type: "image/png", identify: false,
      metadata: RecordingStudioAttachable::DirectUpload.metadata_for(recording: identity, actor: @editor_client)
    )
    call(
      :post, "/identities/#{identity.id}/actions/identity_set_background_image", @editor_token,
      signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(unsigned)
    )
    assert_response :unprocessable_entity, response.body
    assert_includes response.body, "Blob was not issued for this slot"
    assert_nil RecordingStudioIdentity.background_image(identity.reload)
  end

  test "create_upload then set_image stores the picture" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    bytes = TINY_PNG
    ticket = call(:post, "/identities/#{identity.id}/actions/create_upload", @editor_token, upload_fields(bytes))
    assert_response :success, response.body
    signed_blob_id = ticket.fetch("signed_blob_id")
    url = ticket.fetch("upload").fetch("url")
    headers = ticket.fetch("upload").fetch("headers")
    assert ticket.fetch("expires_at").present?

    put_bytes(url, bytes, headers)
    assert_includes [200, 204], response.status

    set = call(
      :post, "/identities/#{identity.id}/actions/identity_set_image", @editor_token,
      signed_blob_id: signed_blob_id
    )
    assert_response :success, response.body
    assert_equal identity.id, set.fetch("id")
    image = RecordingStudioIdentity.image(identity.reload)
    assert image
    assert_equal "portrait.png", image.recordable.file.blob.filename.to_s
  end

  test "identity image actions do not leak onto other attachable api types" do
    unless RecordingStudio.capability_enabled?(:attachable, for: "Page")
      RecordingStudio.enable_capability(:attachable, on: Page)
    end
    unless RecordingStudioApi.recordable_registration_for("Page")
      RecordingStudioApi.register_recordable_type_api(
        "Page",
        operations: %i[index show],
        serializer: ->(page, **) { { title: page.title } },
        output_keys: { title: { type: "string" } }
      )
    end

    assert RecordingStudio.capability_enabled?(:attachable, for: "Page")
    assert RecordingStudioApi.recordable_registration_for("Page")
    page_actions = RecordingStudioApi.capability_actions_for("Page").map(&:name)
    refute_includes page_actions, "identity_set_image"
    refute_includes page_actions, "identity_remove_image"
  end

  private

  def identity_with_picture
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    call(
      :post, "/identities/#{identity.id}/actions/identity_set_image", @editor_token,
      signed_blob_id: signed_png_id(identity)
    )
    assert_response :success, response.body
    identity.reload
  end

  def attachment_file_path(identity)
    image = RecordingStudioIdentity.image(identity)
    RecordingStudioAttachable::Engine.routes.url_helpers.attachment_file_path(image)
  end

  def response_property(operation, name)
    response_properties(operation).fetch(name.to_s)
  end

  def response_properties(operation)
    operation.dig(:responses, "200", "content", "application/json", "schema", "properties")
  end

  def current_identity_operation(document, verb)
    _path, verbs = document[:paths].find { |path, _verbs| path.end_with?("/current_identity") }
    verbs.fetch(verb)
  end

  def mcp_output_properties(api, tool_name)
    surface = RecordingStudioMcp::ToolSurface.for(api: api)
    entry = surface.tool_entries.find { |item| item.definition[:name] == tool_name }
    schema = entry.definition[:outputSchema]
    properties = schema[:properties] || schema["properties"]
    properties.deep_stringify_keys
  end

  def request_property(operation, name)
    body = operation[:requestBody] || operation["requestBody"]
    schema = body.dig(:content, "application/json", :schema) || body.dig("content", "application/json", "schema")
    properties = schema[:properties] || schema["properties"]
    properties[name.to_s] || properties[name.to_sym]
  end

  def with_categories(definitions)
    configuration = RecordingStudioIdentity.configuration
    previous = configuration.categories
    configuration.types = definitions
    yield
  ensure
    configuration.instance_variable_set(:@categories, previous)
  end

  def image_operation(document, action_name)
    _path, verbs = document[:paths].find do |path, _verbs|
      path.include?("/identities/") && path.end_with?("/actions/#{action_name}")
    end
    verbs.fetch("post")
  end

  def upload_fields(bytes, slot: "image")
    fields = {
      filename: "portrait.png",
      byte_size: bytes.bytesize,
      checksum: Base64.strict_encode64(Digest::MD5.digest(bytes)),
      content_type: "image/png",
      rights_confirmed: true
    }
    fields[:slot] = slot if slot
    fields
  end

  CREATE_UPLOAD_FIELD_DESCRIPTIONS = {
    "filename" => "File name to store, such as cover.jpg. Send it with data. A direct upload needs it too. " \
                  "Optional when you send file.",
    "byte_size" => "The file size in bytes. Required. Use zero or more. The size cap is 10 MB.",
    "checksum" => "MD5 checksum of the file bytes, Base64-encoded, as Active Storage expects. " \
                  "Required for a direct upload. Omit it when you send data or file.",
    "content_type" => "The file type, such as image/png. Required. This record allows image/*. " \
                      "image/* does not include image/svg+xml.",
    "data" => "Base64 file bytes, or a base64 data URI. Send this with filename when the client can send the bytes. " \
              "Data uploads can be up to 2 MB. For a file attached in ChatGPT, send file. " \
              "For a public web image, call import_attachment.",
    "file" => "A file the user attached in ChatGPT. Send download_url and file_id. " \
              "mime_type is only a hint. The bytes decide the stored type. file_name is the name to store. " \
              "If attaching the file fails for any reason, including a ChatGPT UNREGISTERED_FILE_REFERENCE error, " \
              "ask the user for a public web link (URL) to the image or file and call import_attachment.",
    "rights_confirmed" => "Ask the user this exact question and send true only if they say yes: " \
                          '"Do you confirm you have the right to upload this image or file?"',
    "slot" => "Slot name when this record declares slots, such as avatar or gallery. " \
              "Send it on upload, attach, import, and list. Required when slots are declared. " \
              "Rejected when this record has no slots. A one-file slot replaces the current file."
  }.freeze

  def create_upload_openapi_field_descriptions(upload)
    schema = upload.dig(:requestBody, :content, "application/json", :schema) ||
             upload.dig("requestBody", "content", "application/json", "schema")
    properties = schema[:properties] || schema["properties"]
    properties.to_h { |name, meta| [name.to_s, meta[:description] || meta["description"]] }
  end

  def put_bytes(url, bytes, headers)
    uri = URI.parse(url)
    put uri.request_uri, params: bytes, headers: headers.transform_keys(&:to_s)
  end

  def user(name)
    User.create!(
      email: "#{name}-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
  end

  def owned_root(recordable, actor: @owner)
    root = RecordingStudio.create_root_recording!(recordable, actor: actor)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor:)
    raise result.error if result.failure?

    root
  end

  def grant!(recording, actor, role)
    result = RecordingStudioAccessible.grant_access(recording:, actor:, role:, manager_actor: @owner)
    raise result.error if result.failure?

    result.value
  end

  def token_for(access_recording)
    access_point = access_recording.parent_recording || access_recording.root_recording
    register_operations_access_point!(access_point)
    provision = RecordingStudioApi::Services::ProvisionApiClient.call(
      access_point_recording: access_point,
      manager_actor: @owner,
      role: access_recording.recordable.role,
      name: "Client #{SecureRandom.hex(3)}"
    )
    raise provision.error unless provision.success?

    issued = RecordingStudioApi::Services::IssueOauthAccessToken.call(
      grant_type: "client_credentials",
      client_id: provision.value.fetch(:credential).oauth_client_id,
      client_secret: provision.value.fetch(:token),
      api: provision.value.fetch(:api_client).api_key
    )
    raise issued.error unless issued.success?

    [issued.value.fetch(:access_token), provision.value.fetch(:api_client)]
  end

  # Operations keys belong to Agency. That API only accepts an access point
  # whose type is registered on it.
  def register_operations_access_point!(access_point)
    return unless access_point&.recordable_type == "Agency"
    return if RecordingStudioApi.recordable_registration_for("Agency", api: :operations)

    RecordingStudioApi.register_recordable_type_api(
      "Agency",
      api: :operations,
      operations: %i[show],
      serializer: ->(agency, **) { { name: agency.name } },
      output_keys: { name: { type: "string" } }
    )
  end

  def call(method, path, token, params = {})
    api = params.delete(:api) || :public
    base = api.to_sym == :public ? BASE : "/recording_studio_api/apis/#{api}/v1"
    send(method, "#{base}#{path}", params:, headers: {
      "Authorization" => "Bearer #{token}",
      "Accept" => "application/json"
    }, as: :json)
    response.media_type.to_s.include?("json") ? JSON.parse(response.body) : {}
  rescue JSON::ParserError
    {}
  end

  def signed_png_id(identity)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(TINY_PNG),
      filename: "portrait.png",
      content_type: "image/png",
      identify: false,
      metadata: RecordingStudioAttachable::DirectUpload.metadata_for(
        recording: identity, actor: @editor_client, slot: "image"
      )
    )
    RecordingStudioAttachable::DirectUpload.sign(blob)
  end

  TINY_PNG = Base64.decode64(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
  ).freeze
end
