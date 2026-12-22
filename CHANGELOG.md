# Changelog

All notable changes to Recording Studio Identity are documented here.

The format is based on Keep a Changelog, and this project uses Semantic Versioning.

Repository: https://github.com/bowerbird-app/RecordingStudio_identity

## [0.18.0] - 2026-12-22

### Added

- Identity show and edit can open in a Flatpack navigable modal. The same routes serve the full page and the modal. A request whose `Turbo-Frame` header is `<modal id>-screen` skips the layout and wraps the screen in `flat_pack_modal_screen`. Direct visits, deep links, and bookmarks still render the full page.
- Host helpers `recording_studio_identity_show_modal`, `recording_studio_identity_edit_modal`, and the matching trigger buttons. `config.edit_in_modal` defaults to false. Set it to true and the full-page show Edit button opens the edit modal.
- Saving from a modal closes it with a saved toast, then refreshes the page behind it, or visits `return_to` when that path is present. Trash from a modal closes it and visits the identity list. Pin `recording_studio_identity/modal_stream` so that visit can run.
- The show modal Edit button says Edit. The identity card fills the modal instead of sitting in the left column of the full-page two-column grid.

### Upgrade notes

Pin `v0.18.0`. There is no migration. Full-page show and edit stay the default. Hosts that open a modal should pin Turbo and `recording_studio_identity/modal_stream`.

Compare [v0.17.0...v0.18.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.17.0...v0.18.0).

## [0.17.0] - 2026-12-17

### Added

- An identity has a background image (cover) as well as the profile picture. Each is one Attachable slot (`image` and `background`). `RecordingStudioIdentity.set_background_image`, `attach_background_file`, `remove_background_image`, and `background_image` match the picture methods.
- Web routes `PATCH` and `DELETE /identities/:id/background_image`. The edit form adds a Flatpack image input named `identity[background_image]`.
- JSON actions `identity_set_background_image` and `identity_remove_background_image` (capability `:identity_image`). MCP tools are `workspace_set_background_image` and `workspace_remove_background_image`. Identity records include `background_image_url`.
- The identity show page is one Flatpack card in a two-column grid (`FlatPack::Grid` `cols: 2`). From the `md` breakpoint the card is one column of that grid. Below that it is the full width. The card uses `shadow: :md` and `body_align: :center`. The cover runs across the top. The profile picture is a circle avatar centered on the bottom edge of the cover. The body uses padding `:md` on each side, and a stack (`gap: :sm`) for the name and the other details. There is no page heading above it. Back and Edit stay in the top bar.

### Changed

- The identity no longer uses `declare_single_child` for attachments. Slot cardinality is what keeps one file in each slot. A second file in a slot revises that attachment. A trashed file does not occupy the slot, so the next upload creates a new attachment.
- `create_upload` takes an optional `slot`. Omit it and the picture slot `image` is used, so an existing client that uploads and then calls set image still works. Send `background` for the cover. A signed blob is only accepted for the slot it was issued for.
- Development and dummy apps pin Attachable `v0.46.0` (`~> 0.46`) and FlatPack `v0.5.9` (`~> 0.5`). The gemspec floors are Attachable `>= 0.46.0` and FlatPack `>= 0.5.8`, `< 1.0`. FlatPack 0.5.8 removes the empty strip under `cover.overlap`, so the show card uses the same padding on the top and the bottom of the body.

### Upgrade notes

Pin `v0.17.0`. This needs a migration.

1. Install and run Attachable `v0.46.0` migrations first. That release adds the nullable `slot` column on attachments.
2. Then install and run this gem's migration. It sets `slot` to `image` on existing identity attachments whose slot is still empty. `down` clears `image` and `background` slots on those rows.

`create_upload` without `slot` still uploads the picture. Nothing breaks for an existing API or MCP client. Send `slot` `background`, then `workspace_set_background_image`, for a cover. Hosts that include MCP tools from `McpCopy.tool_names` pick up the two new names.

A picture that was trashed no longer comes back when a new picture is stored. The new file is a new attachment in the `image` slot. Importing a second picture replaces the current one instead of raising `SlotTaken`.

Compare [v0.16.1...v0.17.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.16.1...v0.17.0).

## [0.16.1] - 2026-12-16

### Changed

- The identity show page registers Edit with `register_page_nav` (`role: :primary`) when update is allowed. Recording Studio's default layout draws it in the top-right slot of the top nav. The inline button is gone.

### Upgrade notes

Pin `v0.16.1`. There is no migration. A host that sets `config.layout` must render `page_nav_button_group` or the Edit action does not appear. The default layout already does this.

Compare [v0.16.0...v0.16.1](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.16.0...v0.16.1).

## [0.16.0] - 2026-12-16

### Changed

