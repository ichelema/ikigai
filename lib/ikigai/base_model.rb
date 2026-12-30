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
    # @return [String, nil] errore di connessione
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
        Cannot connect to the SQLite database #{db_path}:
        1) Check that the directory exists and that no other program is using the file
        #{e.message}
      MESSAGE
      @client = nil
    end
  end
end
