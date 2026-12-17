RecordingStudioIdentity install complete.

The engine is mounted at the configured mount path, /recording_studio_identity by default.

Next steps:

1. Install Attachable with `bin/rails generate recording_studio_attachable:install`. It mounts Attachable for image previews, pins its Stimulus controllers and `@rails/activestorage`, and starts Active Storage. The identity form posts the picture with Save. A signed blob is still accepted. Install libvips so avatar previews can be processed. When `config.active_storage.variant_processor` is unset and the bundle includes `ruby-vips` and `image_processing`, this gem selects `:vips`.
2. Pin direct upload in `config/importmap.rb`:

```ruby
pin "@rails/activestorage", to: "activestorage.esm.js"
pin_all_from RecordingStudioAttachable::Engine.root.join("app/javascript/controllers/recording_studio_attachable"),
  under: "controllers/recording_studio_attachable",
  to: "controllers/recording_studio_attachable",
  preload: false
```

3. Install the engine migrations with `bin/rails generate recording_studio_identity:migrations`.
4. Apply the migrations with `bin/rails db:migrate`.
5. Review `config/initializers/recording_studio_identity.rb`. `config.allow_identity_deletion` defaults to true. Set it to false to hide the trash button and refuse delete. Add `config/recording_studio_identity.yml` when a setting changes by environment.
6. Run `bin/rails tailwindcss:build` if you use Tailwind CSS.
7. Mount routes are added at the configured mount path. Adjust auth, layout, and current actor integration to match your host app.
8. Keep strict recordable declarations enabled and add `recording_studio_recordable(...)` to every configured recordable before running `RecordingStudio.validate_recordable_declarations!`.
9. Optional: install and mount Recording Studio API. This gem then registers identities, `identity_set_image`, `identity_remove_image`, `identity_set_background_image`, `identity_remove_background_image`, `show_current_identity`, and `update_current_identity`. MCP uses that same API. MCP names those tools `list_workspaces`, `show_workspace`, `create_workspace`, `update_workspace`, `workspace_create_upload`, `workspace_set_image`, `workspace_remove_image`, `workspace_set_background_image`, `workspace_remove_background_image`, `show_current_workspace`, and `update_current_workspace`. Run `bin/rails recording_studio_attachable:install:migrations` before `bin/rails recording_studio_identity:install:migrations`, then migrate. The first adds the attachment `slot` column. The second marks existing identity pictures as slot `image`. The current-root tools take no id. They read the API client's root. Set `config.current_identity_tag` to place those two tools in another docs group. The default is Workspace. Turn on `:api_access_point` on roots that hold API clients.