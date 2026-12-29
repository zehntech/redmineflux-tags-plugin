require File.expand_path('../../test_helper', __FILE__)

# Tags that were saved before the limits existed (more than 30 tags on a record, a tag name longer than 60
# characters): such a record must stay editable. Only what a change ADDS is checked.
class RfFluxTagsOldDataLimitsTest < ActiveSupport::TestCase
  include FluxTagsTestHelper

  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles, :issues, :issue_statuses,
           :trackers, :projects_trackers, :enabled_modules, :enumerations

  def setup
    User.current = nil
    ActsAsTaggableOn::Tagging.delete_all
    ActsAsTaggableOn::Tag.delete_all
    @issue = Issue.find(1)
  end

  def tag_the_issue_with(names)
    names.each { |name| flux_tagging(flux_tag(name), 'Issue', @issue.id) }
    Issue.find(@issue.id)
  end

  def fresh
    Issue.find(@issue.id)
  end

  def forty_names
    (1..40).map { |i| format('old-%02d', i) }
  end

  # ---- the helper every entry path uses ----

  def test_problem_counts_only_what_the_change_adds
    current = forty_names
    assert_nil RfFluxTags::TagListLimits.problem(current, current), 'an unchanged list is fine'
    assert_nil RfFluxTags::TagListLimits.problem(current.first(39), current), 'taking one away is fine'
    assert_equal :too_many, RfFluxTags::TagListLimits.problem(current + ['one-more'], current)
    assert_equal :too_many, RfFluxTags::TagListLimits.problem((1..31).map { |i| "n#{i}" }, [])
    assert_nil RfFluxTags::TagListLimits.problem((1..30).map { |i| "n#{i}" }, [])
  end

  def test_problem_lets_a_long_name_that_is_already_there_stay
    long = 'x' * 80
    assert_nil RfFluxTags::TagListLimits.problem([long, 'new'], [long])
    assert_equal :name_too_long, RfFluxTags::TagListLimits.problem([long, 'y' * 70], [long])
    assert_equal :name_too_long, RfFluxTags::TagListLimits.problem(['z' * 61], [])
    assert_nil RfFluxTags::TagListLimits.problem([long.upcase], [long]), 'the spelling in capitals is the same tag'
  end

  # ---- an issue that already holds more than 30 tags ----

  def test_other_fields_of_an_issue_with_40_tags_can_still_be_saved
    issue = tag_the_issue_with(forty_names)
    issue.subject = 'A new subject'
    assert issue.save, issue.errors.full_messages.inspect
    assert_equal 'A new subject', fresh.subject
    assert_equal 40, fresh.tag_list.size
  end

  def test_the_status_of_an_issue_with_40_tags_can_be_changed
    issue = tag_the_issue_with(forty_names)
    issue.status = IssueStatus.where(is_closed: true).first
    assert issue.save, issue.errors.full_messages.inspect
  end

  def test_one_tag_can_be_taken_away_from_an_issue_with_40_tags
    issue = tag_the_issue_with(forty_names)
    assert RfFluxTags::IssueTags.replace(issue, forty_names.drop(1), user: User.find(1))
    assert_equal 39, fresh.tag_list.size
  end

  def test_a_41st_tag_cannot_be_added_to_an_issue_with_40_tags
    issue = tag_the_issue_with(forty_names)
    assert_not RfFluxTags::IssueTags.replace(issue, forty_names + ['one-more'], user: User.find(1))
    assert_equal 40, fresh.tag_list.size
  end

  def test_a_new_issue_still_cannot_start_with_31_tags
    issue = Issue.new(project_id: 1, tracker_id: 1, author_id: 2, subject: 'Too many', status_id: 1, priority: IssuePriority.first)
    issue.tag_list = (1..31).map { |i| "new#{i}" }
    assert_not issue.save
    assert_match(/at most 30/, issue.errors.full_messages.join)
  end

  # ---- an issue that carries a tag with a long name ----

  def test_an_issue_with_a_long_tag_name_can_still_be_saved
    issue = tag_the_issue_with(['y' * 80, 'short'])
    issue.subject = 'Changed'
    assert issue.save, issue.errors.full_messages.inspect
  end

  def test_a_normal_tag_can_be_added_next_to_the_long_one_but_a_second_long_one_cannot
    issue = tag_the_issue_with(['y' * 80])
    assert RfFluxTags::IssueTags.replace(issue, ['y' * 80, 'normal'], user: User.find(1))
    assert_not RfFluxTags::IssueTags.replace(fresh, ['y' * 80, 'normal', 'z' * 70], user: User.find(1))
  end
end
