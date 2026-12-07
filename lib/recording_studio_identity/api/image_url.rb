# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    module ImageUrl
      module_function

      def for(recording, actor: nil)
        image = recording && RecordingStudioIdentity.image(recording)
        return if image.nil?

        rails_url = RecordingStudioAttachable::Engine.routes.url_helpers.attachment_file_path(image)
        RecordingStudioAttachable.attachment_payload(
          image, actor: actor, url_mode: nil, rails_url: rails_url
        ).dig(:urls, :file_url).presence
      end

      def actor_from(context)
        return if context.nil?
        return context.actor if context.respond_to?(:actor)

        context.access_grant&.actor if context.respond_to?(:access_grant)
      end
    end
  end
end
