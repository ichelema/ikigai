#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::BaseView do
  it "call istanzia la view e chiama render col ctx accessibile" do
    view = Class.new(described_class) { def render = "ciao #{ctx[:name]}" }

    expect(view.call({name: "Sphynx"})).to eq "ciao Sphynx"
    expect(view.new(:dati).ctx).to eq :dati
  end

  it "passa il blocco a render (Layout con yield)" do
    layout = Class.new(described_class) { def render = "[#{yield}]" }

    expect(layout.call(nil) { "corpo" }).to eq "[corpo]"
  end

  it "solleva NotImplementedError col nome della classe se render manca" do
    stub_const("NudaView", Class.new(described_class))

    expect { NudaView.call(nil) }.to raise_error(NotImplementedError, "NudaView#render is not implemented")
  end
end
