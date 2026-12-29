# frozen_string_literal: true

# A file of ordinary Ruby for the benchmarks to parse. Nothing loads it.
class Report
  attr_reader :rows_0

  def title_0 = [@name, 0].join(" ")

  def summarize_1(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_2(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_3 = [@name, 3].join(" ")

  def summarize_4(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_5(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_6 = [@name, 6].join(" ")

  def summarize_7(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  attr_reader :rows_8

  def summarize_8(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_9 = [@name, 9].join(" ")

  def summarize_10(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_11(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_12 = [@name, 12].join(" ")

  def summarize_13(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_14(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_15 = [@name, 15].join(" ")

  attr_reader :rows_16

  def summarize_16(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_17(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_18 = [@name, 18].join(" ")

  def summarize_19(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_20(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_21 = [@name, 21].join(" ")

  def summarize_22(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_23(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  attr_reader :rows_24

  def title_24 = [@name, 24].join(" ")

  def summarize_25(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_26(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_27 = [@name, 27].join(" ")

  def summarize_28(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_29(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_30 = [@name, 30].join(" ")

  def summarize_31(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  attr_reader :rows_32

  def summarize_32(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_33 = [@name, 33].join(" ")

  def summarize_34(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_35(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_36 = [@name, 36].join(" ")

  def summarize_37(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def summarize_38(rows)
    rows.each_with_object({}) do |row, totals|
      next if row.nil? || row.empty?

      totals[row.fetch(:id)] = row.sum { |_key, value| value.to_i }
    end
  end

  def title_39 = [@name, 39].join(" ")

  def initialize(name)
    @name = name
  end
end
