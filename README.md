# Recording Studio Identity

Recording Studio Identity stores public identities under any recording that opts in. A person, company, brand, or organisation is a `RecordingStudio::Recording`. The permanent id is that recording id. Revisions replace the `RecordingStudioIdentity::Identity` snapshot and keep the same recording.

The gem does not represent a user account, a workspace, or a login. It does not depend on Recording Studio Company, and it does not migrate Company records.

Source and changelog: `https://github.com/bowerbird-app/RecordingStudio_identity`.

## What an identity is

`RecordingStudioIdentity::Identity` is a non-root recordable.

```ruby
recording_studio_recordable label: "Identity", plural_label: "Identities", root: false
```

Parents opt in with the identities capability. The identity does not declare a fixed parent list. Recording Studio registers each parent type that calls `Identities.to`.

Fields:

| Field | Required | Limit | Notes |
| --- | --- | --- | --- |
| `name` | yes | 200 | Whitespace is collapsed to nil when blank |
| `kind` | yes | category key | A new kind must be a configured category. The stored kind can stay |
| `description` | no | 5000 | Omitted from the detail page when blank |
| `website_url` | no | 2048 | HTTP or HTTPS with a host |
| image | no | 10 MB | One picture in the `image` slot |
| background | no | 10 MB | One cover in the `background` slot |

`kind` is stored lowercase. Create rejects a kind that is not configured. Update accepts a new kind only when that category is configured. Omitting `kind`, or sending the stored kind, still saves when that category was removed. Existing identities stay editable.

`website_href` returns the stored URL only when it is an HTTP or HTTPS URI with a host. The gem does not add a scheme for you.

Trashable is enabled. Duplicatable and Orderable are not.

## Parent capability

```ruby
include RecordingStudio::Capabilities::Identities.to(allow: :one)
include RecordingStudio::Capabilities::Identities.to(allow: :many)
include RecordingStudio::Capabilities::Identities.to(allow: :one, trashable: false)
```

`allow:` is required. Any other value raises `RecordingStudioIdentity::ConfigurationError` with the text `allow: :one or allow: :many`.

`trashable:` defaults to `true`, which keeps today's behaviour. `false` stops identities on that parent from being trashed. Edit hides the trash button. A delete request flashes and leaves the identity in place. `RecordingStudioIdentity.can?(:trash, identity, actor:)` is false, and `recording_studio_trashable_trash!` raises `RecordingStudioIdentity::NotTrashable`. Editing still works. An identity that is already in the trash can still be restored. Any other value raises `ConfigurationError` with the text `trashable: must be true or false`. The option is per parent type. It is not a global `config` flag, because parent rules already live on `Identities.to`.

`:one` allows a single identity. A trashed identity still occupies that slot until it is purged. A second create raises `RecordingStudioIdentity::IdentityAlreadyExists`. `:many` lists every live identity in name order.

Shared roots cannot hold identities. A parent that allows one identity is a single child under that parent. The image is a single child under the identity. Recording Studio locks that parent and raises `RecordingStudio::SlotTaken` when the slot is taken. A second identity becomes `IdentityAlreadyExists`. A second image becomes `ImageRejected` with "An identity can have only one image". Replace an image by revising the current image recording. Trashing does not free either slot.

## Configuration

```ruby
RecordingStudioIdentity.configure do |config|
  config.label = "Press profile"
  config.plural_label = "Press profiles"

  config.types = {
    person: {
      label: "Person",
      description: "Creators, influencers and individuals",
      icon: "user",
      fields: {
        name: "Name",
        description: "About",
        image: "Image",
        website_url: "Website"
      }
    }
  }

  config.creation = {
    title: "Who is this press profile for?",
    description: "Choose the type of press profile you'd like to create.",
    continue_label: "Continue"
  }
end
```

`config.label` and `config.plural_label` are the singular and plural names on screen. Headings, buttons, empty states, flashes, and trash and restore copy use them. Leave both unset to keep Identity and Identities. Those defaults come from `config/locales/en.yml`, so a locale can rename them too. Set both together. `label` is the heading form (`Press profile`, `+ Press profile`). Sentences lowercase the first letter (`Add press profile`, `No press profiles yet`).

