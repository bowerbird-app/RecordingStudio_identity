# frozen_string_literal: true

class BackfillIdentityImageAttachmentSlots < ActiveRecord::Migration[8.1]
  IDENTITY_TYPE = "RecordingStudioIdentity::Identity"
  ATTACHMENT_TYPE = "RecordingStudioAttachable::Attachment"
  IMAGE_SLOT = "image"
  BACKGROUND_SLOT = "background"

  def up
    execute update_sql(set_slot: IMAGE_SLOT, where_slot: "attachments.slot IS NULL")
  end

  def down
    execute update_sql(
      set_slot: nil,
      where_slot: "attachments.slot IN (#{connection.quote(IMAGE_SLOT)}, #{connection.quote(BACKGROUND_SLOT)})"
    )
  end

  UPDATE_SLOTS = <<~SQL.squish.freeze
    UPDATE recording_studio_attachable_attachments AS attachments
    SET slot = %<assignment>s WHERE %<where_slot>s AND EXISTS (
      SELECT 1 FROM recording_studio_recordings AS files
      INNER JOIN recording_studio_recordings AS identities
        ON identities.id = files.parent_recording_id
      WHERE files.recordable_type = %<attachment>s
        AND files.recordable_id = attachments.id
        AND identities.recordable_type = %<identity>s)
  SQL

  private

  def update_sql(set_slot:, where_slot:)
    assignment = set_slot.nil? ? "NULL" : connection.quote(set_slot)
    format(
      UPDATE_SLOTS, assignment: assignment, where_slot: where_slot,
                    attachment: connection.quote(ATTACHMENT_TYPE), identity: connection.quote(IDENTITY_TYPE)
    )
  end
end
