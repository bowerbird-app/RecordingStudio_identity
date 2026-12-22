# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"
require "stringio"
require "base64"

class IdentitiesFlowTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    load_seeds
    @user = User.find_by!(email: "admin@admin.com")
    sign_in @user
    @studio = RecordingStudio::Recording.find_by!(recordable: Workspace.find_by!(name: "Studio Workspace"))
    @agency = RecordingStudio::Recording.find_by!(recordable: Agency.find_by!(name: "Harbour Agency"))
    @project = RecordingStudio::Recording.find_by!(recordable: Project.find_by!(name: "Harbour fit-out"))
  end

  test "home links the four identity examples" do
    get root_path

    assert_response :success
    assert_includes response.body, "One press profile"
    assert_includes response.body, "Many press profiles"
    assert_includes response.body, "Nested parent"
    assert_includes response.body, "Creation text"
    assert_includes response.body, "Show modal"
    assert_includes response.body, "Edit modal"
  end

  test "many index omits a trashed identity and renders no restore control" do
    identity = RecordingStudioIdentity.identities(@agency).find { |item| item.recordable.name == "Northwind" }

    identity.recording_studio_trashable_trash!(actor: @user)
    assert identity.reload.trashed_at

    get recording_studio_identity.recording_identities_path(@agency)

    assert_response :success
    refute_includes response.body, "Northwind"
    refute_includes response.body, "In trash"
    refute_includes response.body, "(in the trash)"
    assert_select "button", text: "Restore", count: 0
    assert_select "form[action=?]", recording_studio_identity.restore_identity_path(identity), count: 0
    assert_includes response.body, "Dove"
    assert_page_nav_add_action(response.body)
  end

  test "many index lists identities and one index shows the occupant" do
    get recording_studio_identity.recording_identities_path(@agency)

    assert_response :success
    assert_includes response.body, "Northwind"
    assert_includes response.body, "Dove"
    assert_includes response.body, "Press profiles"
    assert_page_nav_add_action(response.body)
    refute_includes response.body, "+ Identity"

    get recording_studio_identity.recording_identities_path(@studio)

    assert_response :success
    assert_includes response.body, "Sarah Jones"
    assert_includes response.body, "Press profiles"
    refute_includes response.body, "+ Press profile"
  end

  test "category selection uses configured copy and shared field labels" do
    get recording_studio_identity.new_recording_identity_path(@agency)

    assert_response :success
    assert_includes response.body, "Who is this press profile for?"
    refute_includes response.body, "Choose the type of press profile you'd like to create."
    refute_includes response.body, "Choose the type of press profile you&#39;d like to create."
    assert_includes response.body, "Continue"
    assert_continue_spans_the_form(response.body)
    assert_select "h1", count: 1, text: "Who is this press profile for?"
    assert_includes response.body, "Company"
    refute_includes response.body, "Company name"
    assert_category_kind_radios(response.body)

    get recording_studio_identity.new_recording_identity_path(@agency, kind: "company")

    assert_response :success
    assert_includes response.body, "Add press profile"
    assert_select "h1", count: 1, text: "Add press profile"
    assert_includes response.body, "Name"
    assert_includes response.body, "Website"
    assert_includes response.body, "About"
    refute_includes response.body, "Company name"
    refute_includes response.body, "About the company"
    refute_includes response.body, "Company logo"
    assert_select "input[type=file][name='identity[image]']"
    assert_select "input[name='image[signed_blob_id]']", count: 0
    assert_includes response.body, "flat-pack--image-input"
    refute_includes response.body, "recording-studio-attachable--attachment-revision-upload"
    refute_includes response.body, "attachment-revision-upload#fileSelected"
    refute_includes response.body, "Upload image"
    assert_identity_form_order(response.body, removable: false)
    assert_select "[data-controller~='flat-pack--trash-button']", count: 0
  end

  test "creating from the details form shows the identity and omits empty fields" do
    get recording_studio_identity.new_recording_identity_path(@agency, kind: "brand")
    assert_response :success
    assert_select "input[type=hidden][name='identity[kind]'][value=brand]"
    assert_select "select[name='identity[kind]']", count: 0

    assert_difference -> { RecordingStudioIdentity.identities(@agency).size }, 1 do
      post recording_studio_identity.recording_identities_path(@agency), params: {
        idempotency_key: css_select("input[name='idempotency_key']").first["value"],
        identity: { kind: "brand", name: "Harbour Mark", description: "", website_url: "" }
      }
    end
    assert_redirected_to %r{/identities/}

    follow_redirect!
    assert_includes response.body, "Harbour Mark"
    assert_includes response.body, "Brand"
    refute_includes response.body, "https://example.com"
  end

  test "edit uses category labels and offers the configured kinds" do
    identity = RecordingStudioIdentity.identities(@studio).sole

    get recording_studio_identity.edit_identity_path(identity)

    assert_response :success
    assert_includes response.body, "Edit press profile"
    assert_select "h1", count: 1, text: "Edit press profile"
    assert_includes response.body, "Name"
    assert_includes response.body, "About"
    refute_includes response.body, "Full name"
    refute_includes response.body, "Biography"
    assert_includes response.body, "Remove image"
    assert_includes response.body, "flat-pack--image-input"
    refute_includes response.body, "recording-studio-attachable--attachment-revision-upload"
    assert_select "input[name='image[signed_blob_id]']", count: 0
    refute_includes response.body, "Change image"
    assert_select "select[name='identity[kind]']"
    assert_select "select[name='identity[kind]'] option[value=person][selected=selected]"
    assert_equal %w[person company brand organisation], css_select("select[name='identity[kind]'] option").map { |option| option["value"] }
    assert_identity_form_order(response.body, removable: true)
    assert_includes response.body, 'data-theme="rounded"'
    assert_select "[data-controller~='flat-pack--trash-button']", count: 0

    agency_identity = RecordingStudioIdentity.identities(@agency).find { |item| item.recordable.name == "Northwind" }
    get recording_studio_identity.edit_identity_path(agency_identity)
    assert_response :success
    assert_edit_trash_button(response.body, agency_identity)
    assert_identity_form_order(response.body, removable: false)

    patch recording_studio_identity.identity_path(identity), params: {
      identity: { name: "Sarah Jones", description: "Photographer and creator", website_url: "https://example.com" }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_equal identity.recordable_id, identity.reload.recordable_id
  end

  test "changing kind writes one revision and keeps the recording id" do
    identity = RecordingStudioIdentity.identity(@studio)
    recording_id = identity.id
    recordable_id = identity.recordable_id
    events = RecordingStudio::Event.where(recording_id: identity.id).count

    patch recording_studio_identity.identity_path(identity), params: {
      identity: { kind: "brand", name: "Sarah Jones", description: "Photographer and creator", website_url: "https://example.com" }
    }

    assert_redirected_to recording_studio_identity.identity_path(identity)
    identity.reload
    assert_equal recording_id, identity.id
    assert_equal "brand", identity.recordable.kind
    assert_not_equal recordable_id, identity.recordable_id
    assert_equal events + 1, RecordingStudio::Event.where(recording_id: identity.id).count
  end

  test "edit with no categories keeps today's form" do
    identity = RecordingStudioIdentity.identity(@studio)

    with_categories({}) do
      get recording_studio_identity.edit_identity_path(identity)

      assert_response :success
      assert_select "select[name='identity[kind]']", count: 0
      refute_includes response.body, "identity[kind]"
      assert_includes response.body, "Name"

      patch recording_studio_identity.identity_path(identity), params: {
        identity: { name: "Sarah Jones", description: "Still the press profile", website_url: "https://example.com" }
      }
    end

    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_equal "person", identity.reload.recordable.kind
    assert_equal "Still the press profile", identity.recordable.description
  end

  test "edit hides the kind select when the only category is already selected" do
    identity = RecordingStudioIdentity.identity(@studio)

    with_categories(person: { label: "Person", fields: { name: "Full name" } }) do
      get recording_studio_identity.edit_identity_path(identity)

      assert_response :success
      assert_includes response.body, "Full name"
      assert_select "select[name='identity[kind]']", count: 0
      refute_includes response.body, "identity[kind]"
    end
  end

  test "edit keeps a retired kind and can save it" do
    identity = RecordingStudioIdentity.identity(@studio)

    with_categories(brand: { label: "Brand", fields: { name: "Brand name" } }) do
      get recording_studio_identity.edit_identity_path(identity)

      assert_response :success
      assert_select "select[name='identity[kind]'] option[value=person][selected=selected]"
      assert_select "select[name='identity[kind]'] option[value=brand]"

      patch recording_studio_identity.identity_path(identity), params: {
        identity: { kind: "person", name: "Sarah Jones", description: "Still here", website_url: "https://example.com" }
      }
    end

    assert_redirected_to recording_studio_identity.identity_path(identity)
    identity.reload
    assert_equal "person", identity.recordable.kind
    assert_equal "Still here", identity.recordable.description
  end

  test "a failed save labels the form from the submitted kind" do
    identity = RecordingStudioIdentity.identity(@studio)

    with_categories(
      person: { label: "Person", fields: { name: "Full name" } },
      brand: { label: "Brand", fields: { name: "Brand name" } }
    ) do
      patch recording_studio_identity.identity_path(identity), params: {
        identity: { kind: "brand", name: "Sarah Jones", description: "Photographer", website_url: "javascript:alert(1)" }
      }

      assert_response :unprocessable_content
      assert_select "label", text: "Brand name"
      assert_select "label", text: "Full name", count: 0
      assert_select "select[name='identity[kind]'] option[value=brand][selected=selected]"
    end

    assert_equal "person", identity.reload.recordable.kind
  end

  test "an unconfigured kind is rejected on edit" do
    identity = RecordingStudioIdentity.identity(@studio)

    patch recording_studio_identity.identity_path(identity), params: {
      identity: { kind: "mascot", name: "Sarah Jones", description: "Photographer", website_url: "https://example.com" }
    }

    assert_response :unprocessable_content
    assert_includes response.body, "not a configured identity category"
    assert_select "select[name='identity[kind]'] option[value=mascot][selected=selected]"
    assert_equal "person", identity.reload.recordable.kind
  end

  test "saving a cleared image removes it and an empty file does not replace it" do
    identity = RecordingStudioIdentity.identity(@studio)
    image = RecordingStudioIdentity.image(identity)
    original_blob_id = image.recordable.file.blob.id
    stale = png_blob

    patch recording_studio_identity.identity_path(identity), params: {
      identity: { name: "Sarah Jones", description: "Photographer", website_url: "https://example.com" },
      image: { signed_blob_id: stale.signed_id, file: "", remove: "0" }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_equal original_blob_id, RecordingStudioIdentity.image(identity.reload).recordable.file.blob.id

    replacement = issued_blob(identity)
    patch recording_studio_identity.identity_path(identity), params: {
      identity: { name: "Sarah Jones", description: "Photographer", website_url: "https://example.com" },
      image: { signed_blob_id: issued_signed_id(replacement), remove: "1", file: fixture_file("portrait.png") }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_equal replacement.id, RecordingStudioIdentity.image(identity.reload).recordable.file.blob.id

    patch recording_studio_identity.identity_path(identity), params: {
      identity: { name: "Sarah Jones", description: "Photographer", website_url: "https://example.com" },
      image: { signed_blob_id: "", remove: "1" }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_nil RecordingStudioIdentity.image(identity.reload)
  end

  test "creating with an empty file ignores a leftover signed blob" do
    blob = png_blob
    assert_difference -> { RecordingStudioIdentity.identities(@agency).size }, 1 do
      post recording_studio_identity.recording_identities_path(@agency), params: {
        idempotency_key: SecureRandom.uuid,
        identity: { kind: "brand", name: "Empty Frame", description: "", website_url: "" },
        image: { signed_blob_id: blob.signed_id, file: "" }
      }
    end
    assert_redirected_to %r{/identities/}

    created = RecordingStudioIdentity.identities(@agency).find { |recording| recording.recordable.name == "Empty Frame" }
    assert_nil RecordingStudioIdentity.image(created)
  end

  test "saving the edit form stores the picture and the show page renders it" do
    identity = RecordingStudioIdentity.identities(@agency).find { |item| item.recordable.name == "Northwind" }
    assert_nil RecordingStudioIdentity.image(identity)

    get recording_studio_identity.identity_path(identity)
    assert_response :success
    assert_select "h1", count: 0
    assert_select "h2", text: "Northwind"
    assert_select "p", text: "Company"
    assert_select "[data-fp-page-layout-width=narrow]", count: 0
    assert_select "[class*='md:grid-cols-2']"
    assert_select "[data-fp-card-padding=md][class*='p-[var(--card-padding-md)]']"
    assert_select "[class*='pt-[var(--space-2)]']", count: 0
    assert_select "span", text: "No"
    assert_select "img[alt='Northwind image']", count: 0
    assert_select "img.fp-cover__image", count: 0

    get recording_studio_identity.edit_identity_path(identity)
    assert_response :success
    form = css_select("form").find { |node| node.at_css("input[name='identity[name]']") }
    assert_equal "multipart/form-data", form["enctype"]
    assert_select "input[type=file][name='identity[image]']"
    assert_select "input[name='image[signed_blob_id]']", count: 0

    patch recording_studio_identity.identity_path(identity), params: {
      image: { signed_blob_id: "" },
      identity: {
        name: "Northwind",
        kind: "company",
        description: "An independent agency",
        website_url: "https://example.com"
      }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_nil RecordingStudioIdentity.image(identity.reload)

    patch recording_studio_identity.identity_path(identity), params: {
      identity: {
        name: "Northwind",
        kind: "company",
        description: "An independent agency",
        website_url: "https://example.com",
        signed_blob_id: "not-a-real-blob"
      }
    }
    assert_response :unprocessable_content
    assert_nil RecordingStudioIdentity.image(identity.reload)
    assert_select "input[name='identity[name]'][value=Northwind]"

    patch recording_studio_identity.identity_path(identity), params: {
      identity: {
        name: "Northwind",
        kind: "company",
        description: "An independent agency",
        website_url: "https://example.com",
        image: fixture_file("portrait.png")
      }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    image = RecordingStudioIdentity.image(identity.reload)
    refute_nil image
    assert_equal "portrait.png", image.recordable.file.blob.filename.to_s
    assert_equal "image/png", image.recordable.file.blob.content_type

    follow_redirect!
    assert_response :success
    assert_select "h2", text: "Northwind"
    assert_select "p", text: "Company"
    assert_select "img[alt='Northwind image']"
    assert_select "img.fp-cover__image", count: 0
    assert_select "span", text: "No", count: 0

    patch recording_studio_identity.identity_path(identity), params: {
      identity: {
        name: "Northwind",
        kind: "company",
        description: "An independent agency",
        website_url: "https://example.com",
        background_image: fixture_file("portrait.png")
      }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    refute_nil RecordingStudioIdentity.background_image(identity.reload)

    follow_redirect!
    assert_response :success
    assert_select "img[alt='Northwind image']"
    assert_select "img.fp-cover__image"
  end

  test "avatar variants use vips when the host did not choose a processor" do
    assert_equal :vips, Rails.application.config.active_storage.variant_processor
    assert_equal :vips, ActiveStorage.variant_processor
  end

  test "an apostrophe in the name is escaped once in the heading and the tab title" do
    identity = RecordingStudioIdentity.identity(@studio)
    RecordingStudioIdentity.update(identity, actor: @user, name: "Marco's space")

    get recording_studio_identity.identity_path(identity)

    assert_response :success
    assert_select "h1", count: 0
    assert_identity_text "h2", "Marco's space"
    assert_identity_text "title", "Press profiles"
    refute_includes response.body, "&amp;#39;"

    get recording_studio_identity.edit_identity_path(identity)

    assert_response :success
    assert_select "input[name='identity[name]'][value=?]", "Marco's space"
    assert_identity_text "title", "Edit press profile"
    refute_includes css_select("input[name='identity[name]']").first["value"], "&#39;"
    refute_includes response.body, "&amp;#39;"

    get recording_studio_identity.recording_identities_path(@studio)

    assert_response :success
    assert_identity_text "h2", "Marco's space"
    assert_identity_text "title", "Press profiles"

    RecordingStudioIdentity.update(identity, actor: @user, name: "Marco's <i>space</i>")
    get recording_studio_identity.identity_path(identity)

    assert_response :success
    assert_select "h1", count: 0
    assert_identity_text "h2", "Marco's <i>space</i>"
    refute_includes response.body, "<i>space</i>"
  end

  test "allow_identity_deletion true shows the trash button and destroy trashes" do
    with_identity_deletion(true) do
      identity = RecordingStudioIdentity.identities(@agency).find { |item| item.recordable.name == "Northwind" }

      get recording_studio_identity.edit_identity_path(identity)
      assert_response :success
      assert_edit_trash_button(response.body, identity)

      delete recording_studio_identity.identity_path(identity)
      assert_redirected_to recording_studio_identity.recording_identities_path(@agency)
      assert identity.reload.trashed_at
    end
  end

  test "allow_identity_deletion false hides the trash button and refuses destroy" do
    with_identity_deletion(false) do
      identity = RecordingStudioIdentity.identities(@agency).find { |item| item.recordable.name == "Northwind" }

      get recording_studio_identity.edit_identity_path(identity)
      assert_response :success
      assert_select "[data-controller~='flat-pack--trash-button']", count: 0

      delete recording_studio_identity.identity_path(identity)
      assert_response :forbidden
      assert_nil identity.reload.trashed_at
      assert RecordingStudio::Recording.exists?(identity.id)
    end
  end

  test "trash and restore keep the one slot" do
    with_trashable_identities(Workspace, true) do
      trash_and_restore_the_one_slot
    end
  end

  def trash_and_restore_the_one_slot
    identity = RecordingStudioIdentity.identity(@studio)

    delete recording_studio_identity.identity_path(identity)
    assert_redirected_to recording_studio_identity.recording_identities_path(@studio)
    assert identity.reload.trashed_at

    get recording_studio_identity.recording_identities_path(@studio)
    assert_response :success
    assert_includes response.body, "Restore press profile"
    refute_includes response.body, "+ Press profile"

    get recording_studio_identity.edit_identity_path(identity)
    assert_redirected_to recording_studio_identity.identity_path(identity)

    post recording_studio_identity.restore_identity_path(identity)
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_nil identity.reload.trashed_at
  end

  test "workspace hides trash and refuses a delete" do
    identity = RecordingStudioIdentity.identity(@studio)

    get recording_studio_identity.identity_path(identity)
    assert_response :success
    assert_select "[data-controller~='flat-pack--trash-button']", count: 0

    get recording_studio_identity.edit_identity_path(identity)
    assert_response :success
    assert_select "[data-controller~='flat-pack--trash-button']", count: 0

    delete recording_studio_identity.identity_path(identity)
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_nil identity.reload.trashed_at

    follow_redirect!
    assert_includes response.body, "Sarah Jones"
    assert_includes response.body, "moved to the trash"
    assert_select "[data-controller~='flat-pack--trash-button']", count: 0

    patch recording_studio_identity.identity_path(identity), params: {
      identity: { name: "Sarah Jones", description: "Still the press profile", website_url: "https://example.com" }
    }
    assert_redirected_to recording_studio_identity.identity_path(identity)
    assert_equal "Still the press profile", identity.reload.recordable.description
    assert_nil identity.trashed_at
  end

  test "a nested parent lists its identity" do
    get recording_studio_identity.recording_identities_path(@project)

    assert_response :success
    assert_includes response.body, "Harbour Trust"
    assert_page_nav_add_action(response.body)
  end

  test "zero categories render a configuration error and one category skips the chooser" do
    with_categories({}) do
      get recording_studio_identity.new_recording_identity_path(@agency)
      assert_response :success
      assert_includes response.body, "No press profile categories are configured"
    end

    with_categories(person: { label: "Person", fields: { name: "Full name" } }) do
      get recording_studio_identity.new_recording_identity_path(@agency)
      assert_response :success
      assert_includes response.body, "Full name"
      refute_includes response.body, "Who is this press profile for?"
    end
  end

  test "unknown kind and a folder parent do not create a recording" do
    recordings = RecordingStudio::Recording.count

    get recording_studio_identity.new_recording_identity_path(@agency, kind: "mascot")
    assert_response :success
    assert_includes response.body, "Choose one of the configured categories."
    assert_category_kind_radios(response.body)

    folder = RecordingStudio::Recording.find_by!(recordable: Folder.find_by!(name: "Product Docs"))
    get recording_studio_identity.recording_identities_path(folder)
    assert_response :not_found

    assert_equal recordings, RecordingStudio::Recording.count
  end

  test "display helpers render initials, the name, and an optional website" do
    identity = RecordingStudioIdentity.identity(@studio)
    html = ApplicationController.renderer.render(
      inline: <<~ERB,
        <%= recording_studio_identity_image(@identity, size: :lg, shape: :circle) %>
        <%= recording_studio_identity_card(@identity) %>
        <%= recording_studio_identity_display_name(@identity) %>
      ERB
      assigns: { identity: identity }
    )

    assert_includes html, "Sarah Jones"
    assert_includes html, "https://example.com"
    assert_includes html, "data-recording-studio-identity-card"
    assert_includes html, "fp-card"
  end

  private

  test "create and edit failures stay on the form" do
    get recording_studio_identity.new_recording_identity_path(@studio)
    assert_redirected_to recording_studio_identity.recording_identities_path(@studio)

    post recording_studio_identity.recording_identities_path(@studio), params: {
      identity: { kind: "brand", name: "Second" }
    }
    assert_redirected_to recording_studio_identity.recording_identities_path(@studio)

    post recording_studio_identity.recording_identities_path(@agency), params: {
      identity: { kind: "brand", name: "" }
    }
    assert_response :unprocessable_content

    identity = RecordingStudioIdentity.identity(@studio)
    patch recording_studio_identity.identity_path(identity), params: {
      identity: { name: "Sarah Jones", website_url: "javascript:alert(1)" }
    }
    assert_response :unprocessable_content
    assert_includes response.body, "Website must be an HTTP or HTTPS URL"

    patch recording_studio_identity.image_identity_path(identity), params: { image: { signed_blob_id: "" } }
    assert_redirected_to recording_studio_identity.edit_identity_path(identity)

    delete recording_studio_identity.image_identity_path(identity)
    assert_redirected_to recording_studio_identity.edit_identity_path(identity)
  end

  test "a one slot parent with two identities explains the conflict" do
    extra = RecordingStudioIdentity::Identity.create!(name: "Extra", kind: "person", created_at: Time.current)
    occupant = RecordingStudioIdentity.identity(@studio)
    RecordingStudio::Recording.new(
      root_recording: @studio,
      parent_recording: @studio,
      recordable: extra
    ).save!(validate: false)

    get recording_studio_identity.recording_identities_path(@studio)

    assert_response :success
    assert_includes response.body, occupant.recordable.name
    assert_includes response.body, "Extra"
    assert_includes response.body, [
      "This workspace holds one press profile.",
      "Adding a press profile stays off until the extra press profiles are moved or purged."
    ].join(" ")
  end

  test "display helpers name a recording from its title or id" do
    helpers = Object.new.extend(RecordingStudioIdentity::IdentitiesHelper)
    page = RecordingStudio::Recording.find_by!(recordable: Page.find_by!(title: "Getting Started"))

    assert_equal "Getting Started", helpers.identity_recording_name(page)
    assert_equal "Name", helpers.identity_field_label(nil, :name)
    assert_equal page.id, helpers.identity_recording_name(RecordingStudio::Recording.new(id: page.id))
  end

  def with_identity_deletion(allowed)
    configuration = RecordingStudioIdentity.configuration
    previous = configuration.allow_identity_deletion
    configuration.allow_identity_deletion = allowed
    yield
  ensure
    configuration.allow_identity_deletion = previous
  end

  def with_trashable_identities(type, enabled)
    previous = RecordingStudio.capability_options(:identities, for: type).to_h.symbolize_keys
    RecordingStudio.set_capability_options(:identities, on: type, **previous, trashable: enabled)
    yield
  ensure
    RecordingStudio.set_capability_options(:identities, on: type, **previous) if previous
  end

  def assert_page_nav_add_action(body)
    document = Nokogiri::HTML(body)
    headings = document.css("h1")
    assert_equal 1, headings.size
    assert_equal "Press profiles", headings.first.text.squish

    action = document.css("a").find { |node| node.text.include?("+ Press profile") }
    refute_nil action
    assert_equal "default", action["data-fp-style"]
    assert_empty action.xpath("ancestor::h1")
    assert action.xpath("ancestor::header[contains(@class, 'fp-top-nav')]").any?
    assert_empty action.xpath("ancestor::nav[contains(@class, 'flat-pack-page-nav')]")

    page_nav = document.at_css("nav.flat-pack-page-nav")
    refute_nil page_nav
    assert_nil page_nav.css("a").find { |node| node.text.include?("+ Press profile") }
    refute_nil page_nav.at_css("a[href='/']")
  end

  def assert_edit_trash_button(body, identity)
    document = Nokogiri::HTML(body)
    assert_nil document.at_css(".fp-top-nav__right [data-controller~='flat-pack--trash-button']")

    identity_form = document.css("form").find { |node| node.at_css("[name='identity[name]']") }
    refute_nil identity_form
    assert_nil identity_form.at_css("[data-controller~='flat-pack--trash-button']")

    control = document.at_css("[data-controller~='flat-pack--trash-button']")
    refute_nil control
    assert_equal "left", control["data-fp-expand"]
    assert_includes control.parent["class"].to_s, "justify-end"

    row = control.ancestors("div").find { |node| node["class"].to_s.include?("md:grid-cols-2") }
    refute_nil row
    save = row.css("button").find { |button| button.text.include?("Save") }
    refute_nil save
    cancel = row.css("a").find { |node| node.text.include?("Cancel") }
    refute_nil cancel

    trash_form = control.at_css("form")
    refute_nil trash_form
    assert_equal recording_studio_identity.identity_path(identity), trash_form["action"]
    method = trash_form.at_css("input[name='_method']")
    refute_nil method
    assert_equal "delete", method["value"]
    assert_nil document.at_css("#delete-identity")
  end

  def assert_category_kind_radios(body)
    document = Nokogiri::HTML(body)
    form = document.at_css("form[method='get']")
    refute_nil form
    legend = form.at_css("fieldset legend")
    refute_nil legend
    assert_equal "Who is this press profile for?", legend.text.squish
    assert_includes legend["class"].to_s, "sr-only"
    refute_includes legend["class"].to_s, "mb-2"

    radios = form.css("input[type='radio'][name='kind']")
    assert_equal %w[person company brand organisation], radios.map { |radio| radio["value"] }
    radios.each do |radio|
      assert_equal "required", radio["required"]
      assert_nil radio["checked"]
    end
    assert_includes body, "sm:grid-cols-2"
    assert_includes body, "justify-start"
    refute_includes body, "peer-checked"
  end

  def assert_identity_text(selector, text)
    nodes = css_select(selector)
    refute_empty nodes
    nodes.each do |node|
      assert_equal text, node.text
      refute_includes node.text, "&#39;"
      refute_includes node.text, "&amp;#39;"
    end
  end

  def assert_continue_spans_the_form(body)
    document = Nokogiri::HTML(body)
    form = document.at_css("form")
    refute_nil form
    button = form.at_css("button[type='submit']")
    refute_nil button
    assert_includes button["class"], "mt-6"
    assert_includes button["class"], "w-full"
    assert_equal "Continue", button.text.squish
  end

  def assert_identity_form_order(body, removable:)
    document = Nokogiri::HTML(body)
    form = document.css("form").find { |node| node.at_css("[name='identity[name]']") }
    refute_nil form
    assert_equal "multipart/form-data", form["enctype"]
    refute_includes form["data-controller"].to_s, "recording-studio-attachable--attachment-revision-upload"
    field = form.at_css("[data-testid='identity-image-field']")
    refute_nil field
    assert_nil field.at_css("form")
    refute_nil field.at_css("[data-controller*='flat-pack--image-input']")
    file_input = field.at_css("input[type='file'][name='identity[image]']")
    refute_nil file_input
    assert_includes file_input["data-action"].to_s, "flat-pack--image-input#choose"
    assert_nil field.at_css("input[name='image[signed_blob_id]']")

    layout = form.at_css("[data-identity-form-layout='columns']")
    refute_nil layout
    assert_includes layout["class"], "grid-cols-1"
    assert_includes layout["class"], "gap-6"
    assert_includes layout["class"], "md:grid-cols-2"
    column = layout.at_css("[data-identity-form-column='1']")
    refute_nil column
    assert_equal [column], layout.element_children.to_a
    assert column.at_css("[data-testid='identity-image-field']")
    assert column.at_css("[name='identity[name]']")
    assert column.at_css("[name='identity[website_url]']")
    assert column.at_css("[name='identity[description]']")
    assert_empty field.css("label").map { |node| node.text.squish }.compact_blank
    assert file_input["aria-label"].present?

    cancel = form.css("a").find { |node| node.text.include?("Cancel") }
    refute_nil cancel
    assert_equal "secondary", cancel["data-fp-style"]
    assert_nil form.at_css(".fp-button-group-menu")
    assert_includes form["data-controller"].to_s, "flat-pack--unsaved-changes"

    save = form.css("button").find { |button| button.text.include?("Save") }
    refute_nil save
    assert_equal "default", save["data-fp-style"]
    assert_equal "submit", save["type"]
    assert_equal "submit", save["data-flat-pack--unsaved-changes-target"]

    name = form.at_css("[name='identity[name]']")
    kind = form.at_css("select[name='identity[kind]']")
    assert_equal(-1, name <=> kind) if kind

    fields = [
      field,
      name,
      kind,
      form.at_css("[name='identity[website_url]']"),
      form.at_css("[name='identity[description]']"),
      save
    ].compact
    assert fields.all?
    assert_equal fields, fields.sort
    refute_includes body, "You can add an image now or after the identity is saved."
    assert_nil document.at_css("form#remove-identity-image")
    assert_nil document.at_css("#delete-identity")
    assert_nil column.css("button").find { |button| button.text.strip == "Delete" }

    clear = field.at_css("button[aria-label='Remove image']")
    refute_nil clear
    if removable
      remove = field.at_css("input[type='hidden'][name='identity[remove_image]']")
      refute_nil remove
      assert_equal "0", remove["value"]
      assert_nil clear["hidden"]
    else
      assert_nil field.at_css("input[name='identity[remove_image]']")
      assert clear["hidden"]
    end
  end

  def png_blob(filename = "portrait.png")
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(tiny_png), filename: filename, content_type: "image/png"
    )
  end

  def issued_blob(recording, filename = "portrait.png", slot: "image")
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(tiny_png),
      filename: filename,
      content_type: "image/png",
      metadata: RecordingStudioAttachable::DirectUpload.metadata_for(recording: recording, actor: @user, slot: slot)
    )
  end

  def issued_signed_id(blob)
    blob.signed_id(purpose: RecordingStudioAttachable::DirectUpload::PURPOSE)
  end

  def fixture_file(filename)
    path = Rails.root.join("tmp/#{filename}")
    File.binwrite(path, tiny_png)
    Rack::Test::UploadedFile.new(path.to_s, "image/png")
  end

  def tiny_png
    @tiny_png ||= Base64.decode64(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
    )
  end

  def load_seeds
    previous = $stdout
    $stdout = StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
  ensure
    $stdout = previous
  end

  def with_categories(definitions)
    configuration = RecordingStudioIdentity.configuration
    previous = configuration.categories
    configuration.types = definitions
    yield
  ensure
    configuration.instance_variable_set(:@categories, previous)
  end
end
