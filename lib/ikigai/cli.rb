#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "optparse"

module Ikigai
  # Riga di comando dell'app. Ogni `app/controllers/<nome>_controller.rb` e' il comando `<nome>`:
  # descrizione e opzioni sono quelle dichiarate nel controller con `desc` e `option`
  class CLI
    # Errore nella riga di comando: l'utente vede il messaggio, senza backtrace
    class Error < StandardError; end

    # Boot dell'app ed esecuzione del comando
    #
    # @param argv [Array<String>] es. ["--log", "debug", "hello", "--name", "Ada"]
    # @param root [String, Pathname] cartella che contiene app/ e config/
    # @param version [String, nil] versione stampata da `--version`
    # @return [Integer] exit status: 0 ok, 1 riga di comando errata. Se la pipeline fallisce
    #   e' il controller a uscire (vedi BaseController.check_result)
    def self.run(argv, root:, version: nil)
      Ikigai.root = root
      new(version).run(argv)
    end

    def initialize(version)
      @global_options = {log: "info", environment: ENV.fetch("APP_ENV", "development"), verbose: "0"}
      @parser = OptionParser.new("Uso: #{program} [opzioni globali] COMANDO [opzioni]")
      @parser.version = version
      add_global_options
    end

    def run(argv)
      env = parse(argv.dup)
      env ? Application.call(env) : puts(help)
      0
    rescue OptionParser::ParseError, Config::MissingSetting, Error => e
      warn "Errore: #{e.message}", "Usa `#{program} --help` per l'elenco dei comandi"
      1
    end

    private

    # "weather" sia per `bin/weather` sia per `ruby weather.rb`
    def program = File.basename($PROGRAM_NAME, ".rb")

    def add_global_options
      @parser.separator "\nOpzioni globali:"
      @parser.on("-l", "--log LIVELLO", %w[debug info warn error fatal], "Livello di log (default info)") do
        @global_options[:log] = it
      end
      @parser.on("-e", "--environment AMBIENTE", "Sezione di config.yml (default development)") do
        @global_options[:environment] = it
      end
      @parser.on("-v", "--verbose LIVELLO", %w[0 1], "Con 1 gli errori mostrano file, riga e dettaglio") do
        @global_options[:verbose] = it
      end
      @parser.on("-h", "--help", "Mostra questo messaggio") { @help = true }
    end

    # @return [Hash, nil] env per Application.call, nil se l'utente ha chiesto l'aiuto generale
    def parse(argv)
      @parser.order!(argv)
      boot
      name = argv.shift
      name, argv = argv.first, ["--help"] if name == "help"
      return if @help || name.nil?
      raise Error, "comando sconosciuto: #{name}" unless commands.include?(name)

      options = command_options(name, argv)
      {controller: name, action: "call", command_options: options, global_options: @global_options}.freeze
    end

    def boot
      ENV["APP_ENV"] = @global_options[:environment]
      Log.level = @global_options[:log]
      Initialization.call
    end

    # @return [Array<String>] nomi dei controller in snake_case
    def commands
      Dir.glob("*_controller.rb", base: Ikigai.root.join("app", "controllers")).map { it.delete_suffix("_controller.rb") }.sort
    end

    # @return [Hash{Symbol => Object}] valori delle opzioni del comando, compresi i default
    def command_options(name, argv)
      controller = Application.controller(name)
      values = controller.options.transform_values { it[:default] }
      parser = OptionParser.new("Uso: #{program} [opzioni globali] #{name} [opzioni]\n\n#{controller.desc}\n\nOpzioni:")
      controller.options.each { |key, option| parser.on(*option[:args]) { |value| values[key] = value } }
      parser.parse!(argv) # `--help` lo gestisce OptionParser: stampa l'aiuto del comando ed esce con 0
      raise Error, "argomento non previsto: #{argv.first}" if argv.any?

      check_required(controller.options, values)
      values
    end

    def check_required(options, values)
      missing = options.select { |key, option| option[:required] && values[key].nil? }.values
      return if missing.empty?

      raise Error, "manca l'opzione #{missing.map { it[:args].grep(/\A--/).first }.join(", ")}"
    end

    def help
      width = commands.map(&:length).max.to_i
      rows = commands.map { "    #{it.ljust(width)}  #{Application.controller(it).desc}".rstrip }
      "#{@parser}\nComandi:\n#{rows.join("\n")}\n\nUsa `#{program} COMANDO --help` per le opzioni di un comando"
    end
  end
end
