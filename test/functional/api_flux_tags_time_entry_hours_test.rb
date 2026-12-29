require File.expand_path('../../test_helper', __FILE__)

# The REST API shows the hours of a time entry as a number.
class FluxTagsApiTimeEntryHoursTest < Redmine::ControllerTest
  tests Api::V1::FluxTagsController

  fixtures :users, :email_addresses, :user_preferences, :roles, :members, :member_roles, :projects, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enabled_modules, :enumerations, :time_entries

  def setup
    Setting.rest_api_enabled = '1'
  end

  def test_hours_are_a_number_not_a_fraction
    TimeEntry.find(1).update_columns(hours: 1.5)
    @request.headers['X-Redmine-API-Key'] = User.find(1).api_key

    get :time_entry_tags, params: { time_entry_id: 1 }

    assert_response :success
    hours = JSON.parse(response.body)['data']['taggable']['hours']
    assert_kind_of Numeric, hours
    assert_equal 1.5, hours
  end
end
