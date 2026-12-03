# frozen_string_literal: true

require "rails_helper"

RSpec.describe SegmentError do
  subject(:error) { described_class.new(400, "x") }

  it "builds without raising and formats the message" do
    expect { error }.not_to raise_error
    expect(error.message).to eq("Status: 400, Message: x")
  end
end
