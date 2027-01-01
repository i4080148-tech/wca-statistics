require 'bundler/setup'
require 'yaml'
require 'mysql2'

module Database
  DATABASE_CONFIG_PATH = File.expand_path("../database.yml", __dir__)
  DATABASE_CONFIG = YAML.load_file(DATABASE_CONFIG_PATH)
  DATABASE_CONFIG["init_command"] = "SET SESSION group_concat_max_len=4096;"
  REQUIRED_TABLES = %w(
    championships
    competitions
    competition_delegates
    continents
    countries
    events
    formats
    persons
    preferred_formats
    results
    result_attempts
    round_types
    users
  )
  # Only results for these events are imported (see core/dump_filter.rb).
  KEEP_EVENTS = %w(222)
  # Only results from competitions starting on or after this date are shown on the site.
  # Change it here to move the start of every statistic.
  RESULTS_FROM = "2027-01-02"
  INDICES = [
    "CREATE INDEX index_results_on_competition_id_person_id ON results (competition_id, person_id);",
    "CREATE INDEX index_results_on_event_id_person_id ON results (event_id, person_id);",
    "CREATE INDEX index_result_attempts_on_result_id ON result_attempts (result_id);",
  ]

  def self.client
    Mysql2::Client.new(DATABASE_CONFIG)
  end

  # Renames the imported results to all_results and makes results a view of only those from
  # RESULTS_FROM onwards, which is what the statistics read. all_results is for the few
  # statistics that need someone's history (e.g. to know what their personal record was).
  def self.apply_start_date
    db = self.client
    db.query("RENAME TABLE results TO all_results")
    db.query(<<-SQL)
      CREATE VIEW results AS
      SELECT result.*
      FROM all_results result
      JOIN competitions competition ON competition.id = result.competition_id
      WHERE competition.start_date >= '#{RESULTS_FROM}'
    SQL
    db.query("SELECT COUNT(*) count FROM results").first["count"]
  end

  def self.metadata
    self.client
      .query("SELECT * FROM wca_statistics_metadata")
      .map { |row| [row["field"], row["value"]] }
      .to_h
  end
end