Sentences that need an article include it for the default word identity (`An %{term}`). The gem does not insert "a" or "an" for you. A host that renames the term overrides those sentences in its own locale file. `RecordingStudio.recordable_type_label` for an identity returns this terminology label. The recordable declaration still stores Identity and Identities, because Recording Studio requires those strings on the type.

`config.types` is a map of category key to label, description, icon, and field labels. Keys are normalized to lowercase. Duplicate normalized keys are rejected. Unknown options and unknown field names are rejected. Field labels change presentation only. Every category uses the same model. The default labels are Name, About, Image, and Website. They are read from the locale when the screen renders, so a host translation of `fields.website_url` applies when `config.types` leaves that field unset. A string set in `config.types` wins. The website validation names the attribute Website.

Icons accept the Heroicon names used by FlatPack. `user-round`, `building-2`, and `users` are accepted as aliases.

When `config.types` is omitted, the gem uses person, company, brand, and organisation. Their names and descriptions are read from the locale. There is no Featured In default.

`config.creation` still accepts a title, description, and continue label. Blank values fall back to `config/locales/en.yml`. Set `description` to a blank string and the config object omits it. The category screen shows the title and the continue label. It does not render the description.

`config.allow_identity_deletion` defaults to true. Edit shows the trash button when the parent also allows trash, and `DELETE /identities/:id` moves that identity to the trash. Set it to false and the button is not rendered. The same delete request is forbidden, and the identity stays where it is. `trashable: false` on a parent still hides the button and flashes instead of trashing, while this setting stays true.

`config.edit_in_modal` defaults to false. The identity show page then opens Edit as a full page. Set it to true and that Edit button opens the edit modal instead. Direct visits to the edit URL still render the full page.

```ruby
config.edit_in_modal = true
```

```ruby
config.allow_identity_deletion = false
```

`config.allow_return_to` is an optional callable for the create and edit screens. Pass `return_to` when you send someone through those screens and want them back on a host page, for example an onboarding step. The gem keeps the path when it is a relative path on this host: it starts with a single `/`, it is not protocol-relative (`//`), and it has no scheme. A backslash, an encoded slash in that first position, whitespace, and control characters are ignored too. A query string may contain a URL. Anything else is dropped, and create or update opens the identity page. When the callable is set, it receives that already-safe path. Return false to drop it. The callable cannot turn an unsafe value into a redirect. Leave it unset to allow every safe path.

```ruby
config.allow_return_to = ->(path) { path.start_with?("/onboarding") }
```

## Picture access

`image_url` is Attachable's file route. Attachable checks `:view` on that route. Leave `config.image_view_policy` unset and that check stays Accessible's role check. An anonymous visitor is denied and sent to the root path. A signed-in member with view access still gets the file.

Set `config.image_view_policy` to a class or callable. Identity passes that object to Attachable as `authorize_with`. Attachable calls it for each picture action. The arguments are `action:`, `actor:`, `recording:`, and `role:`. `recording` is the identity. `action` is `:view` for the inline file and the preview, and `:download` for the download route. Upload, revise, remove, and restore are the other actions. Return true to allow the action. Return false to deny it. Identity reads the setting when Attachable authorizes, so an initializer can assign the class after Identity has loaded. Identity does not allow or deny the request itself.

```ruby
class PublicIdentityImage
  def self.call(action:, actor:, recording:, role:)
    return true if action.to_sym == :view && public_press_center?(recording)

    RecordingStudioAccessible::Authorization.allowed?(actor: actor, recording: recording, role: role)
  end

  def self.public_press_center?(recording)
    # True when this identity's press center is public.
    false
  end
end

RecordingStudioIdentity.configure do |config|
  config.image_view_policy = PublicIdentityImage
end
```

The example allows anonymous `:view` when the host says the press center is public. Every other action stays on Accessible, including a signed-in member opening a private picture.

## Public Ruby API

Reads do not authorize. Writes require Accessible `:edit` on the parent or identity, and `RecordingStudio.record!` still runs the host `authorize_write` hook.

