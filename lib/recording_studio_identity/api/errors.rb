# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    module Errors
      module_function

      def wrap
        yield
      rescue RecordingStudioIdentity::NotFound, RecordingStudioIdentity::ParentNotAllowed => e
        raise ::RecordingStudioApi::NotFoundError, Copy.message_for(e)
      rescue RecordingStudioIdentity::NotAuthorized => e
        raise ::RecordingStudioApi::AuthorizationError, Copy.message_for(e)
      rescue RecordingStudioIdentity::Invalid, RecordingStudioIdentity::IdentityAlreadyExists,
             RecordingStudioIdentity::IdentityIntegrityError, RecordingStudioIdentity::Trashed,
             RecordingStudioIdentity::ImageRejected, ArgumentError => e
        raise ::RecordingStudioApi::InvalidActionInputError, Copy.message_for(e)
      end
    end
  end
end
