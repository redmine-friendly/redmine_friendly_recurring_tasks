# frozen_string_literal: true

class FriendlyRecurrencesController < ApplicationController
  before_action :find_issue_and_authorize

  def stop
    FriendlyRecurringTasks::RuleWriter.stop(@issue, User.current)
    flash[:notice] = l(:frt_notice_stopped)
    redirect_to issue_path(@issue)
  end

  private

  def find_issue_and_authorize
    return render_404 unless FriendlyRecurringTasks.enabled?

    @issue = Issue.visible.find_by(id: params[:issue_id])
    return render_404 unless @issue
    return render_403 unless FriendlyRecurringTasks::Policy.editable?(@issue, User.current)
  end
end
