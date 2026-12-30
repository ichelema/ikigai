#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::BaseModel do
  around { |example| with_tmpdir { |dir| @dir = dir and example.run } }

  let(:db_file) { File.join(@dir, "db", "test.db") }

  before do
    write_file(@dir, "config/config.yml", "database:\n  path: db/test\n")
    Ikigai.root = @dir
    Ikigai::Config.load
  end

  it "apre <root>/<database.path>.db con i risultati come hash" do
    FileUtils.mkdir_p(File.dirname(db_file))
    model = described_class.new

    client = model.connect
    expect(client).to be_a(SQLite3::Database)
    expect(client.results_as_hash).to be true
    expect(model.client).to equal client
    expect(model.message).to be_nil
    expect(File).to exist(db_file)
  ensure
    client&.close
  end

  it "ritorna nil e spiega l'errore se la cartella non esiste" do
    model = described_class.new

    expect(model.connect).to be_nil
    expect(model.client).to be_nil
    expect(model.message).to include("Cannot connect to the SQLite database #{db_file}")
  end

  it "propaga l'errore di configurazione se manca database" do
    Ikigai::Config.remove_instance_variable(:@root_settings)
    Ikigai::Config.load(write_file(@dir, "config/senza_db.yml", "app:\n  name: demo\n"))

    expect { described_class.new.connect }.to raise_error(Ikigai::Config::MissingSetting, /database/)
  end
end
