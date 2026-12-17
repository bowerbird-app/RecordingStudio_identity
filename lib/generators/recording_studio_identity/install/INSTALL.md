===============================================================================

RecordingStudioIdentity has been installed successfully!

The engine has been mounted at /recording_studio_identity in your application.

If you use Tailwind CSS:
1. Run 'bin/rails tailwindcss:build' to rebuild your CSS with RecordingStudioIdentity styles

Image upload posts the picture with the identity form. It also accepts a signed blob from Attachable. Avatar previews need libvips. When `config.active_storage.variant_processor` is unset and the bundle includes `ruby-vips` and `image_processing`, this gem selects `:vips`.

`config.allow_identity_deletion` defaults to true. Set it to false to hide the trash button and refuse delete.

Image upload needs Attachable and these importmap pins:

    pin "@rails/activestorage", to: "activestorage.esm.js"
    pin_all_from RecordingStudioAttachable::Engine.root.join("app/javascript/controllers/recording_studio_attachable"),
      under: "controllers/recording_studio_attachable",
      to: "controllers/recording_studio_attachable",
      preload: false

Optional: install Recording Studio API so identity index, show, create, update, identity_set_image, identity_remove_image, identity_set_background_image, identity_remove_background_image, show_current_identity, and update_current_identity are available over JSON. MCP names those tools list_workspaces, show_workspace, create_workspace, update_workspace, workspace_create_upload, workspace_set_image, workspace_remove_image, workspace_set_background_image, workspace_remove_background_image, show_current_workspace, and update_current_workspace. Run `recording_studio_attachable:install:migrations` before `recording_studio_identity:install:migrations` so the attachment `slot` column exists before existing pictures are marked `image`. Set config.current_identity_tag when those two current-root tools should sit in another docs group. The default group is Workspace.

To use the engine:
1. Start your Rails server
2. Visit http://localhost:3000/recording_studio_identity

===============================================================================
