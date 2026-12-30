#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "erb"

module Ikigai
  # `ikigai new NOME`: copia lib/ikigai/templates/ in ./NOME/ togliendo il suffisso ai file.
  # `.tt` passa in ERB (variabili `name` e `module_name`), `.raw` viene copiato letteralmente;
  # `%name%` nel nome del file diventa il nome dell'app (es. `%name%.rb.tt` -> `demo_app.rb`)
  class Generator
    TEMPLATES = Pathname.new(__dir__).join("templates")
    NAME = /\A[a-z][a-z0-9_]*\z/
    # Costanti definite dai template: un'app con questo nome le sovrascriverebbe
    RESERVED = %w[Layout HelloController HelloView HelloActions].freeze

    class << self
      # @param argv [Array<String>] es. ["new", "demo_app"]
      # @return [Integer] exit status: 0 ok, 1 uso errato, nome riservato o cartella gia' esistente
      def run(argv)
        command, name = argv
        unless command == "new" && NAME.match?(name.to_s)
          warn "Usage: ikigai new APP_NAME"
          return 1
        end
        if reserved?(Ikigai.camelize(name))
          warn "The name #{name} is reserved: the constant #{Ikigai.camelize(name)} already exists"
          return 1
        end
        if File.exist?(name)
          warn "The directory #{name} already exists"
          return 1
        end
        generate(name)
        0
      end

      private

      # Il modulo dell'app non deve collidere con Ruby (Class, Kernel...) ne' con i template
      #
      # @param module_name [String] es. "DemoApp"
      def reserved?(module_name)
        RESERVED.include?(module_name) || Object.const_defined?(module_name)
      end

      # Scrive ogni template in ./NOME/ e stampa `  create  <path>` per ogni file
      #
      # @param name [String] nome dell'app in snake_case
      def generate(name)
        vars = {name: name, module_name: Ikigai.camelize(name)}
        Dir.glob("**/*", File::FNM_DOTMATCH, base: TEMPLATES).sort.each do |template|
          source = TEMPLATES.join(template)
          next unless source.file?

          target = Pathname.new(name).join(template.delete_suffix(".tt").delete_suffix(".raw").sub("%name%", name))
          content = source.read
          content = ERB.new(content, trim_mode: "-").result_with_hash(vars) if template.end_with?(".tt")
          target.dirname.mkpath
          target.binwrite(content) # binario: niente CRLF su Windows, i .raw restano byte-identici
          puts "  create  #{target}"
        end
      end
    end
  end
end
