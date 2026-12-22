# Upgrade notes

## 0.18.0

Bump to `0.18.0`. Previous is `0.17.0`. There is no migration.

Show and edit stay full pages unless a host opens them in a Flatpack navigable modal. Set `config.edit_in_modal` to true only when the identity show page should open Edit in that modal. Hosts that use the modal helpers pin Turbo and:

```ruby
pin "recording_studio_identity/modal_stream", to: "recording_studio_identity/modal_stream.js"
```

```javascript
import "recording_studio_identity/modal_stream"
```

## 0.17.0

Bump to `0.17.0`. Previous is `0.16.1`. A migration is required.

Hosts need RecordingStudio_attachable `>= 0.46.0` and FlatPack `>= 0.5.8`, `< 1.0`. FlatPack 0.5.8 removes the empty strip under a cover overlap. The identity show card uses padding `:md` on each side of the body.

Run Attachable's slot migration before this gem's backfill. Attachable adds a nullable `slot` string on `recording_studio_attachable_attachments`. This gem then sets `slot` to `image` for attachment children of an identity whose slot is still empty. Rolling back clears `image` and `background` on those same rows.

```sh
bin/rails recording_studio_attachable:install:migrations
bin/rails recording_studio_identity:install:migrations
bin/rails db:migrate
```

`create_upload` slot is optional and defaults to `image`. A cover still sends `background`. A signed blob only works for the slot it was issued for. Nothing breaks for an existing upload client. A trashed picture does not keep the slot, so the next picture is a new attachment. A second picture replaces the current one.

## 0.16.1

Bump to `0.16.1`. Previous is `0.16.0`. There is no migration.

The identity show page puts Edit in the top nav. A host that sets `config.layout` renders `page_nav_button_group` so that action appears. The default layout already renders it.

## 0.16.0

Bump to `0.16.0`. Previous is `0.15.0`. There is no migration.

Hosts need RecordingStudio_api `>= 1.31.0`. Identity response fields are typed on `output_keys`. `details_schema` stays the create and update input, including the kind enum.

## 0.15.0

Bump to `0.15.0`. Previous is `0.14.7`. There is no migration.

Name is above Type on the edit and create forms. `config.allow_identity_deletion` defaults to true, so the trash button and `DELETE /identities/:id` stay. Set it to false to hide the button and refuse delete. The identity is not trashed. `trashable:` is unchanged. featured_in sets the option false in its own release.

Saving a picture posts `identity[image]` on the multipart identity form. The empty `image[signed_blob_id]` field is gone. A signed blob that does not resolve renders the form with the error. A real signed blob is still accepted.

Avatar previews need libvips. When `config.active_storage.variant_processor` is unset and the bundle includes `ruby-vips` and `image_processing`, this gem selects `:vips`. A host that set the processor keeps that setting. featured_in already installs libvips, `ruby-vips`, and `image_processing`, and does not set the processor.

Page headings store the raw title. The default layout escapes it once. An apostrophe in a name shows as an apostrophe in the heading and the browser tab.

Earlier upgrade notes are in `CHANGELOG.md`.
