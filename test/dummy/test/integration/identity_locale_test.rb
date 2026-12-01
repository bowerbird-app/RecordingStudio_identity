# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"
require "stringio"

class IdentityLocaleTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    load_seeds
    sign_in User.find_by!(email: "admin@admin.com")
    @studio = RecordingStudio::Recording.find_by!(recordable: Workspace.find_by!(name: "Studio Workspace"))
    @agency = RecordingStudio::Recording.find_by!(recordable: Agency.find_by!(name: "Harbour Agency"))
    @previous_locales = I18n.available_locales.dup
    I18n.available_locales = @previous_locales | [:zz]
    I18n.backend.store_translations(:zz, zz_catalog)
  end

  teardown do
    I18n.available_locales = @previous_locales
    I18n.backend.reload!
  end

  test "a host locale overrides the chooser, a validation, a category, and a flash" do
    I18n.with_locale(:zz) do
      get recording_studio_identity.new_recording_identity_path(@studio)

      assert_redirected_to recording_studio_identity.recording_identities_path(@studio)
      assert_equal "ZZ cannot add", flash[:alert]

      with_default_categories do
        get recording_studio_identity.new_recording_identity_path(@agency, kind: "mascot")

        assert_response :success
        assert_includes response.body, "ZZ choose one"
        assert_includes response.body, "ZZ Person"
      end

      identity = RecordingStudioIdentity.identity(@studio)
      patch recording_studio_identity.identity_path(identity), params: {
        identity: { name: "Sarah Jones", website_url: "javascript:alert(1)" }
      }

      assert_response :unprocessable_content
      assert_includes response.body, "ZZ Website"
      assert_includes response.body, "ZZ must be a URL"
    end
  end

  private

  def zz_catalog
    {
      activerecord: {
        attributes: {
          "recording_studio_identity/identity": { website_url: "ZZ Website" }
        }
      },
      recording_studio: {
        identity: {
          creation: { choose_category: "ZZ choose one" },
          validations: { website_url: "ZZ must be a URL" },
          categories: { person: { label: "ZZ Person" } },
          flashes: { cant_add: "ZZ cannot add" }
        }
      }
    }
  end

  def with_default_categories
    configuration = RecordingStudioIdentity.configuration
    previous = configuration.categories
    configuration.types = {
      person: { icon: "user" },
      company: { icon: "building-office-2" }
    }
    yield
  ensure
    configuration.instance_variable_set(:@categories, previous)
  end

  def load_seeds
    previous = $stdout
    $stdout = StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
  ensure
    $stdout = previous
  end
end
