# frozen_string_literal: true

require_relative "api/identity_record_schema"
require_relative "api/identity_resource"
require_relative "api/image_actions"
require_relative "api/current_identity"

module RecordingStudioIdentity
  module Api
    TYPE = "RecordingStudioIdentity::Identity"
    FIELDS = %i[name kind description website_url].freeze
    OUTPUT_KEYS = { name: { type: "string" }, kind: { type: "string" },
                    description: { type: "string", nullable: true }, website_url: { type: "string", nullable: true },
                    image_url: { type: "string", nullable: true },
                    background_image_url: { type: "string", nullable: true } }.freeze

    module_function

    def register!
      return unless defined?(::RecordingStudioApi)

      ::RecordingStudioApi.configuration.each_api { |api| register_api(api.name) }
    end

    def register_api(api)
      register_type(api)
      register_resource_handlers(api)
      CurrentIdentity.register!(api)
      ImageActions.register!(api)
      ImageActionCopy.document_create_upload
    end

    def register_type(api)
      return if ::RecordingStudioApi.recordable_registration_for(TYPE, api:)

      ::RecordingStudioApi.register_recordable_type_api(TYPE, **type_options(api))
    end

    def type_options(api)
      {
        api:, operations: %i[index show create update], auto_capability_actions: false,
        capability_actions: %i[
          create_upload identity_set_image identity_remove_image
          identity_set_background_image identity_remove_background_image
        ],
        serializer: method(:serialize_fields),
        output_keys: OUTPUT_KEYS, writable_attributes: FIELDS,
        openapi: openapi_docs
      }
    end

    def register_resource_handlers(api)
      {
        index: IdentityResource::Index,
        show: IdentityResource::Show,
        create: IdentityResource::Create,
        update: IdentityResource::Update
      }.each do |action, handler|
        next if ::RecordingStudioApi.resource_handler(TYPE, action, api:)

        ::RecordingStudioApi.register_resource_handler(TYPE, action, api:, handler:)
      end
    end

    def serialize_fields(identity, context: nil, **)
      recording = context&.recording
      FIELDS.index_with { |field| identity.public_send(field) }.merge(
        image_url: file_url_for(recording && RecordingStudioIdentity.image(recording)),
        background_image_url: file_url_for(recording && RecordingStudioIdentity.background_image(recording))
      )
    end

    def file_url_for(attachment)
      return if attachment.nil?

      rails_url = RecordingStudioAttachable::Engine.routes.url_helpers.attachment_file_path(attachment)
      attachment.recordable.original_url(rails_url: rails_url)
    end

    def kind_values
      RecordingStudioIdentity.categories.map(&:key)
    end

    def openapi_docs
      { details_schema: details_schema, tag: tag_docs, tags: ["Workspace"], **operation_docs }
    end

    def tag_docs
      {
        group: "Workspace",
        description: "A public workspace for a person, company, brand, or organisation. The id is the recording id."
      }
    end

    def details_schema
      {
        type: "object",
        properties: {
          name: { type: "string" }, kind: { type: "string", enum: kind_values },
          description: { type: "string" }, website_url: { type: "string" },
          image_url: { type: "string", nullable: true },
          background_image_url: { type: "string", nullable: true }
        }
      }
    end

    def operation_docs
      { index: index_docs, show: show_docs, create: create_docs, update: update_docs }
    end

    def index_docs
      docs("List workspaces",
           "Lists workspaces under a parent. Needs Accessible view on that parent. Pass parent_id. " \
           "Paginate with limit and pagination_token.")
    end

    def show_docs
      docs("Show workspace",
           "Returns one workspace. Needs Accessible view on it. A match outside this workspace is not found. " \
           "image_url is the picture URL, or null when there is no picture or that picture is trashed. " \
           "background_image_url is the cover URL, or null when there is no cover or that cover is trashed.")
    end

    def create_docs
      docs("Create workspace",
           "Adds a workspace under a parent. Needs Accessible edit on that parent. kind must be a " \
           "configured category. name is required. description and website_url are optional.")
    end

    def update_docs
      docs("Update workspace",
           "Revises this workspace. Needs Accessible edit on it. name, description, website_url, and kind may " \
           "change. A new kind must be a configured category. The stored kind can stay when that category was removed.")
    end

    def docs(summary, description)
      { summary:, description: }
    end
  end
end
