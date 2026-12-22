# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class IdentityModalTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    load_seeds
    @user = User.find_by!(email: "admin@admin.com")
    sign_in @user
    @studio = RecordingStudio::Recording.find_by!(recordable: Workspace.find_by!(name: "Studio Workspace"))
    @agency = RecordingStudio::Recording.find_by!(recordable: Agency.find_by!(name: "Harbour Agency"))
    @identity = RecordingStudioIdentity.identity(@studio)
    @agency_identity = RecordingStudioIdentity.identities(@agency).find { |item| item.recordable.name == "Northwind" }
    @show_modal_id = "identity-show-#{@identity.id}"
    @edit_modal_id = "identity-edit-#{@identity.id}"
    @show_frame = "#{@show_modal_id}-screen"
    @edit_frame = "#{@edit_modal_id}-screen"
  end

  test "home renders show and edit navigable modals and still links to the full page" do
    get root_path

    assert_response :success
    assert_select "a[href=?]", recording_studio_identity.identity_path(@identity), text: "Open page"
    assert_select "button[data-modal-id=?]", @show_modal_id, text: "Show modal"
    assert_select "button[data-modal-id=?]", @edit_modal_id, text: "Edit modal"
    assert_select "##{@show_modal_id}[data-controller='flat-pack--modal flat-pack--navigable']" do
      assert_select "turbo-frame##{@show_frame}[src=?]", recording_studio_identity.identity_path(@identity)
    end
    assert_select "##{@edit_modal_id}[data-controller='flat-pack--modal flat-pack--navigable']" do
      assert_select "turbo-frame##{@edit_frame}[src=?]", recording_studio_identity.edit_identity_path(@identity)
    end
  end

  test "show modal renders the identity without the page layout" do
    get recording_studio_identity.identity_path(@identity), headers: frame_headers(@show_frame)

    assert_response :success
    assert_modal_screen @show_frame, title: "Sarah Jones"
    assert_select "h2", text: "Sarah Jones"
    assert_select "nav.flat-pack-page-nav", count: 0
    assert_select "[data-recording-studio-default-layout]", count: 0
    assert_select "[class*='md:grid-cols-2']", count: 0
    assert_select "[class*='grid-cols-1']"
    assert_select "[data-fp-screen-header-actions] a[href=?][data-fp-nav=push]",
                  recording_studio_identity.edit_identity_path(@identity, from_show: "1"),
                  text: "Edit"
    assert_select "[data-fp-screen-header-actions] a", text: "Edit press profile", count: 0
  end

  test "show modal edit link opens the edit screen in the same frame" do
    get recording_studio_identity.edit_identity_path(@identity, from_show: "1"),
        headers: frame_headers(@show_frame)

    assert_response :success
    assert_modal_screen @show_frame, title: "Edit press profile"
    assert_select "input[name='identity[name]'][value='Sarah Jones']"
    assert_select "input[type=file][name='identity[image]']"
    assert_select "input[type=file][name='identity[background_image]']"
    assert_select "button[data-fp-nav=back]", text: "Cancel"
    assert_select "input[name=from_show][value='1']"
  end

  test "edit modal renders the form without the page layout" do
    get recording_studio_identity.edit_identity_path(@agency_identity),
        headers: frame_headers("host-edit-screen")

    assert_response :success
    assert_modal_screen "host-edit-screen", title: "Edit press profile"
    assert_select "input[name='identity[name]'][value=Northwind]"
    assert_select "input[type=file][name='identity[image]']"
    assert_select "input[type=file][name='identity[background_image]']"
    assert_select "[data-controller~='flat-pack--unsaved-changes']"
    assert_select "button[data-fp-nav=close]", text: "Cancel"
    assert_select "[data-controller~='flat-pack--trash-button']"
    assert_select "nav.flat-pack-page-nav", count: 0
  end

  test "a blank name stays on the edit modal with 422" do
    patch recording_studio_identity.identity_path(@identity),
          params: { identity: { name: "", description: "Photographer", website_url: "https://example.com" } },
          headers: frame_headers(@edit_frame)

    assert_response :unprocessable_content
    assert_modal_screen @edit_frame, title: "Edit press profile"
    assert_includes response.body, "The press profile could not be saved"
    assert_equal "Sarah Jones", @identity.reload.recordable.name
  end

  test "a rejected image stays on the edit modal with 422" do
    patch recording_studio_identity.identity_path(@identity),
          params: {
            identity: { name: "Sarah Jones", description: "Photographer", website_url: "https://example.com" },
            image: { signed_blob_id: "not-a-real-blob" }
          },
          headers: frame_headers(@edit_frame)

    assert_response :unprocessable_content
    assert_modal_screen @edit_frame, title: "Edit press profile"
    assert_select "input[name='identity[name]'][value='Sarah Jones']"
  end

  test "saving from the edit modal closes it and refreshes the page" do
    patch recording_studio_identity.identity_path(@identity),
          params: { identity: { name: "Sarah Jones", description: "Studio photographer", website_url: "https://example.com" } },
          headers: frame_headers(@edit_frame),
          as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'action="flat_pack_modal_close"'
    assert_includes response.body, %(target="#{@edit_modal_id}")
    assert_includes response.body, "Sarah Jones was saved."
    assert_includes response.body, 'action="refresh"'
    refute_includes response.body, "recording_studio_identity_visit"
    assert_equal "Studio photographer", @identity.reload.recordable.description
  end

  test "saving from the edit modal visits return_to when it is present" do
    patch recording_studio_identity.identity_path(@identity),
          params: {
            return_to: "/welcome",
            identity: { name: "Sarah Jones", description: "Photographer and creator", website_url: "https://example.com" }
          },
          headers: frame_headers(@edit_frame),
          as: :turbo_stream

    assert_response :success
    assert_includes response.body, 'action="flat_pack_modal_close"'
    assert_includes response.body, 'action="recording_studio_identity_visit"'
    assert_includes response.body, 'url="/welcome"'
    refute_includes response.body, 'action="refresh"'
  end

  test "trashing from the edit modal closes it and visits the identity list" do
    delete recording_studio_identity.identity_path(@agency_identity),
           headers: frame_headers("host-edit-screen"),
           as: :turbo_stream

    assert_response :success
    assert_includes response.body, 'action="flat_pack_modal_close"'
    assert_includes response.body, 'target="host-edit"'
    assert_includes response.body, 'action="recording_studio_identity_visit"'
    assert_includes response.body, recording_studio_identity.recording_identities_path(@agency)
    assert @agency_identity.reload.trashed_at
  end

  test "a trashed identity stays on the show modal" do
    @agency_identity.recording_studio_trashable_trash!(actor: @user)

    get recording_studio_identity.identity_path(@agency_identity), headers: frame_headers("host-show-screen")

    assert_response :success
    assert_modal_screen "host-show-screen", title: "Northwind"
    assert_includes response.body, "Northwind is in the trash"

    get recording_studio_identity.edit_identity_path(@agency_identity), headers: frame_headers("host-show-screen")

    assert_response :success
    assert_modal_screen "host-show-screen", title: "Northwind"
    assert_includes response.body, "Restore Northwind before changing it"
  end

  test "an unauthorized edit stays on the show modal" do
    viewer = User.create!(
      email: "identity-modal-viewer-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    grant_view!(viewer, @studio)
    sign_in viewer

    get recording_studio_identity.identity_path(@identity), headers: frame_headers(@show_frame)

    assert_response :success
    assert_modal_screen @show_frame, title: "Sarah Jones"
    assert_select "a", text: "Edit press profile", count: 0

    get recording_studio_identity.edit_identity_path(@identity), headers: frame_headers(@show_frame)

    assert_response :success
    assert_modal_screen @show_frame, title: "Sarah Jones"
    assert_includes response.body, "You can&#39;t edit Sarah Jones."
  end

  test "a missing identity stays inside the modal screen" do
    get recording_studio_identity.identity_path("missing-identity"), headers: frame_headers(@show_frame)

    assert_response :not_found
    assert_modal_screen @show_frame, title: "Not found"
    assert_select "[data-recording-studio-default-layout]", count: 0
  end

  test "full page show and edit stay the default" do
    get recording_studio_identity.identity_path(@identity)

    assert_response :success
    assert_select "[data-recording-studio-default-layout=true]"
    assert_select "nav.flat-pack-page-nav"
    assert_select "turbo-frame##{@show_frame}", count: 0
    assert_select "header.fp-top-nav .fp-top-nav__right a[href=?]",
                  recording_studio_identity.edit_identity_path(@identity),
                  text: "Edit press profile"

    get recording_studio_identity.edit_identity_path(@identity)

    assert_response :success
    assert_select "h1", text: "Edit press profile"
    assert_select "a[href=?]", recording_studio_identity.identity_path(@identity), text: "Cancel"
    assert_select "button[data-fp-nav]", count: 0

    patch recording_studio_identity.identity_path(@identity),
          params: { identity: { name: "Sarah Jones", description: "Photographer and creator", website_url: "https://example.com" } }

    assert_redirected_to recording_studio_identity.identity_path(@identity)
  end

  test "edit_in_modal opens edit from the full page show screen" do
    previous = RecordingStudioIdentity.configuration.edit_in_modal
    RecordingStudioIdentity.configuration.edit_in_modal = true

    get recording_studio_identity.identity_path(@identity)

    assert_response :success
    assert_select "[data-recording-studio-default-layout=true]"
    assert_select "header.fp-top-nav .fp-top-nav__right a[data-modal-id=?]", @edit_modal_id, text: "Edit press profile"
    assert_select "##{@edit_modal_id}[data-controller='flat-pack--modal flat-pack--navigable']"
  ensure
    RecordingStudioIdentity.configuration.edit_in_modal = previous
  end

  test "a frame that is not a modal screen stays a full page" do
    get recording_studio_identity.identity_path(@identity), headers: { "Turbo-Frame" => "identity-card" }

    assert_response :success
    assert_select "[data-recording-studio-default-layout=true]"
    assert_select "nav.flat-pack-page-nav"
  end

  private

  def frame_headers(frame)
    { "Turbo-Frame" => frame }
  end

  def assert_modal_screen(frame, title:)
    assert_select "turbo-frame##{frame}" do
      assert_select "[data-fp-screen][data-title=?]", title
    end
  end

  def grant_view!(user, recording)
    return if RecordingStudioAccessible.authorized?(actor: user, recording: recording, role: :view)

    granted = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: user,
      role: :view,
      manager_actor: @user
    )
    raise granted.error if granted.failure?
  end

  def load_seeds
    previous = $stdout
    $stdout = StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
  ensure
    $stdout = previous
  end
end
