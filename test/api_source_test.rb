# frozen_string_literal: true

require "test_helper"

class ApiSourceTest < Minitest::Test
  def test_register_has_one_api_availability_check
    source = File.read(File.expand_path("../lib/recording_studio_identity/api.rb", __dir__))

    assert_equal 1, source.scan("defined?(::RecordingStudioApi)").size
    refute_includes source, "const_set"
    refute_includes source, "remove_const"
    assert_includes source, "configuration.each_api"
  end

  def test_handlers_call_existing_identity_methods
    resource = File.read(File.expand_path("../lib/recording_studio_identity/api/identity_resource.rb", __dir__))
    images = File.read(File.expand_path("../lib/recording_studio_identity/api/image_actions.rb", __dir__))
    copy = File.read(File.expand_path("../lib/recording_studio_identity/api/image_action_copy.rb", __dir__))
    contract = File.read(
      File.expand_path("../lib/recording_studio_identity/api/image_action_contract.rb", __dir__)
    )

    assert_includes resource, "RecordingStudioIdentity.identities(parent)"
    assert_includes resource, "RecordingStudioIdentity.find(context.id)"
    assert_includes resource, "RecordingStudioIdentity.create("
    assert_includes resource, "RecordingStudioIdentity.update("
    assert_includes resource, "context: context"
    assert_includes resource, "access_grant.authorize!(recording: parent, role: :edit)"
    assert_includes resource, "access_grant.authorize!(recording: identity, role: :edit)"
    assert_includes images, "RecordingStudioIdentity.set_image("
    assert_includes images, "url: context.params[:url]"
    assert_includes images, "rights_confirmed: context.params[:rights_confirmed]"
    assert_includes images, '"1.1.0"'
    assert_includes images, "RecordingStudioIdentity.remove_image("
    assert_includes images, "capability_action(name, api:)"
    refute_includes copy, "reject_unknown: false"
    assert_includes contract, "reject_unknown: false"
    source = File.read(File.expand_path("../lib/recording_studio_identity.rb", __dir__))
    urls = File.read(File.expand_path("../lib/recording_studio_identity/api/image_url.rb", __dir__))
    assert_includes source, "RecordingStudioAttachable.fetch_upload("
    assert_includes source, "rights_confirmed: rights_confirmed"
    assert_includes urls, "RecordingStudioAttachable.attachment_payload("
    assert_includes urls, "dig(:urls, :file_url)"
    refute_includes urls, "with_origin"
    refute_includes urls, "public_origin"
    refute_includes source, "Net::HTTP"
    refute_includes source, "SafeRemoteFetch"
  end

  def test_engine_registers_the_api_after_reload
    names = RecordingStudioIdentity::Engine.initializers.map(&:name)

    assert_includes names, "recording_studio_identity.api"
    assert_includes names, "recording_studio_identity.mcp"
  end

  def test_does_not_fake_recording_studio_api
    Dir[File.expand_path("../lib/**/*.rb", __dir__)].each do |path|
      source = File.read(path)
      refute_includes source, "const_set", "#{path} must not fake constants"
      refute_includes source, "remove_const", "#{path} must not fake constants"
    end
  end
end
