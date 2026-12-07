# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    module ImageUrl
      module_function

      def for(recording, actor: nil)
        image = recording && RecordingStudioIdentity.image(recording)
        return if image.nil?

        rails_url = RecordingStudioAttachable::Engine.routes.url_helpers.attachment_file_path(image)
        delivered = image.recordable.original_url(rails_url: rails_url)
        absolute(image, delivered, actor: actor, rails_url: rails_url)
      end

      def actor_from(context)
        return if context.nil?
        return context.actor if context.respond_to?(:actor)

        context.access_grant&.actor if context.respond_to?(:access_grant)
      end

      def absolute(image, delivered, actor:, rails_url:)
        return delivered if delivered.to_s.include?("://")

        RecordingStudioAttachable::AttachmentPayload.absolute_file_url(
          image, actor: actor, url_mode: nil, rails_url: rails_url
        ).presence || with_origin(delivered)
      end

      def with_origin(path)
        origin = RecordingStudioAttachable::AttachmentPayload.public_origin
        return path if origin.blank? || path.blank?

        "#{origin.chomp('/')}#{path.start_with?('/') ? path : "/#{path}"}"
      end
    end
  end
end
