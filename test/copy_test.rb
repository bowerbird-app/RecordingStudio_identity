# frozen_string_literal: true

require "test_helper"

class CopyTest < Minitest::Test
  def test_keyed_errors_translate_when_read
    named = Struct.new(:name).new("Ada")
    identity = Struct.new(:recordable).new(named)
    trashed = RecordingStudioIdentity::NotTrashable.new(identity: identity)
    conflict = RecordingStudioIdentity::IdentityIntegrityError.new(identities: [1, 2])

    assert_equal "Ada can't be moved to the trash.", trashed.message
    assert_equal "Ada can't be moved to the trash.", RecordingStudioIdentity::Copy.message_for(trashed)
    assert_equal "Only one identity is allowed here, but 2 identities are recorded", conflict.message
    assert_equal "An identity can have only one image", RecordingStudioIdentity::Copy.t("messages.image_taken")
    assert_equal "Leave this alone", RecordingStudioIdentity::Copy.message_for(ArgumentError.new("Leave this alone"))
  end

  def test_terminology_fills_sentences_and_keeps_the_article_in_the_locale
    configuration = RecordingStudioIdentity.configuration
    previous_label = configuration.instance_variable_get(:@label)
    previous_plural = configuration.instance_variable_get(:@plural_label)
    configuration.label = "Press profile"
    configuration.plural_label = "Press profiles"
    conflict = RecordingStudioIdentity::IdentityIntegrityError.new(identities: [1, 2])
    image = RecordingStudioIdentity::ImageRejected.new(
      RecordingStudioIdentity::Slots::MESSAGES.fetch(:image),
      copy_key: "messages.image_taken"
    )

    assert_equal "Only one identity is allowed here, but 2 identities are recorded", conflict.message
    assert_equal "Only one press profile is allowed here, but 2 press profiles are recorded",
                 RecordingStudioIdentity::Copy.message_for(conflict)
    assert_equal "An identity can have only one image", image.message
    assert_equal "An press profile can have only one image", RecordingStudioIdentity::Copy.message_for(image)
    assert_equal "An press profile can't be added here.", RecordingStudioIdentity::Copy.t("flashes.cant_add")
    assert_equal "Add press profile", RecordingStudioIdentity::Copy.t("titles.add")
    assert_equal "Edit press profile", RecordingStudioIdentity::Copy.t("titles.edit")
    assert_equal "Edit", RecordingStudioIdentity::Copy.t("actions.edit")
    assert_equal "Restore press profile", RecordingStudioIdentity::Copy.t("actions.restore_identity")
    assert_equal "+ Press profile", RecordingStudioIdentity::Copy.t("actions.add_identity_plus")
    assert_equal "Press profiles", RecordingStudioIdentity::Copy.t("titles.index")
    assert_equal "No press profile yet", RecordingStudioIdentity::Copy.t("empty.no_identity_title")
    assert_equal "No press profiles yet", RecordingStudioIdentity::Copy.t("empty.no_identities_title")
  ensure
    configuration.label = previous_label
    configuration.plural_label = previous_plural
  end
end
