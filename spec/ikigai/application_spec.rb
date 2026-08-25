#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::Application do
  let(:env) { {controller: "hello", action: "call", command_options: {name: "mondo"}, global_options: {verbose: "0"}} }

  it "dispatcha l'env a HelloController.call(env:)" do
    stub_const("HelloController", Class.new { def self.call(env:) = [:chiamato, env] })

    expect(described_class.call(env)).to eq [:chiamato, env]
  end

  it "usa env[:action] come metodo di classe" do
    stub_const("HelloController", Class.new { def self.run(env:) = env[:controller] })

    expect(described_class.call(env.merge(action: "run"))).to eq "hello"
  end

  # NB: dry-inflector conosce acronimi di default ("DB", "API", "CSV"...):
  # "read_db" darebbe ReadDBController, non ReadDbController
  it "traduce il nome snake_case in ReadFileController" do
    stub_const("ReadFileController", Class.new { def self.call(env:) = :letto })

    expect(described_class.controller("read_file")).to be ReadFileController
    expect(described_class.call(env.merge(controller: "read_file"))).to eq :letto
  end

  it "solleva NameError se il controller non esiste" do
    expect { described_class.call(env.merge(controller: "missing")) }.to raise_error(NameError, /MissingController/)
  end
end
