# frozen_string_literal: true

module RfFluxTags
  # The limits every way of setting tags has to respect: at most TAG_LIST_LIMIT tags on a record and at most
  # TAG_NAME_MAX characters in a name. The REST API and the inline editor check them in their controllers; this
  # validation makes the issue form, the new issue form and bulk edit (and the project and time entry forms)
  # obey the same rules.
  #
  # Only a list that is being changed is checked, and only for what it adds: a record that already holds more
  # than the limit (saved before the limit existed) stays editable, and tags can still be removed from it.
  module TagListLimits
    def self.included(base)
      base.validate :rf_flux_tags_within_limits
    end

    # A reason set by bulk edit when it refused the tag change itself: the save then fails with it, so the
    # screen never reports a success for a change that was not made.
    attr_accessor :rf_flux_tags_refusal

    # What is wrong with names, when they replace the tags in current? nil, :too_many or :name_too_long.
    # Only what the change ADDS counts: a record that already holds more than the limit (or a tag with a long
    # name) from before the limit existed stays editable, and tags can still be taken away from it.
    def self.problem(names, current = [])
      known = current.map { |name| name.to_s.downcase }
      return :too_many if names.size > RfFluxTags::TAG_LIST_LIMIT && names.size > current.size
      return :name_too_long if names.any? { |name| name.length > RfFluxTags::TAG_NAME_MAX && !known.include?(name.downcase) }

      nil
    end

    private

    def rf_flux_tags_within_limits
      return unless respond_to?(:tag_list)

      errors.add(:tag_list, rf_flux_tags_refusal) if rf_flux_tags_refusal.present?

      # A record whose tags are not being changed is not checked at all (saving the status, a comment or any
      # other field of an old issue with 40 tags must keep working).
      return if !new_record? && respond_to?(:tag_list_changed?) && !tag_list_changed?

      names = tag_list.to_a
      stored = new_record? || !respond_to?(:tag_list_was) || tag_list_was.nil? ? [] : tag_list_was.to_a
      return if !new_record? && names.map(&:downcase).sort == stored.map(&:downcase).sort

      case RfFluxTags::TagListLimits.problem(names, stored)
      when :too_many then errors.add(:tag_list, "can hold at most #{RfFluxTags::TAG_LIST_LIMIT} tags")
      when :name_too_long then errors.add(:tag_list, "has a tag name longer than #{RfFluxTags::TAG_NAME_MAX} characters")
      end
    end
  end
end
