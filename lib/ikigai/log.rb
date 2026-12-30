#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Logger memoizzato per classe: `include Ikigai::Log` da' `log` privato sia a livello
  # di classe sia di istanza. Cambiare level/formatter/log_destination aggiorna anche
  # i logger gia' creati. Ispirato a https://github.com/thisismydesign/easy_logging
  module Log
    # Codici ANSI: ciano, verde, magenta, rosso, giallo
    COLORS = {"DEBUG" => 36, "INFO" => 32, "WARN" => 35, "ERROR" => 31, "FATAL" => 33}.freeze

    # Stato globale del log (destinazione, livello, formatter, logger per classe):
    # l'app da terminale e' single-thread, il cop sulla thread safety non si applica
    # rubocop:disable ThreadSafety/ClassInstanceVariable
    class << self
      # @return [IO] destinazione dei log (default $stdout)
      attr_reader :log_destination
      # @return [Integer] livello corrente (Logger::INFO ...)
      attr_reader :level
      # @return [Proc] formatter corrente
      attr_reader :formatter

      # @param dest [IO, String] IO o path del file di log
      def log_destination=(dest)
        @log_destination = dest
        @loggers.each_value { |logger| logger.reopen(dest) }
      end

      # @param level [String, Symbol, Integer] "info", :debug, Logger::WARN ...
      # @raise [ArgumentError] se il livello non esiste (lo stato resta invariato)
      def level=(level)
        @level = Logger.coerce(level)
        @loggers.each_value { |logger| logger.level = level }
      end

      # @param formatter [Proc] (severity, datetime, progname, msg) -> String
      def formatter=(formatter)
        @formatter = formatter
        @loggers.each_value { |logger| logger.formatter = formatter }
      end

      # Logger memoizzato per classe
      #
      # @param klass [Class]
      # @return [Logger]
      def logger_for(klass)
        @loggers[klass] ||= Logger.new(log_destination, level: level, progname: klass.name, formatter: formatter)
      end

      # "dd-mm-yyyy HH:MM:SS --[LEVEL]-- : msg"; FATAL stampa solo msg. Colora per severita' solo
      # se la destinazione e' un terminale e NO_COLOR non e' impostata
      #
      # @return [Proc]
      def colored_formatter
        proc do |severity, datetime, _progname, msg|
          string = (severity == "FATAL") ? "#{msg}\n" : "#{datetime.strftime("%d-%m-%Y %X")} --[#{severity}]-- : #{msg}\n"
          color? ? "\e[#{COLORS.fetch(severity)};1m#{string}\e[0m" : string
        end
      end

      # Aggiunge `log` privato a livello di classe alla classe che fa include
      def included(base)
        class << base
          private

          def log
            @log ||= Log.logger_for(self)
          end
        end
      end

      private

      def color?
        log_destination.respond_to?(:tty?) && log_destination.tty? && ENV["NO_COLOR"].to_s.empty?
      end
    end
    # rubocop:enable ThreadSafety/ClassInstanceVariable

    # Memo dei logger per classe: viene riempito da logger_for, non puo' essere congelato
    @loggers = {} # rubocop:disable ThreadSafety/MutableClassInstanceVariable
    @log_destination = $stdout
    @level = Logger::INFO
    @formatter = colored_formatter

    private

    # Logger privato a livello di istanza (lo stesso della classe)
    def log
      @log ||= Log.logger_for(self.class)
    end
  end
end