- Identity responses declare field types on `output_keys`. `name` and `kind` are strings. `kind` has no enum on the response, so a stored kind whose category was removed still validates. Create and update still take a configured category through `details_schema`. `description`, `website_url`, and `image_url` are nullable strings.
- Development and dummy apps pin Recording Studio API `v1.31.0` (`~> 1.31`).

### Upgrade notes

Pin `v0.16.0`. There is no migration. Hosts need RecordingStudio_api `>= 1.31.0`.

Compare [v0.15.0...v0.16.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.15.0...v0.16.0).

## [0.15.0] - 2026-12-11

### Changed

- Edit and create forms show Name above Type.
- `config.allow_identity_deletion` defaults to true. Edit still shows the trash button, and `DELETE /identities/:id` still moves the identity to the trash. Set it to false and the button is not rendered. Delete is forbidden, and the identity stays. `trashable:` is unchanged.
- Saving a picture posts `identity[image]` with the rest of the identity fields. The edit form used to post an empty hidden `image[signed_blob_id]` and was not multipart, so the file never left the browser and direct upload never ran. A blank signed blob does not change the picture. A signed blob that does not resolve, or a file the server rejects, renders the form with the error instead of a successful redirect. A real signed blob is still accepted.
- When `config.active_storage.variant_processor` is unset and the host bundle includes `ruby-vips` and `image_processing`, the engine selects `:vips`. Rails otherwise defaults to mini_magick. If that gem is missing, Active Storage leaves the transformer unset and every avatar preview raises `NoMethodError`.
- Identity page headings pass the raw string into `content_for` with `flush: true`. A plain `content_for` append escapes the string, and the default layout's `.to_s.strip` drops HTML safety, so the title tag and `FlatPack::PageTitle` escape it again. A name such as Marco's space showed as `Marco&#39;s space` in the heading and the browser tab.
- Development and dummy apps pin FlatPack `v0.3.3`. The gemspec floor is `>= 0.3.3`, `< 1.0`. `FlatPack::ImageInput` uses a pointer cursor, so the avatar circle shows a pointer. A disabled input uses `cursor-not-allowed`.

### Upgrade notes

Pin `v0.15.0`. There is no migration. Leave `config.allow_identity_deletion` unset to keep deletion. A host that does not want the trash button sets it to false. featured_in does that in its own release. Avatar previews need libvips on the host. featured_in already installs libvips, `ruby-vips`, and `image_processing`, and does not set `config.active_storage.variant_processor`. This version selects `:vips` for that setup. A host that set the processor keeps its setting.

Compare [v0.14.7...v0.15.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.7...v0.15.0).

## [0.14.7] - 2026-12-08

### Changed

- `identity_set_image`, `identity_remove_image`, `show_current_identity`, and `update_current_identity` document a 200 response. The schema is the identity record from show. Fields are `id`, `type`, `parent_id`, `root_id`, `created_at`, `updated_at`, `name`, `kind`, `description`, `website_url`, and `image_url`. OpenAPI and MCP read that same schema.

### Upgrade notes

Pin `v0.14.7`. There is no migration. Paths, tool names, and JSON bodies stay the same. Clients that read the output schema for these four operations now see the identity record fields.

Compare [v0.14.6...v0.14.7](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.6...v0.14.7).

## [0.14.6] - 2026-12-07

### Changed

- MCP `workspace_create_upload` input fields come from Attachable `RecordingStudioAttachable::Api::AttachmentCopy::Fields.create_upload`. Attachable already dropped `AttachmentContracts::CREATE_UPLOAD_FIELDS` in 0.37.1. Identity OpenAPI for `create_upload` names the same fields.
- The gemspec Attachable floor is `>= 0.37.1`, the first tag with `Fields.create_upload`. Dev and dummy pin Attachable `v0.40.0` (highest released tag that still resolves with FlatPack `v0.2.0`). Attachable `0.40.1` requires FlatPack `>= 0.2.10`, so it is excluded.

### Upgrade notes

Pin `v0.14.6`. Hosts on Attachable before `0.37.1` must upgrade Attachable first. Dummy hosts need Attachable's rights-confirmation columns on `recording_studio_attachable_attachments`. MCP and OpenAPI clients that read `create_upload` fields now see `filename`, `byte_size`, `checksum`, `content_type`, `data`, `file`, and `rights_confirmed`. The JSON action is still `create_upload`.

Compare [v0.14.5...v0.14.6](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.5...v0.14.6).

## [0.14.5] - 2026-12-07

### Changed

- Current-workspace MCP descriptions and the many-workspaces API error no longer name `show_workspace`, `update_workspace`, `show_identity`, or `update_identity`. Those names are not on a public-only host. The text now says workspaces on a many-slot root are read and updated by id where the host offers it. JSON endpoints stay `show_current_identity` and `update_current_identity`.
- The MCP upload tool for this type is `workspace_create_upload`. It still calls the API action `create_upload`. MCP's default name was `identity_create_upload`. Include it only on APIs that already have that action (today: public). Operations does not get the upload tool.

