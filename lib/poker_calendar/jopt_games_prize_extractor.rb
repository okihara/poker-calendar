# encoding: utf-8

require 'nokogiri'

module PokerCalendar
  # JOPT Games Free Roll（JG Free 等）の推薦枠は「250権利」のように権利数で書かれる。
  # 1権利=1000円として扱えるので、ページ本文から権利数を拾って円に換算する。
  # 「ENPC1権利」「SPADIE権利」のような大会の参加権（金額換算できない）を拾わないよう、
  # JOPT Games を指す語と同じ行に書かれた権利数、またはその語の直後に続く順位行の権利数だけを見る。
  module JoptGamesPrizeExtractor
    module_function

    YEN_PER_RIGHT = 1000
    # 「JG Free Platinum：2権利」「JG Free Gold：5権利」の上位権利。公式の換算額は見つからず、
    # タイトルの「600k」「1,000K」と権利数の合計が一致する値を使っている。
    GOLD_YEN_PER_RIGHT = 10_000
    PLATINUM_YEN_PER_RIGHT = 100_000

    # JOPT Games / JG Free / JGFR / JOPTゲームズ 等の表記ゆれ
    KEYWORD_PATTERN = /JOPT\s*Games|JOPT\s*ゲームズ|\bJG\s*(?:Free|フリー|FR\b)|\bJGFR\b/i
    RIGHTS_PATTERN = /(\d[\d,]*)\s*権利/
    SHEETS_PATTERN = /権利(?:推薦)?\s*(\d[\d,]*)\s*枚/
    # 「プラチナム（100権利）×2」: 1枚が100権利の券を2枚
    PACK_PATTERN = /\((\d[\d,]*)\s*権利\)\s*×\s*(\d+)/
    LEADING_RIGHTS_PATTERN = /\A\d[\d,]*\s*権利/
    RANK_PATTERN = /\d+\s*位|優勝|\d+\s*(?:st|nd|rd|th)\b/i

    # 換算した円を返す。該当する記載が無ければ0。
    # 順位ごとに書かれていれば合計し、そうでなければ（タイトルと本文に同じ総数が
    # 重ねて書かれることがあるため）最大の権利数を総額とみなす。
    def extract_yen(html)
      ranked, others = extract_amounts(html)
      ranked.empty? ? others.max.to_i : ranked.sum
    end

    # 順位ごとに書かれた換算額を書かれた順に返す。順位ごとの記載が無ければ空配列。
    def extract_ranked_yen(html)
      extract_amounts(html).first
    end

    # 「1位」の見出し行の下に「活動支援」等を挟んで「JG Free 5権利」が続く書き方も多いため、
    # 順位の行が出た後の権利はすべて順位ごととして扱う。
    # 「-JG Free権利-<br>30権利推薦」のように権利数が次の行に書かれることもあるため、
    # JOPT Games を指す語の直後の行が権利数で始まるときも拾う。
    # 「JG Free権利推薦<br>250枚」のように枚数で書かれることもあるため、前の行とつなげて読む。
    # 「1位｜JG Free 権利推薦<br>プラチナム（100権利）×2<br>ゴールド（10権利）×6」のように
    # 券の種類ごとに書かれるときは、その行も順位の賞金として拾う。
    def extract_amounts(html)
      ranked = []
      others = []
      in_block = false
      under_rank = false
      after_keyword = false
      prev = nil

      lines(html).each do |line|
        next if line.empty?

        line = "#{prev}#{line}" if prev&.match?(/権利(?:推薦)?\z/) && !prev.match?(RIGHTS_PATTERN) && line.match?(/\A\d[\d,]*\s*枚/)
        prev = line

        keyword = line.match?(KEYWORD_PATTERN)
        rank = line.match?(RANK_PATTERN)
        pack = line.match(PACK_PATTERN)
        in_block = keyword || (in_block && (rank || pack)) || (after_keyword && line.match?(LEADING_RIGHTS_PATTERN))
        after_keyword = keyword
        under_rank ||= rank
        next unless in_block

        if pack
          (under_rank ? ranked : others) << pack[1].delete(",").to_i * pack[2].to_i * YEN_PER_RIGHT
          next
        end
        # 「バウンティ内容 ・JG Free参加権利 5枚 ×2」は順位の賞金ではない
        next if line.match?(/×\s*\d/)

        # 「1位 120権利/2位 70権利/3位 50権利」のように1行に複数の順位が書かれることもある
        if line.scan(RANK_PATTERN).size > 1
          line.scan(RIGHTS_PATTERN).each { |(num)| ranked << num.delete(",").to_i * yen_per_right(line) }
          next
        end

        rights =(line[RIGHTS_PATTERN, 1] || line[SHEETS_PATTERN, 1])&.delete(",")&.to_i
        next if rights.nil? || rights.zero?

        (under_rank ? ranked : others) << rights * yen_per_right(line)
      end

      [ranked, others]
    end

    def yen_per_right(line)
      case line
      when /Platinum|プラチナ/i then PLATINUM_YEN_PER_RIGHT
      when /Gold|ゴールド/i then GOLD_YEN_PER_RIGHT
      else YEN_PER_RIGHT
      end
    end

    # 全角数字・記号をそろえ、改行やブロック要素の区切りを行として残したテキストにする
    def lines(html)
      doc = Nokogiri::HTML::DocumentFragment.parse(html.to_s)
      doc.css("br").each { |node| node.replace("\n") }
      doc.css("p, div, li, tr, td, th, h1, h2, h3, h4").each { |node| node.add_next_sibling("\n") }
      doc.text.unicode_normalize(:nfkc).split("\n").map(&:strip)
    end
  end
end
