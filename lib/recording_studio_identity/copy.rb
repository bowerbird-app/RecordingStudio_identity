# frozen_string_literal: true

require "i18n"

module RecordingStudioIdentity
  # Locale lookup for interface copy. Callers pass a key and variables.
  module Copy
    PREFIX = "recording_studio.identity"

    module_function

    def t(key, **)
      I18n.t("#{PREFIX}.#{key}", **RecordingStudioIdentity.configuration.terminology.interpolations, **)
    end

    def message_for(error)
      return t(error.copy_key, **error.copy_variables) if error.respond_to?(:copy_key) && error.copy_key

      error.message
    end
  end
end