### Upgrade notes

Pin `v0.14.5`. There is no migration. MCP clients that read `show_current_workspace` / `update_current_workspace` descriptions, or the many-workspaces error, see the new wording. MCP clients and host include lists that named `identity_create_upload` should use `workspace_create_upload` on public, or `RecordingStudioIdentity::McpCopy.tool_names(api:)`. JSON still posts to `/identities/:id/actions/create_upload`. Hosts that build an MCP include list from `McpCopy.tool_names` should pass the API, e.g. `RecordingStudioIdentity::McpCopy.tool_names(api: operations_api)`, because plain `tool_names` (no `api:`) still lists `workspace_create_upload` and an operations host would then include a tool that API doesn't have.

Compare [v0.14.4...v0.14.5](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.4...v0.14.5).

## [0.14.4] - 2026-12-06

### Changed

- MCP tools that named identity now use workspace: `list_workspaces`, `show_workspace`, `create_workspace`, `update_workspace`, `show_current_workspace`, `update_current_workspace`, and `workspace_remove_image`. They still call the same JSON API operations and actions. `identity_create_upload` is unchanged.

### Upgrade notes

Pin `v0.14.4`. There is no migration. MCP clients and host include lists that named `list_identities`, `show_identity`, `create_identity`, `update_identity`, `show_current_identity`, `update_current_identity`, or `identity_remove_image` should use the workspace names, or keep `RecordingStudioIdentity::McpCopy.tool_names`. JSON still uses `/identities`, `identity_set_image`, `identity_remove_image`, `show_current_identity`, and `update_current_identity`.

Compare [v0.14.3...v0.14.4](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.3...v0.14.4).

## [0.14.3] - 2026-12-04

### Changed

- The MCP tool that stores the workspace picture is `workspace_set_image`. It still calls the API action `identity_set_image`. `identity_create_upload` is unchanged.

### Upgrade notes

Pin `v0.14.3`. There is no migration. MCP clients and host include lists that named `identity_set_image` should use `workspace_set_image`, or keep `RecordingStudioIdentity::McpCopy.tool_names`. JSON still posts to `/identities/:id/actions/identity_set_image`.

Compare [v0.14.2...v0.14.3](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.2...v0.14.3).

## [0.14.2] - 2026-12-03

### Changed

- OpenAPI and MCP docs titles and visible descriptions say workspace. Tool names, the public type name, and the OpenAPI tag name Identity are unchanged.

### Upgrade notes

Pin `v0.14.2`. There is no migration. Docs that showed Identity in those titles and descriptions now show workspace. Snapshot tests that matched the old titles or identity wording need those strings updated.

Compare [v0.14.1...v0.14.2](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.1...v0.14.2).

## [0.14.1] - 2026-12-03

### Changed

- OpenAPI and MCP docs put identity tools in the Workspace group. The type tag, tag group, `create_upload` title, and current-identity tool titles now say Workspace. Tool names, classes, and `current_identity_tag` are unchanged. The default `current_identity_tag` is Workspace so current-root tools sit in that same group. Public and operations share that tag.

### Upgrade notes

Pin `v0.14.1`. There is no migration. Docs sidebars that grouped these tools under Identity now show Workspace. Set `config.current_identity_tag` when the current-root tools should sit in another group.

Compare [v0.14.0...v0.14.1](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.14.0...v0.14.1).

## [0.14.0] - 2026-12-01

### Changed

- Interface copy is read from `recording_studio.identity` in `config/locales/en.yml` when it is shown. Category names, field labels, validation messages, and flashes follow the request locale. A host adds other languages in its own locale files.

### Upgrade notes

Pin `v0.14.0`. There is no migration. Sentences no longer receive `%{article}` or `%{Article}`. The article is part of the locale string (`An %{term}`). A host that renames the term should override those sentences. `Terminology#article` is gone. Drop host copies of `actions.add_identity`, `actions.delete`, and `titles.edit_with_name`.

Compare [v0.13.0...v0.14.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.13.0...v0.14.0).

## [0.13.0] - 2026-12-01

### Changed

- An identity's kind can change after it is created. Update, the edit form, the JSON API, and MCP accept `kind`. A new kind must be a configured category. Omitting `kind`, or sending the stored kind, still saves when that category was removed. The recording id stays the same. A kind-only change writes one revision. Edit shows a type select of the configured categories. The select stays off when there are no categories, and when the only configured category is already the stored kind. A stored kind that is no longer configured stays in the select.

### Upgrade notes

Pin `v0.13.0`. There is no migration. `update_identity` and `update_current_identity` take `kind`. A kind that is not configured is rejected when it differs from the stored kind.

Compare [v0.12.0...v0.13.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.12.0...v0.13.0).

## [0.12.0] - 2026-11-24

### Added

