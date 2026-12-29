require File.expand_path('../../test_helper', __FILE__)

# The REST API and the inline editor with an issue that already holds more than 30 tags (saved before the
# limits existed): taking tags away works, adding beyond the limit does not.
class RfFluxTagsOldDataLimitsApiTest < Redmine::ControllerTest
  tests Api::V1::FluxTagsController
  include FluxTagsTestHelper

  fixtures :projects, :users, :email_addresses, :user_preferences, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enabled_modules, :enumerations

  def setup
    Setting.rest_api_enabled = '1'
    ActsAsTaggableOn::Tagging.delete_all
    ActsAsTaggableOn::Tag.delete_all
    @names = (1..40).map { |i| format('old-%02d', i) }
    @names.each { |name| flux_tagging(flux_tag(name), 'Issue', 1) }
    @request.headers['X-Redmine-API-Key'] = User.find(1).api_key
  end

  def test_one_tag_can_be_taken_away
    put :update_issue_tags, params: { issue_id: 1, tag_list: @names.drop(1) }
    assert_response :success
    assert_equal 39, Issue.find(1).tag_list.size
  end

  def test_all_40_tags_can_be_sent_back_unchanged
    put :update_issue_tags, params: { issue_id: 1, tag_list: @names }
    assert_response :success
    assert_equal 40, Issue.find(1).tag_list.size
  end

  def test_a_41st_tag_is_refused
    put :update_issue_tags, params: { issue_id: 1, tag_list: @names + ['one-more'] }
    assert_response :unprocessable_entity
    assert_equal 40, Issue.find(1).tag_list.size
  end

  def test_31_tags_on_an_issue_without_tags_are_refused
    put :update_issue_tags, params: { issue_id: 2, tag_list: (1..31).map { |i| "fresh#{i}" } }
    assert_response :unprocessable_entity
  end
end

class RfFluxTagsOldDataLimitsInlineTest < Redmine::ControllerTest
  tests RfFluxTagsIssueTagsController
  include FluxTagsTestHelper

  fixtures :projects, :users, :email_addresses, :user_preferences, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enabled_modules, :enumerations, :workflows

  def setup
    ActsAsTaggableOn::Tagging.delete_all
    ActsAsTaggableOn::Tag.delete_all
    @names = (1..40).map { |i| format('old-%02d', i) }
    @names.each { |name| flux_tagging(flux_tag(name), 'Issue', 1) }
    @request.session[:user_id] = 1
  end

  def test_the_inline_editor_can_take_a_tag_away_from_an_issue_with_40_tags
    patch :update, params: { id: 1, tag_list: @names.drop(1).join(', ') }, xhr: true
    assert_response :success
    assert_equal 39, Issue.find(1).tag_list.size
  end

  def test_the_inline_editor_refuses_a_41st_tag
    patch :update, params: { id: 1, tag_list: (@names + ['one-more']).join(', ') }, xhr: true
    assert_response :unprocessable_entity
    assert_equal 40, Issue.find(1).tag_list.size
  end
end
