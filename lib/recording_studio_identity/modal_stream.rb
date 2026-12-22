# frozen_string_literal: true

module RecordingStudioIdentity
  module ModalStream
    module TagBuilder
      def recording_studio_identity_visit(url)
        turbo_stream_action_tag("recording_studio_identity_visit", url: url.to_s)
      end
    end
  end
end
