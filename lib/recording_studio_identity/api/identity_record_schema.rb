# frozen_string_literal: true

module RecordingStudioIdentity
  module Api
    module IdentityRecordSchema
      module_function

      def schema(api)
        ::RecordingStudioApi::Services::DocumentationCatalog.recording_schema(TYPE, api: api)
      end

      def response(description, api:)
        {
          "200" => {
            description: description,
            content: { "application/json" => { schema: schema(api) } }
          }
        }
      end
    end
  end
end