- `show_current_identity` and `update_current_identity` read and update the one identity on the API client's root. They take no `id` and no `parent_id`. A root with no identity is an error. A root that allows many identities is an error. Update takes `name`, `description`, and `website_url` at the root of the input. `kind` cannot change.

### Upgrade notes

Pin `v0.12.0`. There is no migration. Include the tools with `RecordingStudioIdentity::McpCopy.tool_names` on each MCP server. That list now includes `show_current_identity` and `update_current_identity`. The docs tag defaults to Identity. Set `config.current_identity_tag` to move those two tools into another group, for example Workspace. Recording Studio MCP has no per-tool tag on a named operation, so these tools are endpoints and the setting is what their OpenAPI tag reads.

```ruby
RecordingStudioIdentity.configure do |config|
  config.current_identity_tag = "Workspace"
end
```

Compare [v0.11.1...v0.12.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.11.1...v0.12.0).

## [0.11.1] - 2026-11-23

### Added

- Named MCP tools for identity on public and operations: `list_identities`, `show_identity`, `create_identity`, `update_identity`, `identity_set_image`, and `identity_remove_image`. Workspace and press center identities share that set and are told apart by `parent_id`. `kind` stays create-only. There is no delete tool. `create_upload` stays with Attachable. A one-slot parent (`allow: :one`) that already has an identity refuses a second create. A parent that allows many (`allow: :many`) can hold several.

### Changed

- Dummy and development apps pin Recording Studio API `v1.21.3` (`~> 1.21`) and Recording Studio MCP `v0.45.2` (`~> 0.45.2`). Dummy also pins Oauth `v0.26.1` and Site Settings `v0.7.0` so MCP can boot.
- Dummy lockfile bumps Puma to `>= 8.1.2`, Brakeman to `8.1.1`, and net-ssh to `>= 7.3.10`. The root lockfile also bumps Puma to `>= 8.1.2`.

### Upgrade notes

Pin `v0.11.1`. There is no identity migration. Hosts that mount Recording Studio MCP should include `RecordingStudioIdentity::McpCopy.tool_names` on both the public and operations MCP servers. Add Identity to `list_parent_id_types` so `list_identities` advertises `parent_id`. Create still goes through `RecordingStudioIdentity.create`, so a one-slot parent that already has an identity refuses a second create. A parent that allows many can hold several. When a host loads Site Settings with MCP, add `RecordingStudioSiteSettings::SiteSetting` to `config.recordable_types`. Dummy MCP needs that type listed and the Site Settings migration applied.

Compare [v0.11.0...v0.11.1](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.11.0...v0.11.1).

## [0.11.0] - 2026-11-19

### Changed

- Development and dummy apps pin Recording Studio `v7.8.0` (`~> 7.8`) and FlatPack `v0.2.0` (`~> 0.2`).
- Root pins move to Accessible `v0.58.0` (`~> 0.58`), Admin `v2.20.0` (`~> 2.20`), API `v1.21.2` (`~> 1.21`), Attachable `v0.34.0` (`~> 0.34`), Icons `v0.5.0` (`~> 0.5`), Logs `v0.9.0` (`~> 0.9`), Metrics `v0.10.0` (`~> 0.10`), Moveable `v6.1.0` (`~> 6.1`), and Trashable `v1.3.0` (`~> 1.3`).
- Dummy pins move to Accessible `v0.58.0` (`~> 0.58`), Admin `v2.20.0` (`~> 2.20`), API `v1.21.2` (`~> 1.21`), Attachable `v0.34.0` (`~> 0.34`), Cache `v0.8.0` (`~> 0.8`), Icons `v0.5.0` (`~> 0.5`), Logs `v0.9.0` (`~> 0.9`), Metrics `v0.10.0` (`~> 0.10`), Moveable `v6.1.0` (`~> 6.1`), Root Switchable `v0.17.0` (`~> 0.17`), and Trashable `v1.3.0` (`~> 1.3`).
- The dummy importmap drops the `flat_pack/heroicons` pin. FlatPack 0.2 renders icons on the server.
- Gemspec runtime floors stay the same.

### Upgrade notes

Pin `v0.11.0`. There is no identity migration. Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not. flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration. The dummy schema does not copy those Recording Studio migrations. Recording Studio API 1.21 loads `config/recording_studio_api.yml` at boot and raises when that file is missing. API clients need the optional `owner_type` and `owner_id` columns from API migration `20261117000024`.

