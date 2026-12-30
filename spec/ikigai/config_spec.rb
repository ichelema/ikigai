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

  it "legge ERB, liste di sezioni e chiavi con il nome di un metodo Ruby" do
    write_file(@dir, "altro.yml", "name: <%= 1 + 1 %>\nservers:\n  - host: uno\n  - host: due\napp:\n  method: x\n")
    described_class.load(File.join(@dir, "altro.yml"))

    expect(described_class.name).to eq 2
    expect(described_class.servers.map(&:host)).to eq %w[uno due]
    expect(described_class.app.method).to eq "x"
    expect(described_class.to_h).to include("name" => 2)
  ensure
    described_class.singleton_class.send(:remove_method, :name)
  end

  it "unisce i file caricati uno dopo l'altro, sezione per sezione" do
    described_class.load(write_file(@dir, "uno.yml", "app:\n  name: demo\n  port: 1\n"))
    described_class.load(write_file(@dir, "due.yml", "app:\n  port: 2\n"))

    expect([described_class.app.name, described_class.app.port]).to eq ["demo", 2]
  end

  it "spiega dove manca la chiave" do
    described_class.load(write_file(@dir, "altro.yml", "app:\n  name: demo\n"))

    expect { described_class.app.port }.to raise_error(described_class::MissingSetting, /'port' in the 'app' section of .*altro\.yml/)
  end

  it "solleva MissingSetting su chiave mancante" do
    ENV["APP_ENV"] = "development"
    described_class.load

    expect { described_class.non_esiste }.to raise_error(described_class::MissingSetting, /non_esiste/)
  end

  it "solleva MissingSetting se APP_ENV non e' nel file" do
    ENV["APP_ENV"] = "staging"

    expect { described_class.load }.to raise_error(described_class::MissingSetting, /staging/)
  end
end
