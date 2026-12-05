# encoding: utf-8

require 'time'
require 'cgi'
require 'json'
require 'uri'
require 'nokogiri'
require_relative './loggable'

module PokerCalendar
  class TournamentScraper
    include Loggable

    BASE_URL = 'https://pokerguild.jp'

    def initialize(data_dir, date)
      @data_dir = data_dir
      @date = date
      @date_str = date.strftime("%Y-%m-%d")
    end

    # 2026-12-01 のリニューアル以降、一覧は JSON API から取る。
    # 詳細ページのURLに使う slug（"T26111000059" 等）と、保存時に使う一覧の項目を返す。
    def fetch_daily_tournaments
      items = []
      page = 1

      loop do
        log "Fetching daily tournament list page #{page} for #{@date_str}"
        data = fetch_daily_page(page)
        items.concat(data["items"])
        log "Found #{data['items'].size} tournaments on page #{page} (total: #{items.size}/#{data['total']})"

        break if page >= data["totalPages"].to_i || page >= 10

        page += 1
        sleep(1)
      end

      items.uniq { |item| item["slug"] }
    end

    def fetch_tournaments(items)
      log "Fetching #{items.size} tournaments"
      items.each_with_index do |item, index|
        log "Fetching tournament #{index + 1}/#{items.size}: #{item['slug']}"
        fetch_tournament_info(item)
      end
    end

    def make_info_file_path(tourney_link)
      filename = make_info_file_name(tourney_link)
      File.join(@data_dir, filename)
    end

    def make_response_file_path(tourney_link)
      filename = "res-#{make_info_file_name(tourney_link)}.json"
      File.join(@data_dir, filename)
    end

    private

    def fetch_daily_page(page)
      url = "#{BASE_URL}/api/tournaments?#{URI.encode_www_form(date: @date_str, page: page, limit: 50)}"
      JSON.parse(IO.popen(["curl", "-L", "--compressed", "-s", url], &:read).force_encoding('UTF-8'))
    end

    # 店があとから賞金などを書き換えることがあるため毎回取り直す。
    # 「大会について」の本文が変わったときだけAI解析の結果を消してやり直させる。
    def fetch_tournament_info(item)
      tourney_no = item["slug"]
      file_path = make_info_file_path(tourney_no)

      sleep(1)
      html = IO.popen(["curl", "-L", "--compressed", "-s", "#{BASE_URL}/ja/tournaments/#{tourney_no}"], &:read)
      section = extract_tournament_section(html)

      if File.exist?(file_path)
        if section.empty?
          log "KEEP: Failed to fetch tournament info for #{tourney_no}"
          return
        end

        if description_text(File.read(file_path, encoding: 'UTF-8')) != description_text(section)
          log "Description changed, re-analyze: #{tourney_no}"
          res_file = make_response_file_path(tourney_no)
          File.delete(res_file) if File.exist?(res_file)
        end
      end

      File.write(file_path, info_table(item) + section, encoding: 'UTF-8')
    end

    # 「大会について」の本文。エントリー数やタイマーなど毎回変わる部分は含まない
    def description_text(html)
      doc = Nokogiri::HTML(html)
      section = doc.css("section").find { |s| s.at_css("h2")&.text&.strip == "大会について" }
      section&.text.to_s.gsub(/\s+/, " ").strip
    end

    # 詳細ページは一覧の上に詳細をダイアログで重ねた作りなので、ダイアログ部分だけを取り出す
    def extract_tournament_section(html)
      doc = Nokogiri::HTML(html.force_encoding('UTF-8'))
      doc.at_css('[role="dialog"]')&.to_html || ""
    end

    # 詳細ページには住所や年が無いため、一覧APIの値を表にして先頭に付ける。
    # 見出しは PokerguildPageExtractor が読むラベル（旧ページの情報欄と同じ）に合わせる。
    def info_table(item)
      venue = item["venue_details"] || {}
      date, start_time = item["start_time"].to_s.split(" ")
      rows = {
        "主催" => venue["name_jp"],
        "住所" => [venue["prefecture_name_ja"], venue["city_jp"], venue["address_line_1_jp"], venue["address_line_2_jp"]].compact.join(" "),
        "開催日" => date&.tr("-", "."),
        "開始時間" => start_time,
        "受付締切" => item["registration_close_time"].to_s.split(" ")[1],
        "エントリ" => item["buy_in"] && "#{item['buy_in']}円",
        "アドオン" => item["add_on_fee"] && "#{item['add_on_fee']}円",
      }
      cells = rows.reject { |_, value| value.to_s.empty? }.map do |label, value|
        "<tr><th>#{label}</th><td>#{CGI.escapeHTML(value.to_s)}</td></tr>"
      end
      "<table>#{cells.join}</table>\n"
    end

    def make_info_file_name(tourney_no)
      "pg-#{@date_str}-tourney-#{tourney_no}.txt"
    end
  end
end

if __FILE__ == $0
  require_relative '../../config/settings'

  date = ARGV[0] ? Time.parse(ARGV[0]) : Time.now
  scraper = PokerCalendar::TournamentScraper.new(PokerCalendar::Settings::DATA_DIR, date)

  puts "Fetching tournaments for #{date.strftime('%Y-%m-%d')}..."
  items = scraper.fetch_daily_tournaments
  puts "Found #{items.size} tournaments"

  scraper.fetch_tournaments(items)
  puts "Done."
end
