#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Dispatch dell'env verso il controller: env[:controller] e' il nome del comando
  # (es. "forecast", "read_db"), env[:action] il metodo di classe da chiamare (di norma "call")
  class Application
    class << self
      # @param env [Hash] {controller:, action:, command_options:, global_options:}
      # @return [Object] quello che ritorna l'action del controller
      def call(env)
        controller(env[:controller]).__send__(env[:action], env: env)
      end

      # "read_db" => ReadDbController
      #
      # @param name [String] nome del comando in snake_case
      # @return [Class]
      # @raise [NameError] se il controller non esiste
      def controller(name)
        Object.const_get("#{Ikigai.camelize(name)}Controller")
      end
    end
  end
end
