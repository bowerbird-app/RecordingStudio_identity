# frozen_string_literal: true

require "test_helper"

class McpCurrentIdentityTest < ActionDispatch::IntegrationTest
  setup do
    assert defined?(::RecordingStudioMcp), "dummy must load recording_studio_mcp"
    @previous_actor = Current.actor
    @owner = user("owner")
    Current.actor = @owner
    @workspace = owned_root(Workspace.create!(name: "Current #{SecureRandom.hex(4)}"))
    @other = owned_root(Workspace.create!(name: "Other #{SecureRandom.hex(4)}"))
    @editor = user("editor")
    @editor_access = grant!(@workspace, @editor, :edit)
    @token, = token_for(@editor_access)
  end

  teardown { Current.actor = @previous_actor }

  test "show and update use this client's root" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    other = RecordingStudioIdentity.create(@other, actor: @owner, kind: "brand", name: "Other Brand")
    recordable_id = identity.recordable_id

    shown = call_tool("show_current_workspace")

    refute shown.dig("result", "isError"), shown.to_json
    assert_equal identity.id, shown.dig("result", "structuredContent", "id")
    assert_equal "Ada", shown.dig("result", "structuredContent", "name")
    assert_equal "person", shown.dig("result", "structuredContent", "kind")

    updated = call_tool("update_current_workspace", name: "Ada Lovelace", description: "Mathematician")

    refute updated.dig("result", "isError"), updated.to_json
    assert_equal identity.id, updated.dig("result", "structuredContent", "id")
    assert_equal "Ada Lovelace", updated.dig("result", "structuredContent", "name")
    assert_equal "Mathematician", updated.dig("result", "structuredContent", "description")
    assert_equal "person", updated.dig("result", "structuredContent", "kind")
    identity.reload
    assert_equal "Ada Lovelace", identity.recordable.name
    refute_equal recordable_id, identity.recordable_id
    assert_equal "Other Brand", other.reload.recordable.name

    again = identity.recordable_id
    repeat = call_tool("update_current_workspace", name: "Ada Lovelace", description: "Mathematician")

    refute repeat.dig("result", "isError"), repeat.to_json
    assert_equal again, identity.reload.recordable_id
  end

  test "an id for another root is refused" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    other = RecordingStudioIdentity.create(@other, actor: @owner, kind: "brand", name: "Other Brand")

    shown = call_tool("show_current_workspace", id: other.id)
    updated = call_tool("update_current_workspace", id: other.id, name: "Hijack")

    assert_equal true, shown.dig("result", "isError"), shown.to_json
    assert_equal true, updated.dig("result", "isError"), updated.to_json
    assert_equal "Ada", identity.reload.recordable.name
    assert_equal "Other Brand", other.reload.recordable.name
    assert_equal identity.id, call_tool("show_current_workspace").dig("result", "structuredContent", "id")
  end

  test "a root with no identity is an error" do
    shown = call_tool("show_current_workspace")
    updated = call_tool("update_current_workspace", name: "Guess")

    assert_equal true, shown.dig("result", "isError"), shown.to_json
    assert_includes shown.dig("result", "content", 0, "text").to_s, "no identity"
    assert_equal true, updated.dig("result", "isError"), updated.to_json
    assert_includes updated.dig("result", "content", 0, "text").to_s, "no identity"
    assert_empty RecordingStudioIdentity.identities(@workspace)
    assert_empty RecordingStudioIdentity.identities(@other)
  end

  test "a root that allows many identities is an error" do
    agency = owned_root(Agency.create!(name: "Agency #{SecureRandom.hex(4)}"))
    kept = RecordingStudioIdentity.create(agency, actor: @owner, kind: "brand", name: "Northwind")
    access = grant!(agency, @editor, :edit)
    @token, client = token_for(access)
    # MCP 0.45 asks token authenticators which API a bearer belongs to, then
    # defaults to public. An Agency key is the operations API.
    authenticator = RecordingStudioApi.register_token_authenticator do |token:|
      next unless token == @token

      { credential: Struct.new(:api_client).new(client) }
    end

    shown = call_tool("show_current_workspace", api: :operations)
    updated = call_tool("update_current_workspace", api: :operations, name: "Guess")

    assert_equal true, shown.dig("result", "isError"), shown.to_json
    assert_includes shown.dig("result", "content", 0, "text").to_s, "allows many workspaces"
    refute_includes shown.dig("result", "content", 0, "text").to_s, "show_identity"
    refute_includes shown.dig("result", "content", 0, "text").to_s, "show_workspace"
    assert_equal true, updated.dig("result", "isError"), updated.to_json
    assert_includes updated.dig("result", "content", 0, "text").to_s, "allows many workspaces"
    refute_includes updated.dig("result", "content", 0, "text").to_s, "update_identity"
    refute_includes updated.dig("result", "content", 0, "text").to_s, "update_workspace"
    assert_equal "Northwind", kept.reload.recordable.name
    assert_equal [kept.id], RecordingStudioIdentity.identities(agency).map(&:id)
  ensure
    RecordingStudioApi.configuration.token_authenticators.delete(authenticator) if authenticator
  end

  test "kind can change on the current identity" do
    identity = RecordingStudioIdentity.create(@workspace, actor: @owner, kind: "person", name: "Ada")
    recordable_id = identity.recordable_id
    events = RecordingStudio::Event.where(recording_id: identity.id).count

    updated = call_tool("update_current_workspace", kind: "brand")

    refute updated.dig("result", "isError"), updated.to_json
    assert_equal identity.id, updated.dig("result", "structuredContent", "id")
    assert_equal "brand", updated.dig("result", "structuredContent", "kind")
    assert_equal "Ada", updated.dig("result", "structuredContent", "name")
    identity.reload
    assert_equal "brand", identity.recordable.kind
    assert_not_equal recordable_id, identity.recordable_id
    assert_equal events + 1, RecordingStudio::Event.where(recording_id: identity.id).count

    rejected = call_tool("update_current_workspace", kind: "mascot")

    assert_equal true, rejected.dig("result", "isError"), rejected.to_json
    assert_includes rejected.dig("result", "content", 0, "text").to_s, "not a configured identity category"
    assert_equal "brand", identity.reload.recordable.kind

    with_categories(company: { label: "Company" }) do
      kept = call_tool("update_current_workspace", kind: "brand", name: "Ada Brand")

      refute kept.dig("result", "isError"), kept.to_json
      assert_equal "brand", kept.dig("result", "structuredContent", "kind")
      assert_equal "Ada Brand", kept.dig("result", "structuredContent", "name")
    end
    assert_equal "brand", identity.reload.recordable.kind
  end

  private

  def with_categories(definitions)
    configuration = RecordingStudioIdentity.configuration
    previous = configuration.categories
    configuration.types = definitions
    yield
  ensure
    configuration.instance_variable_set(:@categories, previous)
  end

  def call_tool(name, api: :public, **arguments)
    path = api.to_sym == :public ? "/recording_studio_mcp" : "/recording_studio_mcp/apis/#{api}"
    post path,
         params: {
           jsonrpc: "2.0",
           id: 1,
           method: "tools/call",
           params: { name: name, arguments: arguments }
         }.to_json,
         headers: {
           "Content-Type" => "application/json",
           "Accept" => "application/json",
           "Authorization" => "Bearer #{@token}"
         }

    assert_response :success, response.body
    JSON.parse(response.body)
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
end
