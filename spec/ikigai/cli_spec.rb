#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

RSpec.describe Ikigai::CLI do
  around { |example| with_tmpdir { |dir| @dir = dir and example.run } }

  before do
    silence_log
    write_file(@dir, "config/config.yml", "development:\n  app: demo\nproduction:\n  app: demo\n")
    write_file(@dir, "app/controllers/cli_echo_controller.rb", <<~RUBY)
      class CliEchoController < Ikigai::BaseController
        desc "Stampa l'env"
        option :name, "-n", "--name NOME", "Chi salutare", default: "mondo"
        option :times, "-t", "--times N", Integer, "Quante volte", required: true
        option :loud, "--loud", "A voce alta"
        def self.call(env:) = puts(env.inspect)
      end
    RUBY
    write_file(@dir, "app/controllers/cli_plain_controller.rb", <<~RUBY)
      class CliPlainController < Ikigai::BaseController
        def self.call(env:) = puts("plain \#{Ikigai::Config.app} \#{ENV["APP_ENV"]} \#{Ikigai::Log.level}")
      end
    RUBY
  end

  after { %i[CliEchoController CliPlainController].each { |c| Object.send(:remove_const, c) if Object.const_defined?(c) } }

  def run(*argv) = described_class.run(argv, root: @dir, version: "1.2.3")

  # Riga di comando errata: exit status 1 e messaggio su stderr
  def expect_error(message, *argv)
    status = nil
    expect { status = run(*argv) }.to output(/\AErrore: #{message}/).to_stderr
    expect(status).to eq 1
  end

  # `--help` di un comando e `--version` escono da OptionParser
  def expect_exit(pattern, *argv)
    expect { expect { run(*argv) }.to raise_error(SystemExit) { |e| expect(e.status).to eq 0 } }.to output(pattern).to_stdout
  end

  it "chiama il controller con opzioni del comando, default e opzioni globali" do
    env = {
      controller: "cli_echo", action: "call",
      command_options: {name: "Ada", times: 3, loud: nil},
      global_options: {log: "info", environment: "development", verbose: "1"}
    }

    expect { expect(run("--verbose", "1", "cli_echo", "--name", "Ada", "-t", "3")).to eq 0 }.to output("#{env.inspect}\n").to_stdout
  end

  it "usa i default delle opzioni e non li cambia tra una chiamata e l'altra" do
    expect { run("cli_echo", "-t", "1", "-n", "Ada", "--loud") }.to output(/name: "Ada".*loud: true/).to_stdout
    expect { run("cli_echo", "-t", "1") }.to output(/name: "mondo".*loud: nil/).to_stdout
  end

  it "applica ambiente e livello di log prima di eseguire il comando" do
    expect { run("-e", "production", "-l", "debug", "cli_plain") }.to output("plain demo production 0\n").to_stdout
  end

  it "elenca i comandi con la descrizione" do
    [[], ["help"], ["-h"], ["--help"]].each do |argv|
      expect { expect(run(*argv)).to eq 0 }
        .to output(/Opzioni globali:.*--log.*\n\nComandi:\n    cli_echo   Stampa l'env\n    cli_plain\n/m).to_stdout
    end
  end

  it "mostra l'aiuto di un comando" do
    expect_exit(/cli_echo \[opzioni\]\n\nStampa l'env\n\nOpzioni:\n.*--name NOME.*Chi salutare/m, "cli_echo", "--help")
    expect_exit(/cli_echo \[opzioni\]/, "help", "cli_echo")
  end

  it "stampa la versione" do
    expect_exit(/1\.2\.3$/, "--version")
  end

  it "spiega gli errori nella riga di comando" do
    expect_error("comando sconosciuto: nope", "nope")
    expect_error("manca l'opzione --times N", "cli_echo")
    expect_error("argomento non previsto: extra", "cli_plain", "extra")
    expect_error("invalid argument: --times", "cli_echo", "--times", "tre")
    expect_error("invalid argument: --log", "--log", "tanto", "cli_plain")
    expect_error("Manca l'impostazione 'staging'", "-e", "staging", "cli_plain")
  end
end
