#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "logger"

RSpec.describe Ikigai::Logger do
  let(:io) { StringIO.new }
  let(:logger) do
    described_class.new(io, level: :warn, progname: "Pippo", formatter: proc { |*args| "#{args.values_at(0, 2, 3).join("|")}\n" })
  end

  it "scrive solo dal livello scelto in su" do
    described_class::LEVELS.each { |name| logger.public_send(name.downcase, "msg") }

    expect(io.string).to eq "WARN|Pippo|msg\nERROR|Pippo|msg\nFATAL|Pippo|msg\n"
    expect([logger.info?, logger.warn?]).to eq [false, true]
  end

  it "valuta il blocco solo se il livello e' attivo" do
    logger.info { raise "non va valutato" }
    logger.error { "dal blocco" }

    expect(io.string).to eq "ERROR|Pippo|dal blocco\n"
  end

  it "scrive in append su un file" do
    with_tmpdir do |dir|
      path = write_file(dir, "app.log", "prima\n")
      logger.reopen(path)
      logger.fatal "dopo"

      expect(File.read(path)).to eq "prima\nFATAL|Pippo|dopo\n"
    end
  end

  it "ha gli stessi numeri di livello del Logger di Ruby" do
    described_class::LEVELS.each do |name|
      expect(described_class.const_get(name)).to eq Logger.const_get(name)
    end
  end
end
