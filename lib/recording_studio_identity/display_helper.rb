# frozen_string_literal: true

module RecordingStudioIdentity
  module DisplayHelper
    def recording_studio_identity_image(identity, size: :md, shape: :rounded, show_tooltip: true)
      name = RecordingStudioIdentity.display_name(identity)
      image = RecordingStudioIdentity.image(identity)
      variant = %i[xs sm md].include?(size.to_sym) ? :square_small : :square_med
      src = image && authorized_attachment_preview_path(image, variant)
      alt = Copy.t("image.alt", name: name)

      render FlatPack::Avatar::Component.new(
        src: src, alt: alt, name: name, size: size, shape: shape, show_tooltip: show_tooltip
      )
    end

    def recording_studio_identity_background_src(identity)
      background = RecordingStudioIdentity.background_image(identity)
      return if background.nil?

      authorized_attachment_preview_path(background, :large)
    end

    def recording_studio_identity_card(identity, description: true, website: true)
      render partial: "recording_studio_identity/identities/card",
             locals: { identity: identity, show_description: description, show_website: website }
    end

    def recording_studio_identity_display_name(identity)
      RecordingStudioIdentity.display_name(identity)
    end

    def recording_studio_identity_show_modal_id(identity)
      "identity-show-#{identity.id}"
    end

    def recording_studio_identity_edit_modal_id(identity)
      "identity-edit-#{identity.id}"
    end

    def recording_studio_identity_show_modal(identity, id: nil, size: :lg)
      render FlatPack::Modal::Component.new(
        id: id || recording_studio_identity_show_modal_id(identity),
        title: RecordingStudioIdentity.display_name(identity),
        size: size,
        navigable: true,
        src: recording_studio_identity_modal_show_path(identity)
      )
    end

    def recording_studio_identity_edit_modal(identity, id: nil, size: :lg)
      render FlatPack::Modal::Component.new(
        id: id || recording_studio_identity_edit_modal_id(identity),
        title: RecordingStudioIdentity::Copy.t("titles.edit"),
        size: size,
        navigable: true,
        src: recording_studio_identity_modal_edit_path(identity)
      )
    end

    def recording_studio_identity_show_modal_button(identity, text: nil, modal_id: nil, **)
      recording_studio_identity_modal_button(
        identity,
        text: text.presence || RecordingStudioIdentity::Copy.t("actions.view"),
        modal_id: modal_id || recording_studio_identity_show_modal_id(identity),
        title: RecordingStudioIdentity.display_name(identity),
        **
      )
    end

    def recording_studio_identity_edit_modal_button(identity, text: nil, modal_id: nil, **)
      recording_studio_identity_modal_button(
        identity,
        text: text.presence || RecordingStudioIdentity::Copy.t("actions.edit_identity"),
        modal_id: modal_id || recording_studio_identity_edit_modal_id(identity),
        title: RecordingStudioIdentity::Copy.t("titles.edit"),
        **
      )
    end

    private

    def recording_studio_identity_modal_show_path(identity)
      if respond_to?(:recording_studio_identity)
        recording_studio_identity.identity_path(identity)
      else
        identity_path(identity)
      end
    end

    def recording_studio_identity_modal_edit_path(identity)
      if respond_to?(:recording_studio_identity)
        recording_studio_identity.edit_identity_path(identity)
      else
        edit_identity_path(identity)
      end
    end

    def recording_studio_identity_modal_button(_identity, text:, modal_id:, title:, **)
      render FlatPack::Button::Component.new(
        text: text,
        type: "button",
        data: { modal_id: modal_id, modal_title: title },
        **
      )
    end
  end
end
