#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Boot dell'app: carica la config e registra in autoload le classi di app/
  class Initialization
    # Cartelle di app/ i cui file *.rb sono registrati in autoload come costanti top-level
    DIRS = %w[models models/concerns controllers controllers/concerns actions services views].freeze

    class << self
      # @raise [RuntimeError] se Ikigai.root non e' stato assegnato
      def call
        raise "Ikigai.root non impostato: assegna Ikigai.root prima di Ikigai::Initialization.call" unless Ikigai.root

        Config.load
        DIRS.each do |dir|
          Dir[Ikigai.root.join("app", dir, "*.rb").to_s].each do |file|
            Object.autoload Ikigai.camelize(File.basename(file, ".rb")), file
          end
        end
      end
    end
  end
end
