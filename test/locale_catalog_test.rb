# frozen_string_literal: true

require "test_helper"
require "yaml"

class LocaleCatalogTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  REMOVED = %w[actions.add_identity actions.delete titles.edit_with_name].freeze

  def test_call_sites_exist_in_english_and_removed_keys_stay_gone
    keys = call_site_keys
    missing = keys.reject { |key| english_string?(key) }

    assert_empty missing, "Missing recording_studio.identity keys: #{missing.join(', ')}"
    REMOVED.each do |key|
      refute english_string?(key), "#{key} should stay removed"
      refute I18n.exists?("recording_studio.identity.#{key}"), "#{key} should not return a translation"
    end
    assert_equal "Website", english.dig(
      "activerecord", "attributes", "recording_studio_identity/identity", "website_url"
    )
  end

  def test_default_categories_and_fields_resolve_from_the_locale
    RecordingStudioIdentity::Categories::DEFAULTS.each_key do |key|
      assert english_string?("categories.#{key}.label"), key
      assert english_string?("categories.#{key}.description"), key
    end
    RecordingStudioIdentity::Categories::FIELD_NAMES.each do |field|
      assert english_string?("fields.#{field}"), field
    end
  end

  private

  def call_site_keys
    keys = []
    Dir.glob(File.join(ROOT, "{app,lib}/**/*.{rb,erb}")).each do |path|
      source = File.read(path)
      source.scan(/(?:Copy\.t|identity_t|identity_copy|locale)\(\s*"([^"]+)"/m) { keys << Regexp.last_match(1) }
      source.scan(/copy_key:\s*"([^"]+)"/) { keys << Regexp.last_match(1) }
      source.scan(/"recording_studio\.identity\.([a-z0-9_.]+)"/) { keys << Regexp.last_match(1) }
    end
    keys.flat_map { |key| expand(key) }.uniq
  end

  def expand(key)
    return [key] unless key.include?("\#{")

    case key
    when "fields.\#{field}"
      RecordingStudioIdentity::Categories::FIELD_NAMES.map { |field| "fields.#{field}" }
    else
      flunk "Unrecognized dynamic locale key #{key}"
    end
  end

  def english_string?(key)
    node = locale
    key.split(".").each do |part|
      return false unless node.is_a?(Hash) && node.key?(part)

      node = node[part]
    end
    node.is_a?(String)
  end

  def locale
    english.fetch("recording_studio").fetch("identity")
  end

  def english
    @english ||= YAML.safe_load_file(File.join(ROOT, "config/locales/en.yml")).fetch("en")
  end
end
