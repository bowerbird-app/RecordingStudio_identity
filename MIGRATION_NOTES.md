# Upgrade notes

## 0.14.7

Bump to `0.14.7`. Previous is `0.14.6`. There is no migration.

`identity_set_image`, `identity_remove_image`, `show_current_identity`, and `update_current_identity` document a 200 identity record. The fields match show: `id`, `type`, `parent_id`, `root_id`, `created_at`, `updated_at`, `name`, `kind`, `description`, `website_url`, and `image_url`. Paths, tool names, and JSON bodies stay the same.

Earlier upgrade notes are in `CHANGELOG.md`.
