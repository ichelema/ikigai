#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::Initialization do
  around { |example| with_tmpdir { |dir| @dir = dir and example.run } }

  before do
    write_file(@dir, "app/controllers/foo_controller.rb", "class FooController; def self.hi = :foo; end\n")
    write_file(@dir, "app/views/foo_view.rb", "class FooView; end\n")
    write_file(@dir, "app/services/bar.rb", "class Bar; end\n")
  end

  # Le costanti registrate in autoload puntano a file della tmpdir: vanno tolte
  after { %i[FooController FooView Bar].each { |c| Object.send(:remove_const, c) if Object.const_defined?(c) } }

  it "registra in autoload i file di app/ come costanti top-level" do
    Ikigai.root = @dir
    described_class.call

    expect(Object.autoload?(:FooController)).to eq File.join(@dir, "app/controllers/foo_controller.rb")
    expect(Object.autoload?(:FooView)).to eq File.join(@dir, "app/views/foo_view.rb")
    expect(Object.autoload?(:Bar)).to eq File.join(@dir, "app/services/bar.rb")
  end

  it "carica la costante al primo uso" do
    Ikigai.root = @dir
    described_class.call

    expect(FooController.hi).to eq :foo
    expect(Object.autoload?(:FooController)).to be_nil
  end

  it "carica config.yml nel namespace di APP_ENV" do
    write_file(@dir, "config/config.yml", "development:\n  greeting: ciao dev\nproduction:\n  greeting: ciao prod\n")
    ENV["APP_ENV"] = "development"
    Ikigai.root = @dir
    described_class.call

    expect(Ikigai::Config.greeting).to eq "ciao dev"
  end

  it "non solleva se config.yml manca" do
    Ikigai.root = @dir

    expect { described_class.call }.not_to raise_error
  end

  it "solleva RuntimeError se Ikigai.root non e' impostato" do
    expect { described_class.call }.to raise_error(RuntimeError, /Ikigai.root non impostato/)
  end
end
