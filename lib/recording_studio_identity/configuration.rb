# frozen_string_literal: true

module RecordingStudioIdentity
  class Configuration
    attr_reader :hooks, :categories, :layout, :allow_return_to, :allow_identity_deletion,
                :image_view_policy, :current_identity_tag, :edit_in_modal
    attr_writer :label, :plural_label

    def initialize
      @hooks = RecordingStudio::Hooks.new
      @categories = Categories.defaults
      @creation_overrides = {}
      @label = @plural_label = @layout = @allow_return_to = @image_view_policy = nil
      @allow_identity_deletion = true
      @current_identity_tag = "Workspace"
      @edit_in_modal = false
    end

    def current_identity_tag=(value)
      text = value.to_s.strip
      raise ArgumentError, "current_identity_tag is required" if text.empty?

      @current_identity_tag = text
    end

    def layout=(value)
      @layout = RecordingStudio::Layout.accept(value)
    end

    def allow_identity_deletion=(value)
      raise ArgumentError, "allow_identity_deletion must be true or false" unless [true, false].include?(value)

      @allow_identity_deletion = value
    end

    def edit_in_modal=(value)
      raise ArgumentError, "edit_in_modal must be true or false" unless [true, false].include?(value)

      @edit_in_modal = value
    end

    def allow_return_to=(checker)
      raise ArgumentError, "allow_return_to must be callable" unless checker.nil? || checker.respond_to?(:call)

      @allow_return_to = checker
    end

    def image_view_policy=(policy)
      if policy.nil?
        @image_view_policy = nil
        return
      end

      raise ArgumentError, "image_view_policy must respond to call" unless policy.respond_to?(:call)

      @image_view_policy = policy
    end

    def terminology
      Terminology.new(label: @label, plural_label: @plural_label)
    end

    def label
      terminology.label
    end

    def plural_label
      terminology.plural_label
    end

    def types
      categories
    end

    def types=(value)
      @categories = Categories.parse(value)
    end

    def creation=(value)
      @creation_overrides = Categories.creation(value)
    end

    def creation
      raw = @creation_overrides
      Creation.new(
        title: raw[:title].presence || locale("creation.title"),
        description: creation_description(raw),
        continue_label: raw[:continue_label].presence || locale("creation.continue_label")
      )
    end

    def category(key)
      normalized = key.to_s.strip.downcase
      categories.find { |category| category.key == normalized }
    end

    def to_h
      {
        label: label,
        plural_label: plural_label,
        types: categories.map(&:key),
        creation: creation.to_h,
        hooks_registered: hooks.instance_variable_get(:@registry).transform_values(&:size),
        layout: layout, allow_return_to: allow_return_to,
        allow_identity_deletion: allow_identity_deletion, image_view_policy: image_view_policy,
        current_identity_tag: current_identity_tag, edit_in_modal: edit_in_modal
      }
    end

    def merge!(hash)
      return unless hash.respond_to?(:each)

      hash.each do |key, value|
        setter = "#{key}="
        public_send(setter, value) if respond_to?(setter)
      end
    end

    private

    def creation_description(raw)
      return raw[:description].presence if raw[:description_set]

      locale("creation.description").presence
    end

    def locale(key)
      Copy.t(key, **terminology.interpolations)
    end
  end
end
