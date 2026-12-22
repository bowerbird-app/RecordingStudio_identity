# frozen_string_literal: true

module RecordingStudioIdentity
  module IdentitiesHelper
    def identity_kept?(recording)
      recording.present? && RecordingStudio::Recording.kept.exists?(recording.id)
    end

    # The default layout reads these with `content_for(...).to_s.strip`, which
    # drops HTML safety, then the title tag and PageTitle escape again.
    # `content_for` append would escape first. `flush: true` stores the raw
    # string, so the layout escapes it once.
    def identity_page_heading(title, subtitle = nil)
      content_for :title, title.to_s, flush: true
      content_for :subtitle, subtitle.to_s, flush: true if subtitle.present?
    end

    def identity_t(key, **)
      RecordingStudioIdentity::Copy.t(key, **)
    end

    def identity_home_path
      main_app.root_path if main_app.respond_to?(:root_path)
    end

    def identity_recording_name(recording)
      recordable = recording.recordable
      return recordable.name if recordable.respond_to?(:name) && recordable.name.present?
      return recordable.title if recordable.respond_to?(:title) && recordable.title.present?

      recording.id
    end

    def identity_recording_type_label(recording)
      RecordingStudio.recordable_type_label(recording.recordable_type)
    end

    def identity_field_error(record, field)
      record.errors.full_messages_for(field).to_sentence.presence
    end

    def identity_kind_select?(identity)
      return false if identity.nil?

      categories = RecordingStudioIdentity.categories
      return false if categories.empty?
      return false if categories.one? && categories.first.key == identity.recordable.kind

      true
    end

    def identity_kind_options(record, identity)
      categories = RecordingStudioIdentity.categories
      configured = categories.map(&:key)
      options = categories.map { |category| [category.label, category.key] }
      [identity.recordable.kind, record.kind].compact.uniq.each do |key|
        options << [key, key] unless configured.include?(key)
      end
      options
    end

    def identity_field_label(category, field)
      return category.field_label(field) if category

      RecordingStudioIdentity::Copy.t("fields.#{field}")
    end

    def identity_category_label(identity)
      RecordingStudioIdentity.category_for(identity)&.label || identity.recordable.kind
    end

    def identity_image_accept
      configured = RecordingStudio.capability_options(:attachable, for: Identity.name).to_h
      types = configured.fetch(:allowed_content_types) do
        RecordingStudioAttachable.configuration.allowed_content_types
      end
      Array(types).join(",")
    end

    def identity_form_data
      { controller: "flat-pack--unsaved-changes" }
    end

    def identity_submit_data
      { "flat-pack--unsaved-changes-target" => "submit" }
    end

    def identity_from_show?
      return false unless respond_to?(:controller) && controller.respond_to?(:identity_from_show?)

      controller.identity_from_show?
    end
  end
end