```ruby
recording = RecordingStudioIdentity.create(
  parent_recording,
  actor: current_user,
  kind: "person",
  name: "Ada Lovelace",
  description: "Mathematician",
  website_url: "https://example.com",
  idempotency_key: "optional-retry-key",
  signed_blob_id: blob.signed_id
)
```

`create` returns a `RecordingStudio::Recording`. The same parent and `idempotency_key` return that recording again, including after it is trashed. A second create on a full `:one` parent raises `IdentityAlreadyExists` instead of returning the first recording.

```ruby
RecordingStudioIdentity.identity(parent_recording) # Recording or nil; raises on :many
RecordingStudioIdentity.identities(parent_recording, include_trashed: false)
RecordingStudioIdentity.find(recording_id)
RecordingStudioIdentity.update(identity_recording, actor:, name:, kind:, description:, website_url:)
```

`update` uses `revise`. The recording id stays the same. An update that does not change name, kind, description, or website URL does not write a revision. A new kind must be a configured category. Omitting `kind`, or sending the stored kind, still saves when that category was removed.

Live lists and lookups call `RecordingStudio::Recording.kept`. `include_trashed: true` reads the unfiltered children, so a trashed identity still fills a `:one` slot until it is purged. `:many` lists the kept identities in name order.

### JSON API and MCP

When Recording Studio API is loaded, this gem registers `RecordingStudioIdentity::Identity` on each configured API, including public and operations. MCP hosts that wrap those APIs get the same actions as named tools: `list_workspaces`, `show_workspace`, `create_workspace`, `update_workspace`, `workspace_create_upload`, `workspace_set_image`, `workspace_remove_image`, `workspace_set_background_image`, and `workspace_remove_background_image`. Workspace and press center identities share that set. Tell them apart by `parent_id`. Default API create is not used, because it would skip `RecordingStudioIdentity.create`. A one-slot parent (`allow: :one`, for example a press center) that already has an identity refuses a second create. A parent that allows many (`allow: :many`, for example Agency or Project) can hold several. The JSON action stays `create_upload`. There is no delete tool. `kind` can change to a configured category on update. Hosts must add Identity to `list_parent_id_types` for `list_workspaces` to advertise `parent_id`.

`show_current_workspace` and `update_current_workspace` read and update the one identity on the root this API client is signed in to. They take no `id` and no `parent_id`. A root with no identity is an error. A root that allows many workspaces (`allow: :many`) is an error on these tools. Workspaces on such a root are read and updated by id where the host offers it. Update takes `name`, `kind`, `description`, and `website_url` at the root of the input. A new kind must be a configured category. The stored kind can stay when that category was removed. `McpCopy.tool_names` includes both names. JSON endpoints stay `show_current_identity` and `update_current_identity`.

Recording Studio MCP has no per-tool tag on a named operation. These two tools are endpoints, and MCP groups an endpoint by its OpenAPI tags. Identity type docs and the current-root tools share the Workspace group. Set `current_identity_tag` before docs are rendered when a host wants the current-root tools in another group:

```ruby
RecordingStudioIdentity.configure do |config|
  config.current_identity_tag = "Press"
end
```

Hosts that mount Recording Studio MCP include the identity tool names on each named server:

```ruby
RecordingStudioMcp.register_server(:public, api: :public) do
  include_tools(*RecordingStudioIdentity::McpCopy.tool_names(api: :public))
end

RecordingStudioMcp.register_server(:operations, api: :operations, allow_sensitive: true) do
  include_tools(*RecordingStudioIdentity::McpCopy.tool_names(api: :operations))
end
```

| Verb | Path | Accessible role |
|---|---|---|
| GET | `/recording_studio_api/api/v1/current_identity` | `:view` on the client's root |
| PATCH | `/recording_studio_api/api/v1/current_identity` | `:edit` on the client's root |
| GET | `/recording_studio_api/api/v1/identities?parent_id=` | `:view` on the parent |
| GET | `/recording_studio_api/api/v1/identities/:id` | `:view` on the identity |
| POST | `/recording_studio_api/api/v1/identities` | `:edit` on the parent |
| PATCH | `/recording_studio_api/api/v1/identities/:id` | `:edit` on the identity |
| POST | `/recording_studio_api/api/v1/identities/:id/actions/create_upload` | `:edit` on the identity |
| POST | `/recording_studio_api/api/v1/identities/:id/actions/identity_set_image` | `:edit` on the identity |
| POST | `/recording_studio_api/api/v1/identities/:id/actions/identity_remove_image` | `:edit` on the identity |
| POST | `/recording_studio_api/api/v1/identities/:id/actions/identity_set_background_image` | `:edit` on the identity |
| POST | `/recording_studio_api/api/v1/identities/:id/actions/identity_remove_background_image` | `:edit` on the identity |

