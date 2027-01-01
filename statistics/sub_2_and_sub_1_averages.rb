require_relative "../core/grouped_statistic"
require_relative "../core/solve_time"

class Sub2AndSub1Averages < GroupedStatistic
  EVENT_ID = "222"
  # Table title => limit in centiseconds. An average has to be strictly faster than the limit.
  LIMITS = { "Sub-2 averages" => 200, "Sub-1 averages" => 100 }

  def initialize
    @title = "Total sub-2 and sub-1 averages"
    @note = "Counts official 2x2 round averages under 2.00 and under 1.00 seconds. Every sub-1 average is also a sub-2 average. Share is out of all the person's completed averages."
    @table_header = { "Count" => :right, "Person" => :left, "Completed averages" => :right, "Share" => :right, "Best average" => :right }
  end

  def period
    "Includes all official results, from all time."
  end

  def query
    <<-SQL
      SELECT
        CONCAT('[', person.name, '](https://www.worldcubeassociation.org/persons/', person.wca_id, ')') person_link,
        COUNT(*) averages,
        MIN(result.average) best,
        #{LIMITS.values.map { |limit| "CAST(SUM(result.average < #{limit}) AS SIGNED) sub_#{limit}" }.join(",\n        ")}
      FROM all_results result
      JOIN persons person ON person.wca_id = result.person_id AND person.sub_id = 1
      WHERE result.event_id = '#{EVENT_ID}' AND result.average > 0
      GROUP BY person.wca_id, person.name
      HAVING best < #{LIMITS.values.max}
    SQL
  end

  def transform(query_results)
    people = query_results.to_a
    LIMITS.map do |title, limit|
      rows = people
        .select { |person| person["sub_#{limit}"] > 0 }
        .sort_by { |person| [-person["sub_#{limit}"], person["best"], person["person_link"]] }
        .map do |person|
          count = person["sub_#{limit}"]
          share = "#{(100.0 * count / person["averages"]).round}%"
          [count, person["person_link"], person["averages"], share, SolveTime.new(EVENT_ID, :average, person["best"]).clock_format]
        end
      [title, rows]
    end
  end
end
