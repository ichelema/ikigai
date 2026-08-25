#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::Config do
  around { |example| with_tmpdir { |dir| @dir = dir and example.run } }

  let(:yaml) do
    <<~YAML
      defaults: &defaults
        app:
          name: demo
      development:
        <<: *defaults
        greeting: ciao dev
      production:
        <<: *defaults
        greeting: ciao prod
    YAML
  end

  before do
    write_file(@dir, "config/config.yml", yaml)
    Ikigai.root = @dir
  end

  it "legge il namespace indicato da APP_ENV" do
    ENV["APP_ENV"] = "production"
    described_class.load

    expect(described_class.greeting).to eq "ciao prod"
    expect(described_class.app.name).to eq "demo"
  end

  it "legge tutto il file senza APP_ENV" do
    described_class.load

    expect(described_class.development.greeting).to eq "ciao dev"
    expect(described_class.production.greeting).to eq "ciao prod"
  end

  it "accetta un file esplicito" do
    other = write_file(@dir, "altro.yml", "greeting: altro\n")
    described_class.load(other)

    expect(described_class.greeting).to eq "altro"
  end

  it "solleva MissingSetting su chiave mancante" do
    ENV["APP_ENV"] = "development"
    described_class.load

    expect { described_class.non_esiste }.to raise_error(BetterSettings::MissingSetting, /non_esiste/)
  end

  it "solleva MissingSetting se APP_ENV non e' nel file" do
    ENV["APP_ENV"] = "staging"

    expect { described_class.load }.to raise_error(BetterSettings::MissingSetting, /staging/)
  end
end