`parent_id` is required for index and create. Index paginates with `limit` and `pagination_token`. Writes send `name`, `kind`, `description`, and `website_url` at the root of the body. `kind` is required on create and must be a configured category. Update accepts `kind`. A new kind must be a configured category. The stored kind can stay when that category was removed.

`create_upload` prepares a direct upload for that identity. `slot` is optional and defaults to `image`, so an existing client that omits it and then calls set image still works. Send `slot` `background` for the cover. Send `filename`, `byte_size`, `checksum`, and `content_type` for a direct upload, or `data` with `filename`, or `file`. Send `rights_confirmed` true only after the user confirms they have the right to upload. It returns `signed_blob_id`, `upload.url`, `upload.headers`, and `expires_at`. PUT the file bytes to `upload.url` with `upload.headers`, then call `workspace_set_image` or `workspace_set_background_image` with `signed_blob_id`. The JSON actions stay `identity_set_image` and `identity_set_background_image`. The upload URL and the signed id expire. The default lifetime is 5 minutes. The signed id only works for this identity, the same actor, and the slot it was issued for. Allowed files are `image/*`, up to 10 MB. A signed id from another recording, another actor, or another slot is rejected. `attach` and `import_attachment` stay off.

Picture and cover actions need edit access, reject a trashed identity, and return the same identity JSON as show. `image_url` is the picture URL, or null when there is no picture or that picture is trashed. `background_image_url` is the cover URL, or null on the same terms. The URL uses Attachable's configured URL mode. This gem does not pass `mode: :direct`. Each slot holds one file. Replacing revises that attachment. `identity_remove_image` and `identity_remove_background_image` with no file, or with a file that is already trashed, succeed and change nothing. Those actions use Identity's `:identity_image` capability, not attachable. Trash, restore, attach, import image, and hard destroy stay off this resource. `POST /identities/:id/actions/trashable_trash` and `DELETE /identities/:id` are refused, and the identity is not trashed. A direct `recording_studio_trashable_trash!` on an opted-out identity raises `NotTrashable`. The Identity docs tag groups these actions with the other identity operations.

Install Recording Studio API in the host if you want the JSON surface:

```sh
bin/rails generate recording_studio_api:install
bin/rails generate recording_studio_api:migrations
bin/rails db:migrate
```

Turn on `:api_access_point` on roots that should hold API clients, and add `RecordingStudioApi::ApiClient` to `access_actor_types`. Recording Studio MCP 0.45.2 named tools need the include above. When Site Settings is loaded, add `RecordingStudioSiteSettings::SiteSetting` to `config.recordable_types`.

```ruby
RecordingStudioIdentity.categories
RecordingStudioIdentity.category("person")
RecordingStudioIdentity.category_for(identity_recording)
RecordingStudioIdentity.creation
RecordingStudioIdentity.display_name(identity_recording)
RecordingStudioIdentity.image(identity_recording)
RecordingStudioIdentity.set_image(identity_recording, signed_blob_id:, actor:)
RecordingStudioIdentity.remove_image(identity_recording, actor:)
RecordingStudioIdentity.background_image(identity_recording)
RecordingStudioIdentity.set_background_image(identity_recording, signed_blob_id:, actor:)
RecordingStudioIdentity.remove_background_image(identity_recording, actor:)
RecordingStudioIdentity.can?(:view, recording, actor:)
```

`can?` accepts `:view`, `:create`, `:update`, `:trash`, and `:restore`. `:trash` is false when the parent set `trashable: false`.

Trash and restore use Trashable on the recording. There is no second wrapper. When the parent opted out, trash raises `NotTrashable` before Trashable writes, so a direct call cannot bypass the screen.

