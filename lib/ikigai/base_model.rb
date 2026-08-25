#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

# La gem sqlite3 la porta l'app, non la gem: per questo il file e' in autoload
require "sqlite3"

module Ikigai
  # Model con connessione SQLite
  class BaseModel
    # @return [SQLite3::Database, nil] connessione aperta da #connect
    attr_reader :client
    # @return [String, nil] errore di connessione in italiano
    attr_reader :message

    # Si connette al db SQLite `<root>/<Ikigai::Config.database.path>.db`
    #
    # @return [SQLite3::Database, nil] nil se la connessione fallisce (vedi #message)
    def connect
      db_path = Ikigai.root.join("#{Ikigai::Config.database.path}.db").to_s
      @client = SQLite3::Database.open(db_path)
      @client.execute "PRAGMA journal_mode = MEMORY;"
      @client.execute "PRAGMA cache_size = 4000;"
      @client.execute "PRAGMA synchronous = OFF;"
      @client.results_as_hash = true
      @client
    rescue SQLite3::Exception => e
      @message = <<~MESSAGE
        Non riesco a connettermi al db SQLite #{db_path}:
        1) Controllare che la cartella esista e che il file non sia in uso
        #{e.message}
      MESSAGE
      @client = nil
    end
  end
end
