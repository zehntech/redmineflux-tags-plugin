require File.expand_path('../../test_helper', __FILE__)

# The rows of the PDF export of the issue list: Redmine's own values, plus the Tags column.
class RfFluxTagsIssuesPdfTest < ActiveSupport::TestCase
  include Redmine::Export::PDF::IssuesPdfHelper

  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles, :issues, :issue_statuses,
           :trackers, :projects_trackers, :enabled_modules, :enumerations, :time_entries

  def setup
    User.current = nil
    ActsAsTaggableOn::Tagging.delete_all
    ActsAsTaggableOn::Tag.delete_all
  end

  def query_with(*columns)
    query = IssueQuery.new(project: Project.find(1), name: '_')
    query.column_names = columns
    query
  end

  def test_decimals_are_rounded_like_in_redmine
    issue = Issue.find(2)
    user = User.find(1)
    TimeEntry.create!(spent_on: Date.today, hours: 4.3432, user: user, author: user, project_id: 1, issue: issue,
                      activity: TimeEntryActivity.first)
    results = fetch_row_values(issue, query_with(:subject, :spent_hours), 0)
    assert_equal ['2', 'Add ingredients categories', '4.34'], results
  end

  def test_the_tags_column_lists_the_tags
    issue = Issue.find(2)
    issue.tag_list = %w[bug backend]
    issue.save!
    results = fetch_row_values(issue, query_with(:subject, :tags), 0)
    assert_equal 'bug,backend', results.last
  end

  def test_an_issue_without_tags_has_an_empty_tags_cell
    results = fetch_row_values(Issue.find(2), query_with(:subject, :tags), 0)
    assert_equal '', results.last
  end

  def test_a_parent_the_reader_may_not_see_is_left_empty
    parent = Issue.find(1)
    child = Issue.find(2)
    child.update_columns(parent_id: parent.id)
    User.current = User.find(1)
    assert_equal parent.subject, fetch_row_values(child.reload, query_with(:subject, 'parent.subject'), 0).last
    Issue.any_instance.stubs(:visible?).returns(false)
    assert_equal '', fetch_row_values(child.reload, query_with(:subject, 'parent.subject'), 0).last
  end

  def test_the_subject_is_indented_by_level
    results = fetch_row_values(Issue.find(2), query_with(:subject), 2)
    assert_equal '    Add ingredients categories', results.last
  end
end
