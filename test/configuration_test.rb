# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Minitest::Test
  def setup
    @configuration = RecordingStudioIdentity::Configuration.new
  end

  def test_defaults_include_generic_categories
    keys = @configuration.categories.map(&:key)

    assert_equal %w[person company brand organisation], keys
    assert_equal "Name", @configuration.category("person").field_label(:name)
    assert_equal "About", @configuration.category("person").field_label(:description)
    assert_equal "Website", @configuration.category("company").field_label(:website_url)
    assert_equal "Image", @configuration.category("brand").field_label(:image)
    assert_equal "Person", @configuration.category("person").label
    assert_equal "Creators, influencers and individuals", @configuration.category("person").description
    assert_equal "What would you like to represent?", @configuration.creation.title
    assert_equal "Choose the type of identity you'd like to create.", @configuration.creation.description
    assert_equal "Continue", @configuration.creation.continue_label
    assert_equal "Identity", @configuration.label
    assert_equal "Identities", @configuration.plural_label
    assert_instance_of RecordingStudio::Hooks, @configuration.hooks
  end

  def test_types_reject_duplicate_normalized_keys
    error = assert_raises(RecordingStudioIdentity::ConfigurationError) do
      @configuration.types = { person: { label: "Person" }, Person: { label: "Also a person" } }
    end

    assert_includes error.message, "Duplicate identity category"
  end

  def test_host_field_labels_replace_the_shared_defaults
    locale = File.expand_path("../config/locales/en.yml", __dir__)
    unless I18n.load_path.include?(locale)
      I18n.load_path << locale
      I18n.reload!
    end

    @configuration.types = { person: { fields: { name: "Full name", description: "Biography" } } }
    category = @configuration.category("person")

    assert_equal "Full name", category.field_label(:name)
    assert_equal "Biography", category.field_label(:description)
    assert_equal "Website", category.field_label(:website_url)
  end

  def test_types_reject_unknown_field_labels
    error = assert_raises(RecordingStudioIdentity::ConfigurationError) do
      @configuration.types = { person: { fields: { motto: "Motto" } } }
    end

    assert_includes error.message, "motto"
  end

  def test_label_and_plural_label_replace_the_identity_words
    locale = File.expand_path("../config/locales/en.yml", __dir__)
    unless I18n.load_path.include?(locale)
      I18n.load_path << locale
      I18n.reload!
    end

    @configuration.label = "Press profile"
    @configuration.plural_label = "Press profiles"
    words = @configuration.terminology

    assert_equal "Press profile", words.label
    assert_equal "Press profiles", words.plural_label
    assert_equal "press profile", words.term
    assert_equal "press profiles", words.plural
    assert_equal "Choose the type of press profile you'd like to create.", @configuration.creation.description
    assert_equal "Press profile", @configuration.to_h.fetch(:label)
    assert_equal "Press profiles", @configuration.to_h.fetch(:plural_label)
    assert_nil @configuration.to_h.fetch(:layout)
  end

  def test_blank_labels_fall_back_to_identity
    @configuration.label = "  "
    @configuration.plural_label = ""

    assert_equal "Identity", @configuration.label
    assert_equal "Identities", @configuration.plural_label
  end

  def test_merge_sets_labels
    @configuration.merge!(label: "Profile", plural_label: "Profiles")

    assert_equal "Profile", @configuration.label
    assert_equal "Profiles", @configuration.plural_label
  end

  def test_blank_creation_description_is_omitted
    @configuration.creation = { title: "Represent", description: "  ", continue_label: "Next" }
    creation = @configuration.creation

    assert_equal "Represent", creation.title
    assert_nil creation.description
    assert_equal "Next", creation.continue_label
  end

  def test_merge_updates_known_attributes_and_ignores_unknown_keys
    @configuration.merge!(types: { studio: { label: "Studio" } }, unknown_key: "ignored")

    refute_respond_to @configuration, :unknown_key
    assert_equal ["studio"], @configuration.categories.map(&:key)
  end

  def test_merge_with_non_enumerable_is_noop
    original = @configuration.categories.map(&:key)

    @configuration.merge!(nil)

    assert_equal original, @configuration.categories.map(&:key)
  end

  def test_current_identity_tag_defaults_to_workspace_and_rejects_blank
    assert_equal "Workspace", @configuration.current_identity_tag
    assert_equal "Workspace", @configuration.to_h.fetch(:current_identity_tag)

    @configuration.current_identity_tag = " Workspace "
    assert_equal "Workspace", @configuration.current_identity_tag

    @configuration.merge!(current_identity_tag: "Press")
    assert_equal "Press", @configuration.current_identity_tag

    error = assert_raises(ArgumentError) { @configuration.current_identity_tag = "  " }
    assert_includes error.message, "current_identity_tag"
    assert_equal "Press", @configuration.current_identity_tag
  end

  def test_to_h_reports_registered_hook_counts
    @configuration.hooks.before_initialize { nil }
    @configuration.hooks.before_initialize { nil }

    result = @configuration.to_h

    assert_equal 2, result.fetch(:hooks_registered).fetch(:before_initialize)
    assert_equal %w[person company brand organisation], result.fetch(:types)
  end

  def test_type_label_follows_terminology
    type_name = RecordingStudioIdentity::IDENTITY_TYPE

    assert_equal "Identity", RecordingStudio.recordable_type_label(type_name)

    configuration = RecordingStudioIdentity.configuration
    previous = configuration.instance_variable_get(:@label)
    configuration.label = "Press profile"

    assert_equal "Press profile", RecordingStudio.recordable_type_label(type_name)
  ensure
    configuration.label = previous if configuration
  end

  def test_configure_without_block_is_safe
    RecordingStudioIdentity.configure

    assert_kind_of RecordingStudioIdentity::Configuration, RecordingStudioIdentity.configuration
  end

  def test_layout_accepts_nil_strings_false_and_keyword_callables
    assert_nil @configuration.layout

    @configuration.layout = "admin"
    assert_equal "admin", @configuration.layout

    @configuration.layout = false
    assert_equal false, @configuration.layout

    @configuration.layout = nil
    assert_nil @configuration.layout

    callable = ->(controller:) { controller.class.name }
    @configuration.layout = callable
    assert_equal callable, @configuration.layout
    assert_equal callable, @configuration.to_h.fetch(:layout)
  end

  def test_layout_rejects_values_recording_studio_will_not_resolve
    [:application, 1, "", "  ", ->(controller) { controller }].each do |value|
      error = assert_raises(ArgumentError) { @configuration.layout = value }
      assert_match(/layout/, error.message)
      assert_nil @configuration.layout
    end
  end

  def test_merge_sets_layout
    @configuration.merge!(layout: "focused")

    assert_equal "focused", @configuration.layout
  end

  def test_allow_return_to_accepts_a_callable_and_clears
    checker = ->(path) { path == "/welcome" }
    @configuration.allow_return_to = checker

    assert_equal checker, @configuration.allow_return_to
    assert_equal checker, @configuration.to_h.fetch(:allow_return_to)

    @configuration.allow_return_to = nil

    assert_nil @configuration.allow_return_to
  end

  def test_allow_return_to_rejects_a_non_callable_and_keeps_the_previous_checker
    checker = ->(_path) { true }
    @configuration.allow_return_to = checker

    error = assert_raises(ArgumentError) { @configuration.allow_return_to = "/welcome" }

    assert_includes error.message, "allow_return_to"
    assert_equal checker, @configuration.allow_return_to
  end

  def test_edit_in_modal_defaults_to_false
    assert_equal false, @configuration.edit_in_modal
    assert_equal false, @configuration.to_h.fetch(:edit_in_modal)
  end

  def test_edit_in_modal_accepts_true_and_rejects_other_values
    @configuration.edit_in_modal = true

    assert_equal true, @configuration.edit_in_modal

    error = assert_raises(ArgumentError) { @configuration.edit_in_modal = "true" }

    assert_includes error.message, "edit_in_modal"
    assert_equal true, @configuration.edit_in_modal
  end

  def test_allow_identity_deletion_defaults_to_true
    assert_equal true, @configuration.allow_identity_deletion
    assert_equal true, @configuration.to_h.fetch(:allow_identity_deletion)
  end

  def test_allow_identity_deletion_accepts_false_and_rejects_other_values
    @configuration.allow_identity_deletion = false

    assert_equal false, @configuration.allow_identity_deletion

    error = assert_raises(ArgumentError) { @configuration.allow_identity_deletion = "false" }

    assert_includes error.message, "allow_identity_deletion"
    assert_equal false, @configuration.allow_identity_deletion
  end

  def test_merge_sets_allow_identity_deletion
    @configuration.merge!(allow_identity_deletion: false)

    assert_equal false, @configuration.allow_identity_deletion
  end

  def test_merge_sets_allow_return_to
    checker = ->(path) { path.start_with?("/onboarding") }
    @configuration.merge!(allow_return_to: checker)

    assert_equal checker, @configuration.allow_return_to
  end

  def test_image_view_policy_defaults_to_unset
    assert_nil @configuration.image_view_policy
    assert_nil @configuration.to_h.fetch(:image_view_policy)
  end

  def test_image_view_policy_accepts_a_class_or_callable_and_clears
    policy = Class.new do
      def self.call(action:, actor:, recording:, role:)
        [action, actor, recording, role]
      end
    end
    checker = ->(action:, actor:, recording:, role:) { [action, actor, recording, role] }

    @configuration.image_view_policy = policy
    assert_equal policy, @configuration.image_view_policy

    @configuration.image_view_policy = checker
    assert_equal checker, @configuration.image_view_policy
    assert_equal checker, @configuration.to_h.fetch(:image_view_policy)

    @configuration.image_view_policy = nil
    assert_nil @configuration.image_view_policy
  end

  def test_image_view_policy_rejects_a_non_callable_and_keeps_the_previous_policy
    checker = ->(action:, actor:, recording:, role:) { [action, actor, recording, role] }
    @configuration.image_view_policy = checker

    error = assert_raises(ArgumentError) { @configuration.image_view_policy = "PublicIdentityImage" }

    assert_includes error.message, "image_view_policy"
    assert_equal checker, @configuration.image_view_policy
  end

  def test_merge_sets_image_view_policy
    checker = ->(action:, actor:, recording:, role:) { [action, actor, recording, role] }
    @configuration.merge!(image_view_policy: checker)

    assert_equal checker, @configuration.image_view_policy
  end

  def test_image_view_policy_is_forwarded_only_while_configured
    configuration = RecordingStudioIdentity.configuration
    previous = configuration.image_view_policy
    configuration.image_view_policy = nil
    refute RecordingStudioIdentity::ImageViewPolicy.respond_to?(:call)
    assert RecordingStudioIdentity::ImageViewPolicy.respond_to?(:name)
    error = assert_raises(NoMethodError) do
      RecordingStudioIdentity::ImageViewPolicy.call(action: :view, actor: nil, recording: nil, role: :view)
    end
    assert_includes error.message, "image_view_policy"

    seen = nil
    configuration.image_view_policy = lambda { |action:, actor:, recording:, role:|
      seen = [action, actor, recording, role]
      true
    }

    assert RecordingStudioIdentity::ImageViewPolicy.respond_to?(:call)
    assert RecordingStudioIdentity::ImageViewPolicy.call(
      action: :view, actor: nil, recording: :identity, role: :view
    )
    assert_equal [:view, nil, :identity, :view], seen
  ensure
    configuration.image_view_policy = previous
  end

  def test_removed_category_icon_alias_uses_a_flatpack_name
    category = RecordingStudioIdentity::Categories.parse(person: { icon: "user-round" }).first

    assert_equal "user", category.icon_name
  end
end