Compare [v0.10.0...v0.11.0](https://github.com/bowerbird-app/RecordingStudio_identity/compare/v0.10.0...v0.11.0).

## [0.10.0] - 2026-11-18

### Changed

- The identity list no longer shows trashed identities or a restore control. Trashable's screens manage trash.

### Upgrade notes

Pin `v0.10.0`. There is no identity migration. Mounted screens need no host change. Drop `trashed_identities` if you pass it into the gem list partial. The list omits trashed identities. Use Trashable's screens to restore them. The edit trash button, the show-page trash alert, and the one-slot vacancy alert stay.

## [0.9.0] - 2026-11-18

### Added

- `config.image_view_policy` is an optional class or callable. Identity passes it to Attachable as `authorize_with` for the identity picture. Attachable calls `call(action:, actor:, recording:, role:)`. `recording` is the identity. Return true to allow that action. Leave the setting unset and an anonymous visitor still cannot open the picture.

### Upgrade notes

Pin `v0.9.0`. There is no identity migration. Hosts that do not set `image_view_policy` keep the current file check. Set the policy in an initializer when a public press center should show the picture.

```ruby
class PublicIdentityImage
  def self.call(action:, actor:, recording:, role:)
    return true if action.to_sym == :view && public_press_center?(recording)

    RecordingStudioAccessible::Authorization.allowed?(actor: actor, recording: recording, role: role)
  end

  def self.public_press_center?(recording)
    false
  end
end

RecordingStudioIdentity.configure do |config|
  config.image_view_policy = PublicIdentityImage
end
```

## [0.8.0] - 2026-11-18

### Added

- Identity JSON includes `image_url` on show, index, create, update, `identity_set_image`, and `identity_remove_image`. The value is the picture URL from Attachable's configured URL mode, or null when there is no picture or that picture is trashed.

### Upgrade notes

Pin `v0.8.0`. There is no identity migration. No host code change is required. `image_url` is a new field. This gem does not pass `mode: :direct`, so an unset `direct_url_host` does not raise.

## [0.7.1] - 2026-11-18

### Added

- `RecordingStudio::Capabilities::Identities.to` accepts `trashable:`. It defaults to `true`. `trashable: false` stops identities on that parent from being trashed. Edit hides the trash button. The identity delete route flashes and does not trash. `recording_studio_trashable_trash!` raises `RecordingStudioIdentity::NotTrashable`. `can?(:trash)` is false. Editing still works. Images stay trashable. The identity JSON resource still does not expose trash. `POST .../actions/trashable_trash` and `DELETE /identities/:id` are refused.

### Changed

- Add and edit use two Flatpack buttons instead of a button group. Save uses Flatpack unsaved-changes: it stays the default style until a field changes, then it becomes the primary button. Cancel is secondary. When the identity can be trashed, the trash button sits on the right of that row.

### Upgrade notes

Pin `v0.7.1`. There is no identity migration. Leave `trashable:` unset to keep today's behaviour. Opt out per parent with `Identities.to(allow: :one, trashable: false)`. This is not a global config flag. Any other value raises `ConfigurationError`. Restore still works for an identity that is already in the trash. The dummy Workspace uses `trashable: false`. Agency and Project stay trashable.

## [0.7.0] - 2026-11-18

### Added

- Identity create and edit accept `return_to`. A safe path is carried from the category screen to the details form, and from the edit form, as a hidden field. After a successful create or update the screen redirects there. Cancel and back use it too.
- `config.allow_return_to` is an optional callable. It receives a path that already passed the same-host check and can reject it. Leave it unset to allow every safe path.

### Upgrade notes

Pin `v0.7.0`. There is no identity migration. Hosts that do not pass `return_to` keep the redirect to the identity page. A safe path starts with one `/`. Protocol-relative paths, schemes, backslashes, and control characters are ignored. `config.allow_return_to` can narrow that set. It cannot make an unsafe value into a redirect.

## [0.6.2] - 2026-11-18

### Changed

- The `create_upload` title is `Upload identity picture`. The summary is `Prepare an upload for this identity's picture.` MCP 0.36.3 and later show a documented action title as written, so the shown title is `Upload identity picture`. The action name stays `create_upload`.

### Upgrade notes

Pin `v0.6.2`. There is no identity migration. The route, inputs, and action name stay the same. Hosts that show MCP or OpenAPI docs pick up the new title and summary. No host code change is required.

## [0.6.1] - 2026-11-17

### Added

- Expose Attachable `create_upload` on identities. `POST /identities/:id/actions/create_upload` returns `signed_blob_id`, `upload.url`, and `upload.headers`. PUT the file to that URL, then call `identity_set_image`. The MCP title is `Identity - Create upload`.

### Changed

- Rewrite the OpenAPI and MCP copy for `identity_set_image` and `identity_remove_image`. The action title is `Set image` or `Remove image`. MCP prefixes the recordable label, so the shown title is `Identity - Set image` or `Identity - Remove image`.
- Describe `signed_blob_id`, the identity recording id, the returned identity JSON, edit access, trash, the one-image limit, `image/*`, and the 10 MB limit. Set image says to call `create_upload` on this identity, PUT the bytes, then pass `signed_blob_id`.
- Group Identity API operations under the Identity docs tag.

### Upgrade notes

Pin `v0.6.1`. There is no identity migration. `identity_set_image` still takes `signed_blob_id`. Identities now also expose `create_upload`. `attach` and `import_attachment` stay off. Hosts that show MCP or OpenAPI docs pick up the new tool, titles, descriptions, and the Identity tag. No host code change is required.

## [0.6.0] - 2026-11-15

### Changed

- Require Recording Studio `>= 7.0`, `< 8.0`.
- An identity image is a single child under the identity (`recording_studio_identity.image`). A parent that allows one identity registers that parent (`recording_studio_identity.identity.<Type>`). Recording Studio locks the parent and raises `RecordingStudio::SlotTaken`. A second identity is still `IdentityAlreadyExists`. A second image is still `ImageRejected` with "An identity can have only one image". Replacing an image revises the current image recording. The image stays trashable so remove, and trash of the identity, still trash the attachment.
- Create roots with `RecordingStudio.create_root_recording!`. `root_recording_for` only finds an existing root and returns nil when there is none.
- Development and dummy apps pin Recording Studio `v7.0.0`, Accessible `v0.43.1`, Attachable `v0.26.0`, Trashable `v0.16.1`, Admin `v2.16.0`, API `v0.23.4`, Logs `v0.7.5`, Moveable `v4.2.0`, Root Switchable `v0.15.1`, and FlatPack `v0.1.376`. Metrics `v0.8.0`, Cache `v0.6.3`, and Icons `v0.2.1` stay on their current releases.
- The dummy no longer defines `Recording.recording_studio_trashable_kept_sql`. Accessible 0.43, API 0.23.4, and Admin 2.16 do not call it.

### Upgrade notes

Pin `v0.6.0`. There is no identity migration. The image and a one-identity parent are pairwise slots, so they are not in the `recording_studio:single_child_index` partial index. Do not run that generator for this gem.

Hosts need Recording Studio `>= 7.0`, `< 8.0`. Create roots with `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` returns nil until that create. `config.authorize_write` must allow the create when `root_recording` is nil.

Companions that resolve with core 7 here: Accessible `v0.43.1`, Trashable `v0.16.1`, Attachable `v0.26.0`, API `v0.23.4`, and Admin `v2.16.0`. Attachable 0.26 needs FlatPack `>= 0.1.371`. This repo pins FlatPack `v0.1.376`.

Drop a host copy of the `recording_studio_trashable_kept_sql` alias if it only existed for API 0.23 or Admin 2.13. Those releases no longer call it.

A second image is rejected. Replace the file on the existing image recording. Trashing an image does not free the slot. `:one` still raises `IdentityAlreadyExists` when the slot is taken, including when the occupant is trashed.

Identity enables Trashable on the attachment type so remove and cascade can trash the image. That is `RecordingStudio.enable_capability`, not an include of Trashable on every reload.

## [0.5.2] - 2026-11-14

### Changed

- Live identity lists, lookups, image reads, and the identity screens use `RecordingStudio::Recording.kept`. `include_trashed: true` still reads the unfiltered relation, so a trashed identity keeps a `:one` slot until it is purged.
- Require Recording Studio `>= 6.14.0`, Trashable `>= 0.16.0`, and Accessible `>= 0.42.0`. Development Gemfiles pin `v6.14.0`, `v0.16.0`, and `v0.42.0`.

### Upgrade notes

Pin `v0.5.2`. There is no identity migration. Hosts need Recording Studio `>= 6.14.0`, Trashable `>= 0.16.0`, and Accessible `>= 0.42.0`. Follow Recording Studio 6.14 for the events `root_recording_id` column. The dummy app copies that migration so it can write events on 6.14.

`Recording.kept` applies every registered recording filter, not only trash. Restore, the in-trash screen, and the edit guard treat a recording that is missing from `Recording.kept` as trashed. Core has no loaded-record predicate, so those checks ask `Recording.kept.exists?`.

API 0.23 and Admin 2.13 still call `Recording.recording_studio_trashable_kept_sql`, which Trashable 0.16 removed. Accessible 0.42 does not. The dummy defines that method as `RecordingStudio.kept_sql` until API and Admin move. A host on those API or Admin releases needs the same alias.

## [0.5.1] - 2026-11-14

### Upgrade notes

The category screen renders FlatPack radio cards. That needs FlatPack `>= 0.1.362` (GitHub tag `v0.1.362`, not a RubyGems release). Pin that tag in the host Gemfile. Hosts that scan FlatPack components for Tailwind need one CSS rebuild so the card grid and selected-card classes are present. Do not rerun the FlatPack install generator. There is no identity migration.

Radios stay `name="kind"`, required, and unselected until someone picks a category. An unknown `kind` still shows the danger alert and does not check a radio. The page heading, back link, and full-width Continue button are unchanged. The group legend repeats the creation title for screen readers.

### Changed

- Replace the hand-rolled category radios with `FlatPack::RadioGroup::Component` (`variant: :cards`, `align: :start`, `columns: 2`, `hide_label: true`).
- Pin development and dummy FlatPack to `v0.1.362` and raise the gemspec floor to `>= 0.1.362`.

## [0.5.0] - 2026-11-12

### Added

- Identity index, show, create, and update on Recording Studio API, with custom handlers that call `RecordingStudioIdentity.identities`, `.find`, `.create`, and `.update`.
- `identity_set_image` and `identity_remove_image` API capability actions (`:edit`), the same writes as the identity screens. They sit on Identity's `:identity_image` capability, not attachable, so other Attachable types do not get them.
- Dummy mounts Recording Studio API so hosts and MCP adapters can use the same Accessible-gated surface.

### Upgrade notes

Pin `v0.5.0`. There is no identity migration. Hosts that already have Recording Studio API get identities when this gem loads. Install and mount API (and MCP, if you use it) as those gems document. Trash, restore, attach, import image, and hard destroy stay off this resource. Index paginates. `kind` is required on create and cannot change on update. Image writes use `identity_set_image` and `identity_remove_image`. Recording Studio API 0.21.3 requires a member capability, so those actions use `:identity_image` on Identity. Identity still enables `:attachable` for the image files.

Dummy and development apps pin Recording Studio API `v0.21.3`, with Admin `v2.12.0`, Logs `v0.7.3`, Moveable `v4.1.0`, and Icons `v0.2.0` so Bundler can resolve and boot the API gem.

## [0.4.2] - 2026-11-05

### Upgrade notes

Recording Studio Identity 0.4.2 keeps the gemspec floors at Recording Studio `>= 6.1.0`, Accessible `>= 0.22.0`, Attachable `>= 0.22.0`, Trashable `>= 0.12.0`, and FlatPack `>= 0.1.320`. Public `RecordingStudio::Hooks` on configuration is unchanged. Hosts should refresh development pins to Recording Studio `v6.3.0`, FlatPack `v0.1.341`, Accessible `v0.24.1`, Trashable `v0.12.2`, Metrics `v0.7.2`, Cache `v0.6.2`, and Root Switchable `v0.11.5`, then lock Rails `8.1.4.1` with rack `>= 3.2.8`, nokogiri `>= 1.19.5`, loofah `>= 2.25.3`, and rails-html-sanitizer `>= 1.7.2`. Accessible `0.24.1` and Root Switchable `0.11.5` already allow those floors, so the dummy Gemfile no longer widens gemspecs at Bundler load.

`config.layout` is still registered through `Layout.accept`. Leave it `nil` for Recording Studio's default layout. Identity cards render FlatPack `Card` (`background`, `border`, `shadow`). Save and Cancel on add and edit sit in a FlatPack `ButtonGroup` with `collapse: :menu`. Category radio tiles on choose are unchanged.

Dummy Sign out uses FlatPack Button `href:` so the control is a Turbo DELETE link, not a dead `<button url>`. Engine `TrashButton url:` is unchanged.

The leftover template documentation directory and `MIGRATION_NOTES.md` are gone. They were leftover template files, not product docs.

### Changed

- Pin the dummy and development Gemfiles to Recording Studio 6.3.0 and the current Accessible, Trashable, Metrics, Cache, Root Switchable, and FlatPack tags.
- Lock Rails 8.1.4.1 and the audited rack, nokogiri, loofah, and rails-html-sanitizer floors in both lockfiles.
- Render identity cards with FlatPack Card and wrap Save and Cancel in a collapsing ButtonGroup.
- Drop the Bundler gemspec-widen shim now that Accessible 0.24.1 and Root Switchable 0.11.5 resolve against Recording Studio 6.3.0 and Trashable 0.12.2.
- Remove leftover template documentation and `MIGRATION_NOTES.md`.
- Dummy Sign out uses FlatPack Button `href:` so the control is a Turbo DELETE link, not a dead `<button url>`. Engine `TrashButton url:` is unchanged.

## [0.4.1] - 2026-10-29

### Changed

- Replace leftover GemTemplate names in Copilot and agent instructions with Recording Studio Identity.
- Rename the gemspec Recording Studio pin test so the method name matches `>= 6.1.0`.

## [0.4.0] - 2026-10-27

### Upgrade notes

Recording Studio Identity 0.4.0 requires Recording Studio `>= 6.1.0`. The `< 5` cap is gone. FlatPack stays `>= 0.1.320`. Accessible is `>= 0.22.0`, Attachable is `>= 0.22.0`, and Trashable is `>= 0.12.0`. ViewComponent stays on `>= 4.14, < 5` through FlatPack. No database migration runs for 0.3.0 to 0.4.0.

`RecordingStudio::UsesDefaultLayout`, `layout "recording_studio/default_layout"`, and `recording_studio_page_nav` are gone. Set `config.layout` to `nil` for the Recording Studio default layout, `false` for no layout, a layout name, or a callable that takes `controller:`. Controllers read that setting with `recording_studio_layout`.

Page headings are `content_for :title` and `content_for :subtitle`. The default layout renders one page title from those slots. Do not also render `FlatPack::PageTitle::Component` for the same heading. Back and close use `flat_pack_page_nav`. The index add button stays a default-style button in `recording_studio_page_nav_right`, not the page registry.

The add and edit form is a two-column grid from the `md` breakpoint. The image, name, website, about, Save, and Cancel sit in column 1. The image uploader has no visible Image label. Its file input keeps an accessible name from the image alt text, or from FlatPack's choose label when the image is new. Cancel is a default-style button. Edit puts delete in the layout top-right slot as FlatPack's trash button, with `expand: :left`.

Accessible 0.22.0 still declares Trashable `~> 0.10`, and root switchable 0.10.0, metrics 0.6.1, and cache 0.5.1 still declare Recording Studio 4.x. This repository widens those gemspec floors before Bundler resolves, so the dummy app can run Recording Studio 6.1.0 with Trashable 0.12.0. A host Gemfile that pins the same tags needs the same widen, or newer tags that already allow these versions.

### Changed

- Depend on Recording Studio 6.1.0 and the current Accessible, Attachable, and Trashable releases.
- Resolve the page layout from `config.layout` instead of a hardcoded default layout.
- Render one heading from `content_for :title` and `content_for :subtitle`. Back and close use `flat_pack_page_nav`. The add button stays in the layout top-right slot.
- Place the image, name, website, about, Save, and Cancel in column 1 of the add and edit form. Omit the visible Image label. Use a default-style Cancel button.
- Move edit's delete action to the layout top-right slot as FlatPack's trash button, expanding left.

## [0.3.0] - 2026-10-26

### Upgrade notes

This version replaces the addon template with Recording Studio Identity. Hosts that mounted the template should mount `RecordingStudioIdentity::Engine` and delete the example capability. Install the identity migration and Active Storage before uploading images. Existing template page tables are not reused.

Add and edit screens list name, website, description, then image. The image control is FlatPack's image input, which needs FlatPack `>= 0.1.320` and Recording Studio `>= 4.7.1` (the default layout that matches this page nav). Hosts that scan FlatPack for Tailwind need one CSS rebuild so the image input classes are present. Choosing a file still direct-uploads a signed blob, and Save stores it. Clearing a saved image and saving removes it. `DELETE` on the image path still removes it immediately. FlatPack cards no longer take `style:`. A host that mounts root switchable with this FlatPack needs root switchable `0.10.0` and metrics `>= 0.3.1`, and a Tailwind source for that gem's components.

Default field labels are Name, About, Image, and Website. A host `fields` map still replaces any of those labels.

`config.label` and `config.plural_label` rename the identity on screen. Leave them unset and the screens still say Identity and Identities. Set both when a host wants another name. The details and edit form is two columns from the `md` breakpoint, with the image in the first column and name, website, and about in the second. Narrow screens stack the image above the fields.

The category screen shows the creation title and a full-width Continue button with space above the cards. It does not render `creation.description`. That value remains on `config.creation` for hosts that read it. The index add action is a default-style button in the layout top-right slot (`recording_studio_page_nav_right`), shown only when create is allowed.

Moving Recording Studio Company records onto identities is a separate migration. It is not run by this release. It has to copy recording references, revision history, images, and parent relationships, and Press Kits has to be pointed at the new recordings.

### Changed

- Add and edit forms show name, website, description, then FlatPack's image input. Choosing a file direct-uploads a signed blob that Save stores. Clearing a saved image and saving removes it. From the `md` breakpoint those screens use two columns. The image is the first column. Name, website, and about are the second.
- Default and demo field labels are Name, About, Image, and Website.
- Screen headings, buttons, empty states, flashes, and trash and restore copy use `config.label` and `config.plural_label`. The defaults remain Identity and Identities.
- The category screen omits `creation.description`. Continue spans the form, with space above the category cards.
- The index add action is a default-style button in the layout top-right slot.

### Added

- `RecordingStudioIdentity::Identity`, a non-root recordable with name, kind, description, website URL, and one optional image.
- Parent capability `RecordingStudio::Capabilities::Identities.to(allow: :one)` and `allow: :many`, including the trashed-slot rule for `:one`.
- `RecordingStudioIdentity.configure` for categories and creation copy.
- Public create, read, update, image, and authorization methods that return recordings.
- FlatPack creation and management screens, plus image, card, and display-name helpers.
- Dummy examples for one identity, many identities, a nested project, and configurable field labels.

## [0.2.10] and earlier

Earlier tags belonged to the addon template this repository was renamed from. See the git history of that template for those notes.
