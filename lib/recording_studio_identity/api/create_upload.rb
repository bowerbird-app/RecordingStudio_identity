# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    # Identity uploads default a missing slot to the picture. Cover uploads
    # still send slot background. Attachable then binds the blob to that slot.
    class CreateUpload
      def self.call(context)
        ticket = RecordingStudioAttachable::Api::AttachmentActions::CreateUpload.call(issued_for_image(context))
        { json: ticket }
      end

      def self.issued_for_image(context)
        params = context.params
        slot = params[:slot] || params["slot"]
        return context if slot.present?

        context.with(params: params.merge(slot: RecordingStudioIdentity::IMAGE_SLOT))
      end
      private_class_method :issued_for_image
    end
  end
end
