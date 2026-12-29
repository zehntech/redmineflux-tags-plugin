module FluxTags
  module Patches
    # The PDF export of the issue list: Redmine's own fetch_row_values does the work (rounding of decimals,
    # attachments, watchers, custom fields, dates), this only fills in what Redmine does not know:
    # the Tags column, and a Parent task that the reader may not see stays empty.
    module IssuesPdfHelperPatch
      def self.included(base)
        base.send(:include, InstanceMethods)
        base.class_eval do
          alias_method :fetch_row_values_without_tags, :fetch_row_values
          alias_method :fetch_row_values, :fetch_row_values_with_tags
        end
      end

      module InstanceMethods
        def fetch_row_values_with_tags(issue, query, level)
          values = fetch_row_values_without_tags(issue, query, level)
          query.inline_columns.each_with_index do |column, index|
            case column.name.to_s
            when 'tags'
              values[index] = issue.tags.map(&:to_s).join(',')
            when 'parent.subject'
              values[index] = issue.parent && issue.parent.visible?(User.current) ? issue.parent.subject.to_s : ''
            end
          end
          values
        end
      end
    end
  end
end

base = Redmine::Export::PDF::IssuesPdfHelper
patch = FluxTags::Patches::IssuesPdfHelperPatch
base.send(:include, patch) unless base.included_modules.include?(patch)
