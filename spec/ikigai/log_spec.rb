#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::Log do
  let(:klass) { stub_const("Pippo", Class.new { include Ikigai::Log }) }

  before { silence_log }

  it "da' `log` privato a livello di classe e di istanza" do
    expect(klass).not_to respond_to(:log)
    expect(klass.private_methods).to include(:log)
    expect(klass.new).not_to respond_to(:log)
    expect(klass.new.private_methods).to include(:log)
    expect(klass.send(:log)).to be_a(Ikigai::Logger)
  end

  it "memoizza lo stesso Logger per classe, condiviso dalle istanze" do
    expect(klass.send(:log)).to equal(klass.send(:log))
    expect(klass.new.send(:log)).to equal(klass.send(:log))
    expect(klass.send(:log).progname).to eq "Pippo"
  end

  it "usa logger diversi per classi diverse" do
    other = stub_const("Pluto", Class.new { include Ikigai::Log })

    expect(klass.send(:log)).not_to equal(other.send(:log))
  end

  it "level= aggiorna anche i logger gia' creati" do
    logger = klass.send(:log)
    logger.debug "nascosto"
    expect(log_output).not_to include("nascosto")

    described_class.level = "debug"
    logger.debug "visibile"
    expect(described_class.level).to eq Ikigai::Logger::DEBUG
    expect(log_output).to include("visibile")
  end

  it "formatta data, livello e messaggio" do
    klass.send(:log).info "ciao"

    expect(log_output).to match(/\A\d{2}-\d{2}-\d{4} \d{2}:\d{2}:\d{2} --\[INFO\]-- : ciao\n\z/)
  end

  it "colora solo se la destinazione e' un terminale" do
    klass.send(:log).info "senza colore"
    allow(@log_io).to receive(:tty?).and_return(true)
    klass.send(:log).error "rosso"

    expect(@log_io.string).to match(/\A\d.* : senza colore\n\e\[31;1m\d.* : rosso\n\e\[0m\z/)
  end

  it "su FATAL stampa solo il messaggio" do
    klass.send(:log).fatal "addio"

    expect(log_output).to eq "addio\n"
  end

  it "log_destination= redirige i logger gia' creati" do
    logger = klass.send(:log)
    other = StringIO.new
    described_class.log_destination = other
    logger.info "qui"

    expect(described_class.log_destination).to equal other
    expect(other.string).to include("qui")
    expect(log_output).to be_empty
  end

  it "usa un logger proprio per ogni sottoclasse" do
    sub = stub_const("Pluto", Class.new(klass))

    expect(sub.send(:log)).not_to equal(klass.send(:log))
    expect(sub.send(:log).progname).to eq "Pluto"
  end

  it "formatter= aggiorna anche i logger gia' creati" do
    logger = klass.send(:log)
    described_class.formatter = proc { |severity, _time, _progname, msg| "#{severity}|#{msg}\n" }
    logger.info "ciao"

    expect(log_output).to eq "INFO|ciao\n"
  end

  it "level= rifiuta un livello sconosciuto senza cambiare lo stato" do
    expect { described_class.level = "verbose" }.to raise_error(ArgumentError, /verbose/)
    expect(described_class.level).to eq Ikigai::Logger::INFO
  end
end
