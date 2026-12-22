# frozen_string_literal: true

require "securerandom"

module RecordingStudioIdentity
  class IdentitiesController < ApplicationController
    helper_method :identity_return_to, :identity_from_show?

    before_action :set_parent, only: %i[index new create]
    before_action :set_identity, except: %i[index new create]
    before_action :normalize_return_to, only: %i[new create edit update]

    def index
      @allowance = RecordingStudioIdentity.allowance(@parent)
      if @allowance == :many
        @identities = RecordingStudioIdentity.identities(@parent)
      else
        @identity = RecordingStudioIdentity.identity(@parent, include_trashed: true)
      end
    rescue IdentityIntegrityError => e
      @integrity_error = e
    end

    def new
      unless identity_can?(:create, @parent)
        return redirect_to(recording_identities_path(@parent), alert: flash_cant_add)
      end

      @categories = RecordingStudioIdentity.categories
      return render(:unconfigured) if @categories.empty?

      @category = selected_category
      if @category.nil?
        @unknown_kind = string_param(:kind).present?
        return render(:choose)
      end

      @record = Identity.new(kind: @category.key)
      @idempotency_key = SecureRandom.uuid
      render :details
    end

    def create
      identity = nil
      identity = RecordingStudioIdentity.create(
        @parent,
        actor: current_identity_actor,
        idempotency_key: string_param(:idempotency_key),
        signed_blob_id: submitted_image_blob_id,
        **identity_params
      )
      apply_submitted_image!(identity) if submitted_image_blob_id.blank?
      apply_submitted_background!(identity)
      redirect_to_saved_identity(identity, notice: flash_was_added(identity))
    rescue ImageRejected => e
      render_rejected_image(identity, e)
    rescue Invalid => e
      @record = e.record
      @categories = RecordingStudioIdentity.categories
      @category = RecordingStudioIdentity.category(@record.kind) || @categories.first
      @idempotency_key = string_param(:idempotency_key) || SecureRandom.uuid
      render :details, status: :unprocessable_content
    rescue IdentityAlreadyExists, IdentityIntegrityError => e
      redirect_to recording_identities_path(@parent), alert: user_message(e), status: :see_other
    end

    def show; end

    def edit
      raise Trashed.new(identity: @identity) unless identity_kept?(@identity)

      unless identity_can?(:update, @identity)
        if modal_screen?
          flash.now[:alert] = flash_cant_edit(@identity)
          return render :show
        end

        return redirect_to(identity_path(@identity), alert: flash_cant_edit(@identity))
      end

      @record = @identity.recordable
      @category = RecordingStudioIdentity.category_for(@identity)
    end

    def update
      identity = RecordingStudioIdentity.update(@identity, actor: current_identity_actor, **update_params)
      apply_submitted_image!(identity)
      apply_submitted_background!(identity)
      return render_saved_in_modal(identity) if modal_screen?

      redirect_to_saved_identity(identity, notice: flash_was_saved(identity))
    rescue Invalid => e
      @record = e.record
      @category = RecordingStudioIdentity.category(@record.kind)
      render :edit, status: :unprocessable_content
    rescue ImageRejected => e
      render_rejected_image(identity || @identity, e)
    end

    def destroy
      raise NotAuthorized, "Delete is not allowed" unless RecordingStudioIdentity.configuration.allow_identity_deletion

      return respond_already_trashed unless identity_kept?(@identity)
      return respond_cant_trash unless RecordingStudioIdentity.trashable?(@identity)

      authorize_identity!(:trash, @identity)
      @identity.recording_studio_trashable_trash!(actor: current_identity_actor)
      return render_trashed_in_modal if modal_screen?

      redirect_to recording_identities_path(@identity.parent_recording_id),
                  notice: flash_in_trash(@identity), status: :see_other
    end

    def restore
      unless identity_kept?(@identity)
        authorize_identity!(:restore, @identity)
        @identity.recording_studio_trashable_restore!(actor: current_identity_actor)
      end
      redirect_to identity_path(@identity), notice: flash_was_restored(@identity), status: :see_other
    end

    def set_image
      signed_blob_id = string_param(:image, :signed_blob_id)
      unless signed_blob_id
        return redirect_to(edit_identity_path(@identity), alert: flash_choose_image, status: :see_other)
      end

      RecordingStudioIdentity.set_image(@identity, signed_blob_id: signed_blob_id, actor: current_identity_actor)
      redirect_to edit_identity_path(@identity), notice: flash_image_updated, status: :see_other
    rescue ImageRejected => e
      redirect_to edit_identity_path(@identity), alert: user_message(e), status: :see_other
    end

    def remove_image
      RecordingStudioIdentity.remove_image(@identity, actor: current_identity_actor)
      redirect_to edit_identity_path(@identity), notice: flash_image_removed, status: :see_other
    rescue ImageRejected => e
      redirect_to edit_identity_path(@identity), alert: user_message(e), status: :see_other
    end

    def set_background_image
      signed_blob_id = string_param(:background_image, :signed_blob_id)
      unless signed_blob_id
        return redirect_to(edit_identity_path(@identity), alert: flash_choose_background, status: :see_other)
      end

      RecordingStudioIdentity.set_background_image(
        @identity, signed_blob_id: signed_blob_id, actor: current_identity_actor
      )
      redirect_to edit_identity_path(@identity), notice: flash_background_updated, status: :see_other
    rescue ImageRejected => e
      redirect_to edit_identity_path(@identity), alert: user_message(e), status: :see_other
    end

    def remove_background_image
      RecordingStudioIdentity.remove_background_image(@identity, actor: current_identity_actor)
      redirect_to edit_identity_path(@identity), notice: flash_background_removed, status: :see_other
    rescue ImageRejected => e
      redirect_to edit_identity_path(@identity), alert: user_message(e), status: :see_other
    end

    private

    def identity_kept?(recording)
      helpers.identity_kept?(recording)
    end

    def identity_return_to
      RecordingStudioIdentity::ReturnTo.safe(string_param(:return_to))
    end

    def normalize_return_to
      safe = identity_return_to
      if safe
        params[:return_to] = safe
      else
        params.delete(:return_to)
      end
    end

    def return_to_params
      path = identity_return_to
      path ? { return_to: path } : {}
    end

    def redirect_to_saved_identity(identity, **flash_options)
      redirect_to identity_return_to || identity_path(identity), status: :see_other, **flash_options
    end

    def render_saved_in_modal(identity)
      @identity = identity
      render :update, formats: [:turbo_stream]
    end

    def render_trashed_in_modal
      render :destroy, formats: [:turbo_stream]
    end

    def respond_already_trashed
      if modal_screen?
        flash.now[:notice] = flash_in_trash(@identity)
        return render :show
      end

      redirect_to recording_identities_path(@identity.parent_recording_id),
                  notice: flash_in_trash(@identity), status: :see_other
    end

    def respond_cant_trash
      if modal_screen?
        flash.now[:alert] = flash_cant_trash(@identity)
        return render :show
      end

      redirect_to identity_path(@identity), alert: flash_cant_trash(@identity), status: :see_other
    end

    def set_parent
      @parent = RecordingStudio::Recording.unscoped.kept.find_by(id: params[:recording_id])
      return if @parent && RecordingStudioIdentity.allowance(@parent) && identity_can?(:view, @parent)

      raise NotFound, "No identity parent #{params[:recording_id].inspect}"
    end

    def set_identity
      @identity = RecordingStudioIdentity.find(params[:id], include_trashed: true)
      raise NotFound, "No identity #{params[:id].inspect}" unless identity_can?(:view, @identity)
    end

    def selected_category
      categories = RecordingStudioIdentity.categories
      return categories.first if categories.one?

      kind = string_param(:kind) || string_param(:identity, :kind)
      return if kind.blank?

      RecordingStudioIdentity.category(kind)
    end

    def render_rejected_image(identity, error)
      message = user_message(error)
      if identity
        @identity = identity
        @record = identity.recordable
        @record.errors.add(:base, message)
        @category = RecordingStudioIdentity.category_for(identity)
        render :edit, status: :unprocessable_content
      else
        @record = Identity.new(identity_params)
        @record.errors.add(:base, message)
        @categories = RecordingStudioIdentity.categories
        @category = RecordingStudioIdentity.category(@record.kind) || @categories.first
        @idempotency_key = string_param(:idempotency_key) || SecureRandom.uuid
        render :details, status: :unprocessable_content
      end
    end

    def apply_submitted_image!(identity)
      if (blob_id = submitted_image_blob_id)
        RecordingStudioIdentity.set_image(identity, signed_blob_id: blob_id, actor: current_identity_actor)
      elsif (file = uploaded_image_file)
        RecordingStudioIdentity.attach_file(
          identity,
          io: file,
          filename: file.original_filename,
          content_type: file.content_type,
          actor: current_identity_actor
        )
      elsif remove_submitted_image?
        RecordingStudioIdentity.remove_image(identity, actor: current_identity_actor)
      end
    end

    def apply_submitted_background!(identity)
      if (blob_id = submitted_background_blob_id)
        RecordingStudioIdentity.set_background_image(identity, signed_blob_id: blob_id, actor: current_identity_actor)
      elsif (file = uploaded_background_file)
        RecordingStudioIdentity.attach_background_file(
          identity,
          io: file,
          filename: file.original_filename,
          content_type: file.content_type,
          actor: current_identity_actor
        )
      elsif remove_submitted_background?
        RecordingStudioIdentity.remove_background_image(identity, actor: current_identity_actor)
      end
    end

    def submitted_image_blob_id
      blob_id = string_param(:identity, :signed_blob_id) || string_param(:image, :signed_blob_id)
      return if blob_id.blank?
      return if posted_file_key? && uploaded_image_file.nil?

      blob_id
    end

    def remove_submitted_image?
      removed = string_param(:identity, :remove_image) || string_param(:image, :remove)
      removed == "1" && submitted_image_blob_id.blank?
    end

    def submitted_background_blob_id
      string_param(:identity, :background_signed_blob_id).presence ||
        string_param(:background_image, :signed_blob_id).presence
    end

    def remove_submitted_background?
      removed = string_param(:identity, :remove_background_image)
      removed == "1" && submitted_background_blob_id.blank?
    end

    def uploaded_background_file
      file = params.dig(:identity, :background_image)
      file if uploaded_file?(file)
    end

    def uploaded_image_file
      [params.dig(:identity, :image), image_param[:file]].find { |file| uploaded_file?(file) }
    end

    def posted_file_key?
      identity = params[:identity]
      image = params[:image]
      (identity.is_a?(ActionController::Parameters) && identity.key?(:image)) ||
        (image.is_a?(ActionController::Parameters) && image.key?(:file))
    end

    def uploaded_file?(file)
      file.respond_to?(:original_filename) && file.original_filename.present?
    end

    def image_param
      image = params[:image]
      image.is_a?(ActionController::Parameters) ? image : ActionController::Parameters.new
    end

    def identity_params
      identity_fields(Identity::CREATE_FIELDS)
    end

    def update_params
      identity_fields(Identity::UPDATE_FIELDS)
    end

    def identity_fields(allowed)
      permitted = params.expect(identity: allowed + %i[
        image signed_blob_id remove_image background_image background_signed_blob_id remove_background_image
      ])
      permitted.except(
        :image, :signed_blob_id, :remove_image, :background_image, :background_signed_blob_id, :remove_background_image
      ).to_h.symbolize_keys
    end

    def user_message(error)
      ::RecordingStudioIdentity::Copy.message_for(error)
    end

    def flash_cant_add
      identity_copy("flashes.cant_add")
    end

    def flash_was_added(identity)
      identity_copy("flashes.was_added", name: identity.recordable.name)
    end

    def flash_was_saved(identity)
      identity_copy("flashes.was_saved", name: identity.recordable.name)
    end

    def flash_in_trash(identity)
      identity_copy("flashes.in_trash", name: identity.recordable.name)
    end

    def flash_cant_trash(identity)
      identity_copy("flashes.cant_trash", name: identity.recordable.name)
    end

    def flash_was_restored(identity)
      identity_copy("flashes.was_restored", name: identity.recordable.name)
    end

    def flash_cant_edit(identity)
      identity_copy("flashes.cant_edit", name: identity.recordable.name)
    end

    def flash_choose_image
      identity_copy("flashes.choose_image")
    end

    def flash_image_updated
      identity_copy("flashes.image_updated")
    end

    def flash_image_removed
      identity_copy("flashes.image_removed")
    end

    def flash_choose_background
      identity_copy("flashes.choose_background")
    end

    def flash_background_updated
      identity_copy("flashes.background_updated")
    end

    def flash_background_removed
      identity_copy("flashes.background_removed")
    end
  end
end
