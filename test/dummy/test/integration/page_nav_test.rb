# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"
require "stringio"

class PageNavTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    load_seeds
    @user = User.find_by!(email: "admin@admin.com")
    sign_in @user
    @agency = RecordingStudio::Recording.find_by!(recordable: Agency.find_by!(name: "Harbour Agency"))
    @studio = RecordingStudio::Recording.find_by!(recordable: Workspace.find_by!(name: "Studio Workspace"))
  end

  test "home sign out is a Turbo DELETE link" do
    get root_path

    assert_response :success
    assert_select "a[href='/users/sign_out'][data-turbo-method=delete]", text: "Sign out"
    assert_select "button[url='/users/sign_out']", count: 0
  end

  test "index puts add in the layout right slot and back in the page nav" do
    get recording_studio_identity.recording_identities_path(@agency)

    assert_response :success
    assert_select "h1", count: 1, text: "Press profiles"
    assert_select "nav.flat-pack-page-nav a[data-fp-style=default]", text: "+ Press profile", count: 0
    assert_select "header.fp-top-nav .fp-top-nav__right a[data-fp-style=default]", text: "+ Press profile"
    assert_select "nav.flat-pack-page-nav a[href='/']"
  end

  test "choose has one heading and no subtitle" do
    get recording_studio_identity.new_recording_identity_path(@agency)

    assert_response :success
    assert_select "h1", count: 1, text: "Who is this press profile for?"
    assert_select "h1 + *", text: /Choose the type of press profile/, count: 0
  end

  test "register_page_nav renders a link the layout button group can show" do
    html = ApplicationController.renderer.render(inline: <<~ERB)
      <% register_page_nav "Edit press profile", "/identities/1/edit", role: :secondary %>
      <%= page_nav_button_group(styles: { secondary: { style: :ghost, size: :sm } }) %>
    ERB

    assert_includes html, "Edit press profile"
    assert_includes html, "/identities/1/edit"
  end

  test "show uses the page nav back link and the card heading" do
    identity = RecordingStudioIdentity.identity(@studio)

    get recording_studio_identity.identity_path(identity)

    assert_response :success
    assert_select "h1", count: 0
    assert_select "h2", count: 1, text: "Sarah Jones"
    assert_select "p", text: "Person"
    assert_select "[data-fp-page-layout-width=narrow]", count: 0
    assert_select "[data-fp-page-layout-width=default]"
    assert_select "[class*='md:grid-cols-2']"
    assert_select "[data-fp-card-padding=md][class*='p-[var(--card-padding-md)]'][class*='!basis-auto'][class*='!shrink-0'][class*='!overflow-visible']"
    assert_select "[class*='pt-[var(--space-2)]']", count: 0
    assert_select "[class*='gap-[var(--stack-gap-sm)]']"
    assert_select "img[alt='Sarah Jones image']"
    assert_select "img.fp-cover__image"
    assert_select "nav.flat-pack-page-nav a"
  end

  test "show puts edit in the top nav when update is allowed" do
    identity = RecordingStudioIdentity.identity(@studio)
    edit_path = recording_studio_identity.edit_identity_path(identity)

    get recording_studio_identity.identity_path(identity)

    assert_response :success
    assert_select "header.fp-top-nav .fp-top-nav__right a[href='#{edit_path}']", text: "Edit press profile"
    edit_links = css_select("a[href='#{edit_path}']")
    assert edit_links.any?
    assert edit_links.all? { |link| link.ancestors(".fp-top-nav__right").any? }
  end

  test "show omits edit when update is not allowed" do
    identity = RecordingStudioIdentity.identity(@studio)
    edit_path = recording_studio_identity.edit_identity_path(identity)
    viewer = User.create!(
      email: "page-nav-viewer-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    grant_view!(viewer, @studio)

    sign_in viewer
    get recording_studio_identity.identity_path(identity)

    assert_response :success
    assert_select "h1", count: 0
    assert_select "h2", text: "Sarah Jones"
    assert_select "a", text: "Edit press profile", count: 0
    assert_select "header.fp-top-nav .fp-top-nav__right a[href='#{edit_path}']", count: 0
  end

  private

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