```ruby
identity_recording.recording_studio_trashable_trash!(actor:)
identity_recording.recording_studio_trashable_restore!(actor:)
RecordingStudioIdentity.trashable?(identity_recording)
```

Picture and cover bytes go through Attachable slots (`RecordAttachmentUpload`, `ReplaceAttachmentFile`, `RemoveAttachment`) with `slot` `image` or `background`. Content types must be images and the file must be at most 10 MB. Each slot holds one file. A trashed file does not occupy its slot. Both stay trashable when the identity is not. Removing one still trashes that attachment.

## Creation and management UI

Routes are mounted with the engine. The default path is `/recording_studio_identity`.

1. Category screen. Each configured category is a FlatPack radio card (`variant: :cards`): the icon sits on the left, and the label and description are left-aligned. From the `sm` breakpoint the cards are two columns. The group legend is the creation title, for screen readers, because the page heading already shows it. Nothing is selected until someone picks a category. The heading and continue label come from `config.creation`. The screen does not show `creation.description`. Continue is full width, with space above it. Nothing is recorded on this step.
2. Details screen. From the `md` breakpoint the fields are a two-column grid. The image, name, website, and about sit in column 1. Name is the first text field. The image uploader has no visible label. The file input keeps an accessible name. The form is multipart. Save and Cancel are separate buttons under the fields. Save starts as Flatpack's default button and becomes the primary button after a field changes (`flat-pack--unsaved-changes`). Cancel is a secondary button. Field labels come from that category.

One configured category skips the category screen. Zero categories render an alert that tells the host to add a category. The create form keeps kind in a hidden field. Edit shows a Flatpack type select of the configured categories. The select stays off when there are no categories, and when the only configured category is already the stored kind. A stored kind that is no longer configured stays in the select. A failed save labels the fields from the submitted kind.

Pass `return_to` on new, create, edit, and update to come back to a host page after a successful save.

```text
/recording_studio_identity/recordings/:recording_id/identities/new?return_to=/onboarding/next
/recording_studio_identity/identities/:id/edit?return_to=/onboarding/next
```

The category screen keeps the path in a hidden field, and Continue posts it on to the details form. The details and edit forms keep the same hidden field, including when save fails validation and the form renders again. Cancel and the back link use that path. A missing or ignored `return_to` leaves the previous links: back and cancel return to the identity list or the identity page, and a successful save opens the identity page. Flatpack also draws its page-nav close control to a safe `return_to`. An image that is rejected before the identity exists renders the details form again, with `return_to` still on the form. An image rejected on update renders the edit form the same way.

`:many` index lists live identities and an add action. Trashable's screens manage trashed identities. The add action is a default-style button in the layout top-right slot, and it is shown only when create is allowed. `:one` index shows the identity, or that same add action when the slot is empty. A trashed identity offers restore and still occupies the slot. Show hides blank description and website. When update is allowed, Edit is in the top-right slot of the top nav. The edit form uses that same column, the category labels, and the type select. Name is above Type. When `config.allow_identity_deletion` is true and the parent allows trash, edit shows the trash button on the right of Save and Cancel. Show has no trash button. Set `config.allow_identity_deletion` to false and the button stays off, and delete is forbidden. The picture control is FlatPack's image input, named `identity[image]`, on a multipart form. The cover control is a second image input, named `identity[background_image]`, with the label Background. The show page is one Flatpack card in a two-column grid (`FlatPack::Grid` `cols: 2`). From the `md` breakpoint the card is one column. Below that it is the full width. The card uses `shadow: :md` and `body_align: :center`. The cover runs across the top, and the picture is a circle avatar centered on the bottom edge of the cover. The body uses padding `:md` on each side, and a stack (`gap: :sm`) for the name, type, description, and website. There is no page heading above it. Back and Edit stay in the top bar. A missing cover is the card's empty fill. A missing picture is the avatar initials. Save posts the file with the other identity fields, and the controller permits that file with the identity params. The form does not render `image[signed_blob_id]`. That hidden field used to be posted empty on every save. Rails filters the value, so a log shows the key without showing that it is blank. `FlatPack::ImageInput` does not emit `flat-pack:file-input:change`, so Attachable's direct-upload controller never receives the file and never calls `/rails/active_storage/direct_uploads`. A blank signed blob is not an upload. A signed blob that does not resolve, or a file the server rejects, renders the form again with the error. A signed blob posted by another client is still stored. Clearing a saved image and saving removes it. `DELETE` on the image path still removes it immediately. The visible name of an identity follows `config.label` and `config.plural_label`.

