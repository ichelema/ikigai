#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Logger minimo con l'interfaccia di quello di Ruby che Ikigai usa, senza la gem `logger`.
  # I livelli hanno gli stessi numeri di `::Logger` (DEBUG 0 ... FATAL 4)
  class Logger
    LEVELS = %w[DEBUG INFO WARN ERROR FATAL].freeze
    LEVELS.each_with_index { |name, severity| const_set(name, severity) }

    # @param level [String, Symbol, Integer] "info", :debug, Logger::WARN ...
    # @return [Integer]
    # @raise [ArgumentError] se il livello non esiste
    def self.coerce(level)
      return level if level.is_a?(Integer)

      LEVELS.index(level.to_s.upcase) || raise(ArgumentError, "livello di log sconosciuto: #{level}")
    end

    # @return [Integer]
    attr_reader :level
    # @return [String] nome della classe che scrive
    attr_reader :progname
    # @return [Proc] (severity, datetime, progname, msg) -> String
    attr_accessor :formatter

    # @param destination [IO, String] IO o path del file di log
    def initialize(destination, level:, progname:, formatter:)
      reopen(destination)
      self.level = level
      @progname = progname
      @formatter = formatter
    end

    def level=(level)
      @level = self.class.coerce(level)
    end

    # @param destination [IO, String] IO o path del file di log, che viene aperto in append
    def reopen(destination)
      @io = destination.respond_to?(:write) ? destination : File.open(destination, "a").tap { it.sync = true }
    end

    # debug, info, warn, error, fatal: il blocco viene valutato solo se il livello e' attivo
    LEVELS.each_with_index do |name, severity|
      define_method(name.downcase) do |msg = nil, &block|
        @io.write(formatter.call(name, Time.now, progname, block ? block.call : msg)) if severity >= level
        true
      end

      define_method(:"#{name.downcase}?") { severity >= level }
    end
  end
end