Avatar previews are Attachable variants (`square_med` on the form, `square_small` for the smaller display sizes). Those requests process the file with Active Storage. When `config.active_storage.variant_processor` is unset and the bundle includes `ruby-vips` and `image_processing`, this gem selects `:vips` before Active Storage boots. Rails would otherwise default to mini_magick. A host that does not install that gem ends up with no transformer, and the preview responds with `NoMethodError`. The host still needs libvips installed. A host that sets `config.active_storage.variant_processor` keeps that setting. featured_in already installs libvips, `ruby-vips`, and `image_processing`, and does not set the processor.

## Display components

These helpers are for other gems. They do not generate host routes.

```erb
<%= recording_studio_identity_image(identity, size: :lg, shape: :circle) %>
<%= recording_studio_identity_card(identity, description: true, website: true) %>
<%= recording_studio_identity_display_name(identity) %>
```

Sizes follow FlatPack Avatar (`xs`, `sm`, `md`, `lg`, `xl`, `2xl`). Shapes are `circle`, `rounded`, and `square`. A missing image falls back to initials. The card shows the image, name, and the optional description and website.

## Show and edit in a modal

A host can open the identity show screen or the edit screen in a Flatpack navigable modal. Point `src` at the existing show or edit path. Flatpack requests that path with `Turbo-Frame` set to `<modal id>-screen`. The screen comes back in that frame, without the page title or the page back nav. A normal visit still renders the full page.

```erb
<%= recording_studio_identity_show_modal_button(identity, text: "Show") %>
<%= recording_studio_identity_edit_modal_button(identity, text: "Edit") %>
<%= recording_studio_identity_show_modal(identity) %>
<%= recording_studio_identity_edit_modal(identity) %>
```

The default modal ids are `identity-show-<id>` and `identity-edit-<id>`. Pass `id:` when a page needs another id. Size defaults to `:lg`. Inside the show modal, the header Edit button says Edit and pushes the edit screen onto the same modal. The identity card fills that modal. The full-page show card stays in the two-column grid. Flatpack requires a screen title, so the show modal keeps the identity name as that title. Cancel on that edit screen goes back. Cancel on an edit modal opened on its own closes the modal. Save closes the modal, shows a saved toast, and refreshes the page behind it. When `return_to` is present, save visits that path instead. Trash closes the modal and visits the identity list. A blank name or a rejected image stays on the edit screen with the error. A missing or forbidden identity, and a trashed identity opened for edit, stay inside the modal screen.

Pin Turbo and the visit stream so save and trash can move the page behind the modal:

```ruby
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "recording_studio_identity/modal_stream", to: "recording_studio_identity/modal_stream.js"
```

```javascript
import "@hotwired/turbo-rails"
import "recording_studio_identity/modal_stream"
```

## Authorization and other capabilities

Accessible decides who can view and edit. Create is authorized on the parent. The identity recordable does not enable Accessible itself. Access walks the parent chain to the root.

Attachable stores the optional picture and cover as slots `image` and `background`. Trashable cascades, so both are trashed and restored with the identity when that identity can be trashed. An identity that cannot be trashed does not take them with it. Each file can still be removed on its own.

State changes go through `RecordingStudio.record!` (which logs the created event) and `revise`. Retries pass `idempotency_key`. The gem uses `RecordingStudio::Hooks` and Attachable services that extend `RecordingStudio::Services::BaseService`. It does not copy those classes.

## Boundaries

An identity is not a user and not a workspace. Do not store `workspace_id` or `owner_id` on the snapshot. Store the recording id.

The gem does not read or write Company records. A future move from Company to Identity has to copy recording references, revision history, images, and parent relationships, and it has to retarget Press Kits. That migration is not included and does not run on install.

## Installation

Pin the gem and its runtime dependencies, then install.

```ruby
gem "recording_studio_identity", github: "bowerbird-app/RecordingStudio_identity"
```

Runtime dependencies are Rails `~> 8.1.0`, Recording Studio `>= 7.0`, `< 8.0`, Accessible `>= 0.42.0`, Attachable `>= 0.46.0`, Trashable `>= 0.16.0`, and FlatPack `>= 0.5.8`, `< 1.0`. Create a root with `RecordingStudio.create_root_recording!`. `root_recording_for` only finds one. The dummy app pins Recording Studio `v7.8.0` (`~> 7.8`), Accessible `v0.58.0` (`~> 0.58`), Attachable `v0.46.0` (`~> 0.46`), Trashable `v1.3.0` (`~> 1.3`), Metrics `v0.10.0` (`~> 0.10`), Cache `v0.8.0` (`~> 0.8`), Root Switchable `v0.17.0` (`~> 0.17`), FlatPack `v0.5.9` (`~> 0.5`), and Recording Studio API `v1.31.0` (`~> 1.31`) (with Admin `v2.20.0` (`~> 2.20`), Logs `v0.9.0` (`~> 0.9`), Moveable `v6.1.0` (`~> 6.1`), Icons `v0.5.0` (`~> 0.5`), MCP `v0.45.2`, Oauth `v0.26.1`, and Site Settings `v0.7.0`). `config.layout` chooses another layout name, `false`, or a callable that takes `controller:`. Page headings use `identity_page_heading`, which stores the raw title and subtitle with `content_for ..., flush: true`. The default layout then escapes them once. A plain `content_for` append escapes first, and the layout escapes again. Back and close use `flat_pack_page_nav`. Show registers Edit with `register_page_nav` when update is allowed. A host that sets `config.layout` renders `page_nav_button_group` so that action appears. Identity cards use FlatPack Card. Save and Cancel are separate Flatpack buttons. Save uses Flatpack unsaved-changes. Cancel is secondary. The trash button, when the identity can be trashed, sits on the right of that row. `config.authorize_write` must allow a root create when `root_recording` is nil.

```bash
bin/rails generate recording_studio_identity:install
bin/rails generate recording_studio_identity:migrations
bin/rails db:migrate
bin/rails active_storage:install
bin/rails db:migrate
```

`recording_studio_identity:install` mounts the engine, adds an initializer, and adds Tailwind sources for the engine and FlatPack. Copy the identity migration into the host. Active Storage tables are required before an image can be uploaded.

Image upload uses Attachable's direct-upload controller. Pin it in the host `config/importmap.rb`:

```ruby
pin "@rails/activestorage", to: "activestorage.esm.js"
pin_all_from RecordingStudioAttachable::Engine.root.join("app/javascript/controllers/recording_studio_attachable"),
  under: "controllers/recording_studio_attachable",
  to: "controllers/recording_studio_attachable",
  preload: false
```

Enable the capability on each parent model, root or not.

```ruby
class Workspace < ApplicationRecord
  recording_studio_recordable label: "Workspace", root: true
  include RecordingStudio::Capabilities::Identities.to(allow: :one, trashable: false)
end
```

Register your own recordable types in the Recording Studio initializer. The engine registers `RecordingStudioIdentity::Identity`.

## Dummy application

The dummy app at `test/dummy` signs in with `admin@admin.com` / `Password`.

- Workspace `Studio Workspace` holds one identity, and that identity cannot be trashed. Agency and project identities still can. The home page opens Sarah Jones in a show modal and an edit modal.
- Agency `Harbour Agency` holds many identities.
- Project `Harbour fit-out` sits under the studio workspace and holds its own identities.
- The agency create screen uses the configured title and continue label, and the category field labels. `creation.description` stays on the config object and is not shown on that screen.
- Recording Studio API is mounted at `/recording_studio_api` for identity JSON and MCP.

## Tests

```bash
bundle exec rake test:rename_verification
bundle exec rake test:all
bundle exec rubocop
bin/bundler-audit
bin/brakeman
bin/importmap audit
```

`rake test:all` runs the gem suite and the dummy app. Identity behaviour is covered against the real Recording Studio, Accessible, Attachable, and Trashable gems.
